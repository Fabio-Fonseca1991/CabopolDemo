@isTest
private class QuoteOrderServiceTest {
    private static final String COMPOUND = 'TEST-QO-A';

    @TestSetup
    static void setupTestData() {
        CabopolTestDataFactory.createPricedProduct('Quote Order Compound', COMPOUND, 'kg', new List<String>{ 'EUR' });
        CabopolTestDataFactory.createCustomers(1, true);
    }

    private static Opportunity dealWith(Decimal weightKg) {
        Id customerId = [SELECT Id FROM Account LIMIT 1].Id;
        Id entryId = [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :COMPOUND AND CurrencyIsoCode = 'EUR' LIMIT 1].Id;
        return CabopolTestDataFactory.createCabopolDeal(customerId, 'EUR', new Map<Id, Decimal>{ entryId => weightKg });
    }

    private static String errorOf(Quote changes) {
        try {
            update changes;
        } catch (DmlException e) {
            return e.getMessage();
        }
        return null;
    }

    @isTest
    static void shouldCreateOrder_WhenOneOffQuoteAccepted() {
        Opportunity deal = dealWith(10000);
        Quote quoted = CabopolTestDataFactory.createSyncedQuote(deal);
        Date wanted = Date.today().addDays(5);
        update new Quote(Id = quoted.Id, Requested_Delivery_Date__c = wanted);
        Test.startTest();
        update new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED);
        Test.stopTest();
        Order created = [SELECT Status, EffectiveDate, Quote__c, Order_Source__c, (SELECT Quantity, UnitPrice FROM OrderItems) FROM Order WHERE OpportunityId = :deal.Id];
        Assert.areEqual('Draft', created.Status, 'The order starts as Draft');
        Assert.areEqual(quoted.Id, created.Quote__c, 'The order carries its quote');
        Assert.areEqual(QuoteOrderService.SOURCE_QUOTE, created.Order_Source__c, 'It is marked as created from a quote');
        Assert.areEqual(wanted, created.EffectiveDate, 'It starts on the requested delivery date');
        Assert.areEqual(10000, created.OrderItems[0].Quantity, 'It takes the quoted quantity');
        Assert.areEqual(2, created.OrderItems[0].UnitPrice, 'It takes the quoted price');
        Assert.isTrue([SELECT Converted__c FROM Quote WHERE Id = :quoted.Id].Converted__c, 'The quote is marked converted');
        Assert.areEqual('Awaiting Delivery', [SELECT StageName FROM Opportunity WHERE Id = :deal.Id].StageName, 'The deal moves on');
    }

    @isTest
    static void shouldRefuseAccept_WhenQuoteNotSynced() {
        Opportunity deal = dealWith(10000);
        Quote quoted = new Quote(Name = 'Not Synced', OpportunityId = deal.Id, Pricebook2Id = Test.getStandardPricebookId(), Transportation_Needed__c = 'No');
        insert quoted;
        Test.startTest();
        String error = errorOf(new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED));
        Test.stopTest();
        Assert.isTrue(error != null && error.contains('Start Sync'), 'Only the synced quote can be accepted');
        Assert.areEqual(0, [SELECT COUNT() FROM Order WHERE OpportunityId = :deal.Id], 'No order is created');
    }

    @isTest
    static void shouldRefuseAccept_WhenTransportationUnanswered() {
        Opportunity deal = dealWith(10000);
        Quote quoted = CabopolTestDataFactory.createSyncedQuote(deal);
        update new Quote(Id = quoted.Id, Transportation_Needed__c = null);
        Test.startTest();
        String error = errorOf(new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED));
        Test.stopTest();
        Assert.isTrue(error != null && error.contains('Transportation Needed'), 'The transportation answer is needed first');
        Assert.areEqual(0, [SELECT COUNT() FROM Order WHERE OpportunityId = :deal.Id], 'No order is created');
    }

    @isTest
    static void shouldCreateContract_WhenSupplyQuoteAccepted() {
        Opportunity deal = dealWith(10000);
        Quote quoted = CabopolTestDataFactory.createSyncedQuote(deal);
        update new Quote(Id = quoted.Id, Order_Type__c = QuoteOrderService.SUPPLY_CONTRACT, Contract_Start_Date__c = Date.today(), Contract_Term_Months__c = 6);
        Test.startTest();
        update new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED);
        Test.stopTest();
        Opportunity saved = [SELECT ContractId FROM Opportunity WHERE Id = :deal.Id];
        Assert.isNotNull(saved.ContractId, 'The deal gets its contract');
        Assert.areEqual(saved.ContractId, [SELECT ContractId FROM Quote WHERE Id = :quoted.Id].ContractId, 'The quote points at the contract');
        Assert.areEqual(10, [SELECT Contracted_Tons__c FROM Contract_Line__c WHERE Contract__c = :saved.ContractId].Contracted_Tons__c, 'The contract holds the quoted tons');
        Assert.areEqual(0, [SELECT COUNT() FROM Order WHERE OpportunityId = :deal.Id], 'Call-offs come later, with New Shipment');
    }

    @isTest
    static void shouldRefuseSupplyQuote_WhenDatesMissing() {
        Opportunity deal = dealWith(10000);
        Quote quoted = CabopolTestDataFactory.createSyncedQuote(deal);
        update new Quote(Id = quoted.Id, Order_Type__c = QuoteOrderService.SUPPLY_CONTRACT);
        Test.startTest();
        String error = errorOf(new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED));
        Test.stopTest();
        Assert.isTrue(error != null && error.contains('Contract Start Date'), 'The contract dates are needed first');
    }

    @isTest
    static void shouldPlaceOrderOnContract_WhenDealHasOne() {
        Opportunity deal = dealWith(10000);
        Id contractId = ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        Quote quoted = CabopolTestDataFactory.createSyncedQuote(deal);
        Test.startTest();
        update new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED);
        Test.stopTest();
        Assert.areEqual(contractId, [SELECT ContractId FROM Order WHERE OpportunityId = :deal.Id].ContractId, 'The order counts against the deal contract');
    }

    @isTest
    static void shouldRefuseOrder_WhenDeliveryDateOutsideContract() {
        Opportunity deal = dealWith(10000);
        ContractSetupService.createFromDeal(deal.Id, Date.today().addDays(-10), 12);
        Quote quoted = CabopolTestDataFactory.createSyncedQuote(deal);
        update new Quote(Id = quoted.Id, Requested_Delivery_Date__c = Date.today().addDays(400));
        Test.startTest();
        String error = errorOf(new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED));
        Test.stopTest();
        Assert.isTrue(error != null && error.contains('Requested Delivery Date'), 'The message says what to change');
        Assert.areEqual(0, [SELECT COUNT() FROM Order WHERE OpportunityId = :deal.Id], 'No order is created');
    }

    @isTest
    static void shouldKeepQuoteAccepted_OnceConverted() {
        Opportunity deal = dealWith(10000);
        Quote quoted = CabopolTestDataFactory.createSyncedQuote(deal);
        update new Quote(Id = quoted.Id, Status = QuoteOrderService.ACCEPTED);
        Test.startTest();
        String error = errorOf(new Quote(Id = quoted.Id, Status = 'Presented'));
        Test.stopTest();
        Assert.isTrue(error != null && error.contains('stays Accepted'), 'A converted quote stays Accepted');
        Assert.areEqual(1, [SELECT COUNT() FROM Order WHERE OpportunityId = :deal.Id], 'Still one order');
    }

    @isTest
    static void shouldRefuseOrder_WhenCreatedWithoutQuote() {
        Opportunity deal = dealWith(10000);
        Order manual = new Order(AccountId = [SELECT AccountId FROM Opportunity WHERE Id = :deal.Id].AccountId, OpportunityId = deal.Id, EffectiveDate = Date.today(), Status = 'Draft');
        Test.startTest();
        Database.SaveResult result = Database.insert(manual, false);
        Test.stopTest();
        Assert.isFalse(result.isSuccess(), 'An order needs a quote');
        Assert.isTrue(result.getErrors()[0].getMessage().contains('accepting a quote'), 'The message explains where orders come from');
    }
}