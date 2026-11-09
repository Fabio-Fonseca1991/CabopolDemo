@isTest
private class DealDeliveryPanelControllerTest {
    private static final String COMPOUND_A = 'TEST-PANEL-A';
    private static final String COMPOUND_B = 'TEST-PANEL-B';

    @TestSetup
    static void setupTestData() {
        List<String> currencies = new List<String>{ 'EUR' };
        CabopolTestDataFactory.createPricedProduct('Panel Compound A', COMPOUND_A, 'kg', currencies);
        CabopolTestDataFactory.createPricedProduct('Panel Compound B', COMPOUND_B, 'kg', currencies);
        CabopolTestDataFactory.createCustomers(1, true);
    }

    private static Id customerId() {
        return [SELECT Id FROM Account LIMIT 1].Id;
    }

    private static PricebookEntry entry(String productCode) {
        return [SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode = :productCode AND CurrencyIsoCode = 'EUR' LIMIT 1];
    }

    private static Opportunity awaitingDeal(Decimal kgOfA) {
        Opportunity deal = CabopolTestDataFactory.createCabopolDeal(customerId(), 'EUR', new Map<Id, Decimal>{ entry(COMPOUND_A).Id => kgOfA });
        CabopolTestDataFactory.createSyncedQuote(deal);
        update new Opportunity(Id = deal.Id, StageName = 'Awaiting Delivery');
        return deal;
    }

    private static Order placeOrder(Id dealId, Decimal weightKg) {
        Order placed = CabopolTestDataFactory.buildOrder(customerId(), null, dealId, Date.today());
        insert placed;
        insert CabopolTestDataFactory.buildOrderItem(placed.Id, entry(COMPOUND_A).Id, weightKg);
        return placed;
    }

    @isTest
    static void shouldShowContractProgress_WhenDealHasContract() {
        Opportunity deal = awaitingDeal(20000);
        ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        Order placed = placeOrder(deal.Id, 5000);
        update new Order(Id = placed.Id, Status = 'Shipped');
        Test.startTest();
        DealDeliveryPanelController.Panel panel = DealDeliveryPanelController.getPanel(deal.Id);
        Test.stopTest();
        Assert.isTrue(panel.hasContract, 'The deal has a contract');
        Assert.areEqual(20, panel.totalTons, 'The contract total should show');
        Assert.areEqual(25, panel.percentShipped, '5 of 20 t is 25%');
        Assert.areEqual(1, panel.lines.size(), 'One material line');
        Assert.areEqual(1, panel.orders.size(), 'The order should be listed');
        Assert.areEqual('Shipped', panel.orders[0].statusLabel, 'The status label should show');
        Assert.isTrue(panel.canAddShipment, 'An Awaiting Delivery deal can get shipments');
    }

    @isTest
    static void shouldSeparateOrder_WhenOutsideTheContract() {
        Opportunity deal = awaitingDeal(20000);
        ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        placeOrder(deal.Id, 5000);
        Order outside = CabopolTestDataFactory.buildOrder(customerId(), null, null, Date.today());
        outside.Pricebook2Id = Test.getStandardPricebookId();
        outside.CurrencyIsoCode = 'EUR';
        insert outside;
        insert CabopolTestDataFactory.buildOrderItem(outside.Id, entry(COMPOUND_B).Id, 3000);
        update new Order(Id = outside.Id, OpportunityId = deal.Id);
        Test.startTest();
        DealDeliveryPanelController.Panel panel = DealDeliveryPanelController.getPanel(deal.Id);
        Test.stopTest();
        Assert.areEqual(2, panel.orders.size(), 'Both orders should be listed');
        Integer outsideCount = 0;
        for (DealDeliveryPanelController.OrderRow row : panel.orders) {
            if (row.outsideContract) {
                outsideCount++;
                Assert.areEqual(outside.Id, row.id, 'Only the order without the contract is outside it');
            }
        }
        Assert.areEqual(1, outsideCount, 'One order is outside the contract');
        Assert.areEqual(1, panel.lines.size(), 'The material outside the contract should not get a contract line');
        Assert.isNull(panel.warning, 'An order outside the contract should not warn on the contract');
    }

    @isTest
    static void shouldShowPendingTons_WhenDraftOrdersWait() {
        Opportunity deal = awaitingDeal(20000);
        ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        Order shipped = placeOrder(deal.Id, 5000);
        update new Order(Id = shipped.Id, Status = 'Shipped');
        placeOrder(deal.Id, 3000);
        Test.startTest();
        DealDeliveryPanelController.Panel panel = DealDeliveryPanelController.getPanel(deal.Id);
        Test.stopTest();
        Assert.areEqual(3, panel.pendingTons, 'The draft order is pending');
        Assert.areEqual(15, panel.percentPending, '3 of 20 t is 15%');
        Assert.areEqual(3, panel.lines[0].pendingTons, 'The material shows its pending tons');
    }

