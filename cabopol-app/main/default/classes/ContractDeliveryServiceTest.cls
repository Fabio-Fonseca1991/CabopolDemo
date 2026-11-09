@isTest
private class ContractDeliveryServiceTest {
    private static final String COMPOUND_A = 'TEST-CA';
    private static final String COMPOUND_B = 'TEST-CB';
    private static final String EACH_PRODUCT = 'TEST-EACH';
    private static final Integer BULK_SIZE = 251;
    // Part of the message of the validation rule Close_Only_Without_Open_Orders.
    private static final String OPEN_ORDERS_MESSAGE = 'still has orders that aren';

    @TestSetup
    static void setupTestData() {
        List<String> currencies = new List<String>{ 'EUR' };
        CabopolTestDataFactory.createPricedProduct('Compound A', COMPOUND_A, 'kg', currencies);
        CabopolTestDataFactory.createPricedProduct('Compound B', COMPOUND_B, 'kg', currencies);
        CabopolTestDataFactory.createPricedProduct('Test Each', EACH_PRODUCT, 'Each', currencies);
        CabopolTestDataFactory.createPricedProduct('Transportation', ContractDeliveryService.TRANSPORT_PRODUCT_CODE, 'Order', currencies);
        CabopolTestDataFactory.createCustomers(1, true);
    }

    private static Id customerId() {
        return [SELECT Id FROM Account LIMIT 1].Id;
    }

    private static Id entryId(String productCode) {
        return [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :productCode AND CurrencyIsoCode = 'EUR' LIMIT 1].Id;
    }

    private static Opportunity dealWith(Decimal kgOfA, Decimal kgOfB) {
        Map<Id, Decimal> kgByEntry = new Map<Id, Decimal>{ entryId(COMPOUND_A) => kgOfA };
        if (kgOfB != null) {
            kgByEntry.put(entryId(COMPOUND_B), kgOfB);
        }
        return CabopolTestDataFactory.createCabopolDeal(customerId(), 'EUR', kgByEntry);
    }