    @isTest
    static void shouldListMaterialOutside_WhenContractOrderHasIt() {
        Opportunity deal = awaitingDeal(20000);
        ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        Order placed = placeOrder(deal.Id, 5000);
        insert CabopolTestDataFactory.buildOrderItem(placed.Id, entry(COMPOUND_B).Id, 2000);
        Test.startTest();
        DealDeliveryPanelController.Panel panel = DealDeliveryPanelController.getPanel(deal.Id);
        Test.stopTest();
        Assert.isFalse(panel.orders[0].outsideContract, 'The order itself is on the contract');
        Assert.areEqual('Panel Compound B 2 t', panel.orders[0].outsideMaterials, 'The material not in the contract is listed outside it');
        Assert.areEqual(1, panel.lines.size(), 'It gets no contract line');
    }

    @isTest
    static void shouldMentionPrice_WhenShipmentGoesOverContract() {
        Opportunity deal = awaitingDeal(2000);
        ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        Test.startTest();
        DealDeliveryPanelController.ActionResult result = DealDeliveryPanelController.createShipment(deal.Id, entry(COMPOUND_A).Product2Id, 3, Date.today());
        Test.stopTest();
        Assert.isTrue(result.message.contains('outside the contract terms'), 'Going over the contract should say the extra price is still to agree');
    }

    @isTest
    static void shouldNotMarkOrdersOutside_WhenDealHasNoContract() {
        Opportunity deal = awaitingDeal(10000);
        placeOrder(deal.Id, 4000);
        Test.startTest();
        DealDeliveryPanelController.Panel panel = DealDeliveryPanelController.getPanel(deal.Id);
        Test.stopTest();
        Assert.isFalse(panel.orders[0].outsideContract, 'Without a contract there is nothing to be outside of');
    }

    @isTest
    static void shouldShowDealProgress_WhenDealHasNoContract() {
        Opportunity deal = awaitingDeal(10000);
        Order placed = placeOrder(deal.Id, 4000);
        update new Order(Id = placed.Id, Status = 'in transportation');
        Test.startTest();
        DealDeliveryPanelController.Panel panel = DealDeliveryPanelController.getPanel(deal.Id);
        Test.stopTest();
        Assert.isFalse(panel.hasContract, 'The deal has no contract');
        Assert.areEqual(10, panel.totalTons, 'The deal tons should be the total');
        Assert.areEqual(4, panel.shippedTons, 'An order on its way counts as shipped');
        Assert.areEqual(6, panel.remainingTons, 'The rest is still to ship');
    }

    @isTest
    static void shouldNotOfferShipment_WhenDealIsNotAwaitingDelivery() {
        Opportunity deal = CabopolTestDataFactory.createCabopolDeal(customerId(), 'EUR', new Map<Id, Decimal>{ entry(COMPOUND_A).Id => 1000 });
        Test.startTest();
        DealDeliveryPanelController.Panel panel = DealDeliveryPanelController.getPanel(deal.Id);
        Test.stopTest();
        Assert.isFalse(panel.canAddShipment, 'Orders start at Awaiting Delivery');
    }

    @isTest
    static void shouldDeliverOrderAndCloseDeal_WhenLastOrderDelivered() {
        Opportunity deal = awaitingDeal(10000);
        Order placed = placeOrder(deal.Id, 10000);
        Test.startTest();
        DealDeliveryPanelController.ActionResult result = DealDeliveryPanelController.markDelivered(placed.Id, deal.Id);
        Test.stopTest();
        Order saved = [SELECT Status, Shipped_Date__c, Delivered_Date__c FROM Order WHERE Id = :placed.Id];
        Assert.areEqual('Delivered', saved.Status, 'The order should be Delivered');
        Assert.areEqual(Date.today(), saved.Delivered_Date__c, 'The delivery date should be today');
        Assert.areEqual(Date.today(), saved.Shipped_Date__c, 'A skipped shipping date is filled too');
        Assert.isTrue(result.dealClosed, 'Delivering everything closes the deal');
        Assert.isTrue(result.message.contains('closed as Won'), 'The message should say the deal closed');
    }

    @isTest
    static void shouldRefuse_WhenOrderAlreadyDelivered() {
        Opportunity deal = awaitingDeal(10000);
        Order placed = placeOrder(deal.Id, 2000);
        update new Order(Id = placed.Id, Status = 'Delivered');
        Test.startTest();
        try {
            DealDeliveryPanelController.markDelivered(placed.Id, deal.Id);
            Assert.fail('Expected a delivered order to be refused');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('already Delivered'), 'The message should explain it');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldRefuseShipment_WhenNoQuoteIsSynced() {
        Opportunity deal = CabopolTestDataFactory.createCabopolDeal(customerId(), 'EUR', new Map<Id, Decimal>{ entry(COMPOUND_A).Id => 5000 });
        update new Opportunity(Id = deal.Id, StageName = 'Awaiting Delivery');
        Test.startTest();
        try {
            DealDeliveryPanelController.createShipment(deal.Id, entry(COMPOUND_A).Product2Id, 1, Date.today());
            Assert.fail('Expected the shipment to be refused');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('no synced quote'), 'The message should explain it');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldCreateDraftOrder_WhenShipmentCreated() {
        Opportunity deal = awaitingDeal(20000);
        Id contractId = ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        Test.startTest();
        DealDeliveryPanelController.ActionResult result = DealDeliveryPanelController.createShipment(deal.Id, entry(COMPOUND_A).Product2Id, 7.5, Date.today());
        Test.stopTest();
        Order created = [SELECT Status, ContractId, EffectiveDate, Quote__c, Order_Source__c, Opportunity.SyncedQuoteId, (SELECT Quantity, UnitPrice FROM OrderItems) FROM Order WHERE OpportunityId = :deal.Id];
        Assert.areEqual('Draft', created.Status, 'A new shipment starts as Draft');
        Assert.areEqual(contractId, created.ContractId, 'It counts against the contract');
        Assert.areEqual(created.Opportunity.SyncedQuoteId, created.Quote__c, 'A call-off carries the accepted quote');
        Assert.areEqual('Shipment', created.Order_Source__c, 'It is marked as a shipment');
        Assert.areEqual(7500, created.OrderItems[0].Quantity, 'Tons become kg');
        Assert.areEqual(2, created.OrderItems[0].UnitPrice, 'The deal price is used');
        Assert.isTrue(result.message.contains('7.5 t'), 'The message should give the tons');
    }

    @isTest
    static void shouldRefuseShipment_WhenMaterialNotOnDeal() {
        Opportunity deal = awaitingDeal(20000);
        Test.startTest();
        try {
            DealDeliveryPanelController.createShipment(deal.Id, entry(COMPOUND_B).Product2Id, 1, Date.today());
            Assert.fail('Expected the shipment to be refused');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('not on this opportunity'), 'The message should explain it');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldRefuseShipment_WhenBeforeContractStart() {
        Opportunity deal = awaitingDeal(20000);
        ContractSetupService.createFromDeal(deal.Id, Date.today(), 12);
        Test.startTest();
        try {
            DealDeliveryPanelController.createShipment(deal.Id, entry(COMPOUND_A).Product2Id, 1, Date.today().addDays(-5));
            Assert.fail('Expected the shipment to be refused');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('before the contract starts'), 'The message should explain it');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldRefuseShipment_WhenTonsMissing() {
        Opportunity deal = awaitingDeal(20000);
        Test.startTest();
        try {
            DealDeliveryPanelController.createShipment(deal.Id, entry(COMPOUND_A).Product2Id, 0, Date.today());
            Assert.fail('Expected the shipment to be refused');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('Choose a material'), 'The message should explain it');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldStampShippedDate_WhenOrderShips() {
        Opportunity deal = awaitingDeal(10000);
        Order placed = placeOrder(deal.Id, 1000);
        Test.startTest();
        update new Order(Id = placed.Id, Status = 'Shipped');
        Test.stopTest();
        Order saved = [SELECT Shipped_Date__c, Delivered_Date__c FROM Order WHERE Id = :placed.Id];
        Assert.areEqual(Date.today(), saved.Shipped_Date__c, 'Shipping sets the shipped date');
        Assert.isNull(saved.Delivered_Date__c, 'It is not delivered yet');
    }

    @isTest
    static void shouldKeepGivenDates_WhenStatusChangesWithThem() {
        Opportunity deal = awaitingDeal(10000);
        Order placed = placeOrder(deal.Id, 1000);
        Date shipped = Date.today().addDays(-4);
        Date delivered = Date.today().addDays(-1);
        Test.startTest();
        update new Order(Id = placed.Id, Status = 'Delivered', Shipped_Date__c = shipped, Delivered_Date__c = delivered);
        Test.stopTest();
        Order saved = [SELECT Shipped_Date__c, Delivered_Date__c FROM Order WHERE Id = :placed.Id];
        Assert.areEqual(shipped, saved.Shipped_Date__c, 'A given shipped date is kept');
        Assert.areEqual(delivered, saved.Delivered_Date__c, 'A given delivery date is kept');
    }

    @isTest
    static void shouldClearDates_WhenOrderGoesBackToDraft() {
        Opportunity deal = awaitingDeal(10000);
        Order placed = placeOrder(deal.Id, 1000);
        update new Order(Id = placed.Id, Status = 'Shipped');
        Test.startTest();
        update new Order(Id = placed.Id, Status = 'Draft');
        Test.stopTest();
        Assert.isNull([SELECT Shipped_Date__c FROM Order WHERE Id = :placed.Id].Shipped_Date__c, 'A draft has not shipped');
    }
}