    private static Id contractFor(Opportunity deal) {
        return ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-30), 12);
    }

    private static Order placeOrder(Id contractId, Id dealId, String productCode, Decimal weightKg) {
        Order placed = CabopolTestDataFactory.buildOrder(customerId(), contractId, dealId, Date.today());
        insert placed;
        insert CabopolTestDataFactory.buildOrderItem(placed.Id, entryId(productCode), weightKg);
        return placed;
    }

    private static void setStatus(Id orderId, String status) {
        update new Order(Id = orderId, Status = status);
    }

    private static Contract_Line__c lineFor(Id contractId, String productCode) {
        return [SELECT Contracted_Tons__c, Ordered_Tons__c, Shipped_Tons__c, Delivered_Tons__c, Line_Status__c FROM Contract_Line__c WHERE Contract__c = :contractId AND Product__r.ProductCode = :productCode];
    }

    private static Decimal openOrders(Id dealId) {
        return [SELECT Open_Orders__c FROM Opportunity WHERE Id = :dealId].Open_Orders__c;
    }

    private static Id productFor(String productCode) {
        return [SELECT Id FROM Product2 WHERE ProductCode = :productCode LIMIT 1].Id;
    }

    private static Contract savedContract(Id contractId) {
        return [SELECT Contracted_Tons__c, Ordered_Tons__c, Shipped_Tons__c, Delivered_Tons__c, Remaining_Tons__c, Open_Orders__c, Delivery_Complete__c, Contract_Warning__c FROM Contract WHERE Id = :contractId];
    }

    private static Order savedOrder(Id orderId) {
        return [SELECT OpportunityId, ContractId, Pricebook2Id, CurrencyIsoCode, Contract_Warning__c, Contract_Review_Done__c, Needs_Contract_Review__c FROM Order WHERE Id = :orderId];
    }

    private static String stage(Id dealId) {
        return [SELECT StageName FROM Opportunity WHERE Id = :dealId].StageName;
    }

    @isTest
    static void shouldCreateOneLinePerMaterial_WhenContractCreatedFromDeal() {
        Opportunity deal = dealWith(120000, 80000);
        Test.startTest();
        Id contractId = contractFor(deal);
        Test.stopTest();
        Assert.areEqual(200, savedContract(contractId).Contracted_Tons__c, 'The contract should hold the deal tons');
        Assert.areEqual(contractId, [SELECT ContractId FROM Opportunity WHERE Id = :deal.Id].ContractId, 'The deal should point at its contract');
    }

    @isTest
    static void shouldLeaveOutOtherUnits_WhenDealHasThem() {
        Opportunity deal = dealWith(10000, null);
        insert new OpportunityLineItem(OpportunityId = deal.Id, PricebookEntryId = entryId(EACH_PRODUCT), Quantity = 3, UnitPrice = 5);
        Test.startTest();
        Id contractId = contractFor(deal);
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Contract_Line__c WHERE Contract__c = :contractId], 'Only products in kg go on a contract');
    }

    @isTest
    static void shouldRefuse_WhenDealAlreadyHasContract() {
        Opportunity deal = dealWith(10000, null);
        contractFor(deal);
        Test.startTest();
        try {
            contractFor(deal);
            Assert.fail('Expected a second contract to be refused');
        } catch (ContractSetupService.ContractSetupException e) {
            Assert.isTrue(e.getMessage().contains('already has a contract'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldRefuse_WhenDealHasNoMaterialsInKg() {
        Opportunity deal = CabopolTestDataFactory.createCabopolDeal(customerId(), 'EUR', new Map<Id, Decimal>{ entryId(EACH_PRODUCT) => 3 });
        Test.startTest();
        try {
            contractFor(deal);
            Assert.fail('Expected the contract to be refused');
        } catch (ContractSetupService.ContractSetupException e) {
            Assert.isTrue(e.getMessage().contains('Add the materials'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldRefuse_WhenTermIsInvalid() {
        Opportunity deal = dealWith(10000, null);
        Test.startTest();
        try {
            ContractSetupService.createFromDeal(deal.Id, Date.today(), 0);
            Assert.fail('Expected the term to be refused');
        } catch (ContractSetupService.ContractSetupException e) {
            Assert.isTrue(e.getMessage().contains('term'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldMoveDealOrdersOntoContract_WhenContractCreated() {
        Opportunity deal = dealWith(20000, null);
        Order placed = placeOrder(null, deal.Id, COMPOUND_A, 5000);
        Test.startTest();
        Id contractId = contractFor(deal);
        Test.stopTest();
        Assert.areEqual(contractId, savedOrder(placed.Id).ContractId, 'An earlier order of the deal should count against the new contract');
        Assert.areEqual(5, lineFor(contractId, COMPOUND_A).Ordered_Tons__c, 'Its tons should show on the line');
    }

    @isTest
    static void shouldFillOrderFromDeal_WhenCreatedFromContract() {
        Opportunity deal = dealWith(20000, null);
        Id contractId = contractFor(deal);
        Test.startTest();
        Order placed = CabopolTestDataFactory.buildOrder(customerId(), contractId, null, Date.today());
        insert placed;
        Test.stopTest();
        Order saved = savedOrder(placed.Id);
        Assert.areEqual(deal.Id, saved.OpportunityId, 'The order should take the contract deal');
        Assert.areEqual(Test.getStandardPricebookId(), saved.Pricebook2Id, 'The order should take the deal price book');
        Assert.areEqual('EUR', saved.CurrencyIsoCode, 'The order should take the deal currency');
    }

    @isTest
    static void shouldLinkContractQuote_WhenOrderCreatedOnContract() {
        Opportunity deal = dealWith(10000, null);
        Quote synced = CabopolTestDataFactory.createSyncedQuote(deal);
        Id contractId = contractFor(deal);
        Order callOff = new Order(AccountId = customerId(), ContractId = contractId, EffectiveDate = Date.today(), Status = 'Draft');
        Test.startTest();
        insert callOff;
        Test.stopTest();
        Order saved = [SELECT Quote__c, Order_Source__c, OpportunityId FROM Order WHERE Id = :callOff.Id];
        Assert.areEqual(synced.Id, saved.Quote__c, 'A call-off takes the quote behind the contract');
        Assert.areEqual('Shipment', saved.Order_Source__c, 'It is marked as a shipment');
        Assert.areEqual(deal.Id, saved.OpportunityId, 'It belongs to the contract deal');
    }

    @isTest
    static void shouldRefuseOrderOnContract_WhenDealHasNoSyncedQuote() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order callOff = new Order(AccountId = customerId(), ContractId = contractId, EffectiveDate = Date.today(), Status = 'Draft');
        Test.startTest();
        Database.SaveResult result = Database.insert(callOff, false);
        Test.stopTest();
        Assert.isFalse(result.isSuccess(), 'Without an accepted quote behind the contract, the order needs one');
    }

    @isTest
    static void shouldFillContract_WhenOrderCreatedFromContractDeal() {
        Opportunity deal = dealWith(20000, null);
        Id contractId = contractFor(deal);
        Test.startTest();
        Order placed = CabopolTestDataFactory.buildOrder(customerId(), null, deal.Id, Date.today());
        insert placed;
        Test.stopTest();
        Assert.areEqual(contractId, savedOrder(placed.Id).ContractId, 'An order on a contract deal should count against the contract');
    }

    @isTest
    static void shouldCountOrderedTons_WhenDraftOrderPlaced() {
        Opportunity deal = dealWith(20000, null);
        Id contractId = contractFor(deal);
        Test.startTest();
        placeOrder(contractId, null, COMPOUND_A, 8000);
        Test.stopTest();
        Contract_Line__c line = lineFor(contractId, COMPOUND_A);
        Assert.areEqual(8, line.Ordered_Tons__c, 'A draft order counts as ordered');
        Assert.areEqual(0, line.Shipped_Tons__c, 'A draft order has not shipped');
    }

    @isTest
    static void shouldCountShippedTons_WhenOrderInTransportation() {
        Opportunity deal = dealWith(20000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 8000);
        Test.startTest();
        setStatus(placed.Id, 'in transportation');
        Test.stopTest();
        Assert.areEqual(8, lineFor(contractId, COMPOUND_A).Shipped_Tons__c, 'An order on its way counts as shipped');
        Assert.areEqual(12, savedContract(contractId).Remaining_Tons__c, 'The rest is still to ship');
    }

    @isTest
    static void shouldCountDeliveredTons_WhenOrderDelivered() {
        Opportunity deal = dealWith(20000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 8000);
        Test.startTest();
        setStatus(placed.Id, 'Delivered');
        Test.stopTest();
        Contract saved = savedContract(contractId);
        Assert.areEqual(8, saved.Delivered_Tons__c, 'A delivered order counts as delivered');
        Assert.areEqual(0, saved.Open_Orders__c, 'A delivered order is no longer open');
    }

    @isTest
    static void shouldRecalculate_WhenOrderQuantityChanges() {
        Opportunity deal = dealWith(20000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 8000);
        OrderItem item = [SELECT Id FROM OrderItem WHERE OrderId = :placed.Id];
        Test.startTest();
        update new OrderItem(Id = item.Id, Quantity = 9500, UnitPrice = 2);
        Test.stopTest();
        Assert.areEqual(9.5, lineFor(contractId, COMPOUND_A).Ordered_Tons__c, 'A new quantity should show on the line');
    }

    @isTest
    static void shouldIgnoreTransportation_WhenOrderHasIt() {
        Opportunity deal = dealWith(20000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 8000);
        Test.startTest();
        insert CabopolTestDataFactory.buildOrderItem(placed.Id, entryId(ContractDeliveryService.TRANSPORT_PRODUCT_CODE), 1);
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Contract_Line__c WHERE Contract__c = :contractId], 'Transportation is not a material');
    }

    @isTest
    static void shouldWarn_WhenOrderGoesOverContract() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Test.startTest();
        Order placed = placeOrder(contractId, null, COMPOUND_A, 12000);
        Test.stopTest();
        Assert.areEqual('Over the contract: Compound A by 2 t. ' + ContractDeliveryService.PRICE_NOTE, savedOrder(placed.Id).Contract_Warning__c, 'The order should say what goes over');
        Assert.isTrue(savedOrder(placed.Id).Needs_Contract_Review__c, 'The question should show');
        Assert.isTrue(String.isNotBlank(savedContract(contractId).Contract_Warning__c), 'The contract should warn too');
    }

    @isTest
    static void shouldWarnOnlyLaterOrder_WhenEarlierOrderFits() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order fits = placeOrder(contractId, null, COMPOUND_A, 8000);
        Test.startTest();
        Order goesOver = placeOrder(contractId, null, COMPOUND_A, 4000);
        Test.stopTest();
        Assert.isNull(savedOrder(fits.Id).Contract_Warning__c, 'The order that fits the contract gets no warning');
        Assert.areEqual('Over the contract: Compound A by 2 t. ' + ContractDeliveryService.PRICE_NOTE, savedOrder(goesOver.Id).Contract_Warning__c, 'The order that crosses the line is warned for the extra tons only');
    }

    @isTest
    static void shouldWarnWithoutLine_WhenMaterialNotInContract() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Test.startTest();
        Order placed = placeOrder(contractId, null, COMPOUND_B, 3000);
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Contract_Line__c WHERE Contract__c = :contractId], 'A material not in the contract gets no contract line');
        Assert.areEqual(0, savedContract(contractId).Ordered_Tons__c, 'It counts in no contract figure');
        Assert.areEqual('Not in the contract: Compound B. ' + ContractDeliveryService.PRICE_NOTE, savedOrder(placed.Id).Contract_Warning__c, 'The order should say so');
        Assert.isTrue(savedOrder(placed.Id).Needs_Contract_Review__c, 'The question should show');
    }

    @isTest
    static void shouldRemoveLine_WhenNothingIsContracted() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        insert new Contract_Line__c(Contract__c = contractId, Product__c = productFor(COMPOUND_B), Contracted_Tons__c = 0);
        Test.startTest();
        ContractDeliveryService.recalculate(new Set<Id>{ contractId });
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Contract_Line__c WHERE Contract__c = :contractId], 'A line with nothing contracted means the material is not in the contract, so it goes');
    }

    @isTest
    static void shouldClearWarning_WhenOrderLeavesContract() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_B, 3000);
        Test.startTest();
        update new Order(Id = placed.Id, ContractId = null);
        Test.stopTest();
        Assert.isNull(savedOrder(placed.Id).Contract_Warning__c, 'An order without a contract has nothing to differ from');
    }

    @isTest
    static void shouldCloseDeal_WhenContractFullyDelivered() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order first = placeOrder(contractId, null, COMPOUND_A, 6000);
        Order second = placeOrder(contractId, null, COMPOUND_A, 4000);
        setStatus(first.Id, 'Delivered');
        Test.startTest();
        setStatus(second.Id, 'Delivered');
        Test.stopTest();
        Assert.isTrue(savedContract(contractId).Delivery_Complete__c, 'Every ton is delivered');
        Assert.areEqual(DealDeliveryService.WON, stage(deal.Id), 'The deal should close as Won by itself');
        Assert.areEqual(Date.today(), [SELECT CloseDate FROM Opportunity WHERE Id = :deal.Id].CloseDate, 'It should close on the delivery date');
    }

    @isTest
    static void shouldKeepDealOpen_WhenContractPartlyDelivered() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 6000);
        Test.startTest();
        setStatus(placed.Id, 'Delivered');
        Test.stopTest();
        Assert.areNotEqual(DealDeliveryService.WON, stage(deal.Id), 'The deal stays open while tons are still to deliver');
    }

    @isTest
    static void shouldKeepDealOpen_WhenAnotherOrderIsStillOpen() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order full = placeOrder(contractId, null, COMPOUND_A, 10000);
        placeOrder(contractId, null, COMPOUND_A, 1000);
        Test.startTest();
        setStatus(full.Id, 'Delivered');
        Test.stopTest();
        Assert.isFalse(savedContract(contractId).Delivery_Complete__c, 'An open order means delivery is not complete');
        Assert.areNotEqual(DealDeliveryService.WON, stage(deal.Id), 'The deal should stay open');
    }

    @isTest
    static void shouldBlockManualWin_WhenContractNotDelivered() {
        Opportunity deal = dealWith(10000, null);
        contractFor(deal);
        Test.startTest();
        try {
            update new Opportunity(Id = deal.Id, StageName = DealDeliveryService.WON);
            Assert.fail('Expected the win to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains(DealDeliveryService.CONTRACT_DEAL_MESSAGE), 'The message should explain the rule');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldAllowManualWin_WhenContractHasEnded() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        update new Contract(Id = contractId, Status = 'Contract Terminated');
        Test.startTest();
        update new Opportunity(Id = deal.Id, StageName = DealDeliveryService.WON);
        Test.stopTest();
        Assert.areEqual(DealDeliveryService.WON, stage(deal.Id), 'An ended contract lets the deal close');
    }

    @isTest
    static void shouldBlockManualWin_WhenPlainDealNotDelivered() {
        Opportunity deal = dealWith(10000, null);
        Test.startTest();
        try {
            update new Opportunity(Id = deal.Id, StageName = DealDeliveryService.WON);
            Assert.fail('Expected the win to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains(DealDeliveryService.PLAIN_DEAL_MESSAGE), 'The message should explain the rule');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldAllowLoss_WhenNoOrderIsOpen() {
        Opportunity deal = dealWith(10000, null);
        Test.startTest();
        update new Opportunity(Id = deal.Id, StageName = 'Closed Lost');
        Test.stopTest();
        Assert.areEqual('Closed Lost', stage(deal.Id), 'A deal with no open order can be lost');
    }

    @isTest
    static void shouldCountOpenOrders_WhenOrdersChange() {
        Opportunity deal = dealWith(10000, null);
        Order first = placeOrder(null, deal.Id, COMPOUND_A, 3000);
        Order second = placeOrder(null, deal.Id, COMPOUND_A, 2000);
        Assert.areEqual(2, openOrders(deal.Id), 'Both draft orders are open');
        Test.startTest();
        setStatus(first.Id, 'Delivered');
        Assert.areEqual(1, openOrders(deal.Id), 'A delivered order is no longer open');
        delete new Order(Id = second.Id);
        Test.stopTest();
        Assert.areEqual(0, openOrders(deal.Id), 'A deleted order is no longer counted');
    }

    @isTest
    static void shouldBlockLoss_WhenOrdersAreOpen() {
        Opportunity deal = dealWith(10000, null);
        placeOrder(null, deal.Id, COMPOUND_A, 3000);
        Test.startTest();
        try {
            update new Opportunity(Id = deal.Id, StageName = 'Closed Lost');
            Assert.fail('Expected the loss to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains(OPEN_ORDERS_MESSAGE), 'The validation rule should explain why');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldBlockManualWin_WhenEndedContractHasOpenOrders() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        placeOrder(contractId, null, COMPOUND_A, 3000);
        update new Contract(Id = contractId, Status = 'Contract Terminated');
        Test.startTest();
        try {
            update new Opportunity(Id = deal.Id, StageName = DealDeliveryService.WON);
            Assert.fail('Expected the win to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains(OPEN_ORDERS_MESSAGE), 'An ended contract does not excuse open orders');
            Assert.isFalse(e.getMessage().contains(DealDeliveryService.CONTRACT_DEAL_MESSAGE), 'Only one message should show');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldWaitForOrderOutsideContract_BeforeClosing() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order full = placeOrder(contractId, null, COMPOUND_A, 10000);
        Order outside = CabopolTestDataFactory.buildOrder(customerId(), null, null, Date.today());
        outside.Pricebook2Id = Test.getStandardPricebookId();
        outside.CurrencyIsoCode = 'EUR';
        insert outside;
        insert CabopolTestDataFactory.buildOrderItem(outside.Id, entryId(COMPOUND_B), 1000);
        update new Order(Id = outside.Id, OpportunityId = deal.Id);
        Test.startTest();
        setStatus(full.Id, 'Delivered');
        Assert.isTrue(savedContract(contractId).Delivery_Complete__c, 'The contract itself is delivered');
        Assert.areNotEqual(DealDeliveryService.WON, stage(deal.Id), 'The open order outside the contract keeps the deal open');
        setStatus(outside.Id, 'Delivered');
        Test.stopTest();
        Assert.areEqual(DealDeliveryService.WON, stage(deal.Id), 'Once it is delivered too, the deal closes by itself');
    }

    @isTest
    static void shouldClosePlainDeal_WhenOrdersDeliverEverything() {
        Opportunity deal = dealWith(10000, null);
        Order placed = placeOrder(null, deal.Id, COMPOUND_A, 10000);
        Test.startTest();
        setStatus(placed.Id, 'Delivered');
        Test.stopTest();
        Assert.areEqual(DealDeliveryService.WON, stage(deal.Id), 'A deal without a contract closes once its order delivers everything');
    }

    @isTest
    static void shouldKeepPlainDealOpen_WhenDeliveryFallsShort() {
        Opportunity deal = dealWith(10000, null);
        Order placed = placeOrder(null, deal.Id, COMPOUND_A, 4000);
        Test.startTest();
        setStatus(placed.Id, 'Delivered');
        Test.stopTest();
        Assert.areNotEqual(DealDeliveryService.WON, stage(deal.Id), 'The deal stays open while tons are still to deliver');
    }

    @isTest
    static void shouldRaiseContractAndDeal_WhenDifferenceAccepted() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 12000);
        Test.startTest();
        String message = ContractSetupService.applyOrderDifference(placed.Id);
        Test.stopTest();
        Assert.areEqual(12, lineFor(contractId, COMPOUND_A).Contracted_Tons__c, 'The contract should cover the order');
        Assert.areEqual(12000, [SELECT Quantity FROM OpportunityLineItem WHERE OpportunityId = :deal.Id].Quantity, 'The deal should cover it too');
        Assert.isNull(savedOrder(placed.Id).Contract_Warning__c, 'The warning should clear');
        Assert.isTrue(message.contains('Compound A +2 t'), 'The message should say what changed');
    }

    @isTest
    static void shouldKeepUnitPrice_WhenDealLineRaised() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 12000);
        Test.startTest();
        ContractSetupService.applyOrderDifference(placed.Id);
        Test.stopTest();
        Assert.areEqual(2, [SELECT UnitPrice FROM OpportunityLineItem WHERE OpportunityId = :deal.Id].UnitPrice, 'Only the quantity should change');
    }

    @isTest
    static void shouldAddDealLine_WhenMaterialNotInContractAccepted() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_B, 3000);
        Test.startTest();
        ContractSetupService.applyOrderDifference(placed.Id);
        Test.stopTest();
        Assert.areEqual(3, lineFor(contractId, COMPOUND_B).Contracted_Tons__c, 'The material should join the contract');
        Assert.areEqual(3000, [SELECT Quantity FROM OpportunityLineItem WHERE OpportunityId = :deal.Id AND Product2.ProductCode = :COMPOUND_B].Quantity, 'The material should join the deal');
    }

    @isTest
    static void shouldChangeNothing_WhenContractAlreadyCoversOrder() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 4000);
        Test.startTest();
        String message = ContractSetupService.applyOrderDifference(placed.Id);
        Test.stopTest();
        Assert.isTrue(message.startsWith('Nothing to update'), 'There is nothing to change');
    }

    @isTest
    static void shouldReportSuccess_WhenActionCreatesContract() {
        Opportunity deal = dealWith(10000, null);
        CreateContractFromDealAction.Request request = new CreateContractFromDealAction.Request();
        request.dealId = deal.Id;
        request.startDate = Date.today();
        request.termMonths = 12;
        Test.startTest();
        CreateContractFromDealAction.Response response = CreateContractFromDealAction.createContracts(new List<CreateContractFromDealAction.Request>{ request })[0];
        Test.stopTest();
        Assert.isTrue(response.isSuccess, 'The action should succeed');
        Assert.isNotNull(response.contractId, 'It should return the contract');
    }

    @isTest
    static void shouldReportProblem_WhenActionFails() {
        CreateContractFromDealAction.Request request = new CreateContractFromDealAction.Request();
        request.dealId = dealWith(10000, null).Id;
        request.startDate = Date.today();
        request.termMonths = 500;
        Test.startTest();
        CreateContractFromDealAction.Response response = CreateContractFromDealAction.createContracts(new List<CreateContractFromDealAction.Request>{ request })[0];
        Test.stopTest();
        Assert.isFalse(response.isSuccess, 'The action should fail');
        Assert.isTrue(response.message.contains('term'), 'The message should explain why');
    }

    @isTest
    static void shouldMarkReviewedWithoutChanges_WhenAnswerIsNo() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 12000);
        ReviewOrderContractAction.Request request = new ReviewOrderContractAction.Request();
        request.orderId = placed.Id;
        request.updateDeal = false;
        Test.startTest();
        ReviewOrderContractAction.Response response = ReviewOrderContractAction.review(new List<ReviewOrderContractAction.Request>{ request })[0];
        Test.stopTest();
        Assert.isTrue(response.isSuccess, 'The answer should be saved');
        Assert.isFalse(savedOrder(placed.Id).Needs_Contract_Review__c, 'The question should stop showing');
        Assert.areEqual(10, lineFor(contractId, COMPOUND_A).Contracted_Tons__c, 'The contract should not change');
    }

    @isTest
    static void shouldMarkReviewed_WhenAnswerIsYes() {
        Opportunity deal = dealWith(10000, null);
        Id contractId = contractFor(deal);
        Order placed = placeOrder(contractId, null, COMPOUND_A, 12000);
        ReviewOrderContractAction.Request request = new ReviewOrderContractAction.Request();
        request.orderId = placed.Id;
        request.updateDeal = true;
        Test.startTest();
        ReviewOrderContractAction.Response response = ReviewOrderContractAction.review(new List<ReviewOrderContractAction.Request>{ request })[0];
        Test.stopTest();
        Assert.isTrue(response.isSuccess, 'The update should succeed');
        Assert.isTrue(savedOrder(placed.Id).Contract_Review_Done__c, 'The answer should be recorded');
    }

    @isTest
    static void shouldReportProblem_WhenOrderHasNoContract() {
        Opportunity deal = dealWith(10000, null);
        Order placed = placeOrder(null, deal.Id, COMPOUND_A, 1000);
        ReviewOrderContractAction.Request request = new ReviewOrderContractAction.Request();
        request.orderId = placed.Id;
        request.updateDeal = true;
        Test.startTest();
        ReviewOrderContractAction.Response response = ReviewOrderContractAction.review(new List<ReviewOrderContractAction.Request>{ request })[0];
        Test.stopTest();
        Assert.isFalse(response.isSuccess, 'There is no contract to update');
        Assert.isTrue(response.message.contains('no contract'), 'The message should explain why');
    }

    @isTest
    static void shouldTotalEveryOrder_WhenManyOrdersDelivered() {
        Opportunity deal = dealWith(BULK_SIZE * 1000, null);
        Id contractId = contractFor(deal);
        Id customer = customerId();
        List<Order> orders = new List<Order>();
        for (Integer i = 0; i < BULK_SIZE; i++) {
            orders.add(CabopolTestDataFactory.buildOrder(customer, contractId, null, Date.today()));
        }
        insert orders;
        List<OrderItem> items = new List<OrderItem>();
        Id compoundA = entryId(COMPOUND_A);
        for (Order placed : orders) {
            items.add(CabopolTestDataFactory.buildOrderItem(placed.Id, compoundA, 1000));
            placed.Status = 'Delivered';
        }
        insert items;
        Test.startTest();
        update orders;
        Test.stopTest();
        Assert.areEqual(BULK_SIZE, savedContract(contractId).Delivered_Tons__c, 'Every order should count');
        Assert.areEqual(DealDeliveryService.WON, stage(deal.Id), 'The deal should close once all of it is delivered');
    }
}