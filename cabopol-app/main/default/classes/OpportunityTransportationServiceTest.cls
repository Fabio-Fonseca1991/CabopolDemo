@isTest
private class OpportunityTransportationServiceTest {
    private static final String COMPOUND_CODE = 'TEST-COMPOUND';
    private static final String EACH_CODE = 'TEST-EACH';
    private static final String VIGO = 'Vigo';
    private static final String SPAIN = 'Spain';
    private static final Integer BULK_SIZE = 251;
    private static final Decimal LOAD_KG = 15000;

    @TestSetup
    static void setupTestData() {
        List<String> currencies = new List<String>{ 'EUR', 'RSD', 'MAD' };
        CabopolTestDataFactory.createPricedProduct('Test Compound', COMPOUND_CODE, 'kg', currencies);
        CabopolTestDataFactory.createPricedProduct('Test Each', EACH_CODE, 'Each', currencies);
        CabopolTestDataFactory.createPricedProduct('Transportation', OpportunityTransportationService.TRANSPORT_PRODUCT_CODE, 'Order', currencies);
        CabopolTestDataFactory.createDeliveryCustomer(VIGO, SPAIN);
    }

    private static Id getCustomerId() {
        return [SELECT Id FROM Account WHERE BillingCity = :VIGO LIMIT 1].Id;
    }

    private static Opportunity createDealWithLoad(Id customerId, String currencyCode) {
        Opportunity deal = CabopolTestDataFactory.createDeals(customerId, currencyCode, 1)[0];
        addProduct(deal.Id, COMPOUND_CODE, currencyCode, LOAD_KG);
        return deal;
    }

    private static OpportunityLineItem addProduct(Id dealId, String productCode, String currencyCode, Decimal quantity) {
        PricebookEntry entry = [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :productCode AND CurrencyIsoCode = :currencyCode LIMIT 1];
        OpportunityLineItem line = new OpportunityLineItem(OpportunityId = dealId, PricebookEntryId = entry.Id, Quantity = quantity, UnitPrice = 2);
        insert line;
        return line;
    }

    private static void setNeeded(Id dealId, String answer) {
        update new Opportunity(Id = dealId, Transportation_Needed__c = answer);
    }

    private static List<OpportunityLineItem> getTransportLines(Id dealId) {
        return [SELECT Id, Quantity, UnitPrice, Description FROM OpportunityLineItem WHERE OpportunityId = :dealId AND Product2.ProductCode = :OpportunityTransportationService.TRANSPORT_PRODUCT_CODE];
    }

    private static String getCalculation(Id dealId) {
        return [SELECT Transportation_Calculation__c FROM Opportunity WHERE Id = :dealId].Transportation_Calculation__c;
    }

    private static Decimal expectedEuroCharge(String rateName, Decimal weightKg) {
        return OpportunityTransportationService.calculateCharge(Transportation_Rate__mdt.getInstance(rateName), weightKg).setScale(2, System.RoundingMode.HALF_UP);
    }

    private static Transportation_Rate__mdt buildRate(Decimal distanceKm, Decimal ratePerKm, Decimal minimumCharge) {
        return new Transportation_Rate__mdt(Distance_Km__c = distanceKm, Rate_Per_Km__c = ratePerKm, Minimum_Charge__c = minimumCharge);
    }

    @isTest
    static void shouldChargeTrucksAndPartLoad_WhenLoadExceedsOneTruck() {
        Decimal charge = OpportunityTransportationService.calculateCharge(buildRate(100, 2, 50), 36000);
        Assert.areEqual(337.5, charge.setScale(2), 'One truck of 200 plus half a truck at the part-load factor');
    }

    @isTest
    static void shouldChargeOnlyFullTrucks_WhenLoadFillsThemExactly() {
        Decimal charge = OpportunityTransportationService.calculateCharge(buildRate(100, 2, 50), 48000);
        Assert.areEqual(400, charge.setScale(2), 'Two full trucks should cost twice the truck price');
    }

    @isTest
    static void shouldUseMinimumCharge_WhenDistanceIsShort() {
        Decimal charge = OpportunityTransportationService.calculateCharge(buildRate(10, 2, 300), 24000);
        Assert.areEqual(300, charge.setScale(2), 'A short haul should cost the minimum charge');
    }

    @isTest
    static void shouldUseMinimumPartLoadShare_WhenLoadIsSmall() {
        Decimal charge = OpportunityTransportationService.calculateCharge(buildRate(100, 2, 50), 1000);
        Assert.areEqual(66, charge.setScale(2), 'A small load should cost at least a third of a truck');
    }

    @isTest
    static void shouldCapPartLoadAtOneTruck_WhenLoadIsNearlyFull() {
        Decimal charge = OpportunityTransportationService.calculateCharge(buildRate(100, 2, 50), 23000);
        Assert.areEqual(200, charge.setScale(2), 'A part load should never cost more than a full truck');
    }

    @isTest
    static void shouldAddLine_WhenDealSetToYes() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(deal.Id, 'Yes');
        Test.stopTest();
        List<OpportunityLineItem> lines = getTransportLines(deal.Id);
        Assert.areEqual(1, lines.size(), 'One Transportation line should be added');
        Assert.areEqual(expectedEuroCharge('Spain_Vigo', LOAD_KG), lines[0].UnitPrice, 'The price should follow the weight and the location');
    }

    @isTest
    static void shouldRecordCalculation_WhenDealSetToYes() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(deal.Id, 'Yes');
        Test.stopTest();
        Assert.isTrue(getCalculation(deal.Id).contains('Vigo, Spain'), 'The calculation should name the delivery location');
    }

    @isTest
    static void shouldRemoveLine_WhenDealChangedToNo() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        setNeeded(deal.Id, 'Yes');
        Test.startTest();
        setNeeded(deal.Id, 'No');
        Test.stopTest();
        Assert.isTrue(getTransportLines(deal.Id).isEmpty(), 'The Transportation line should be removed');
        Assert.isNull(getCalculation(deal.Id), 'The calculation should be cleared');
    }

    @isTest
    static void shouldWaitForProducts_WhenDealCreatedWithYes() {
        Opportunity deal = new Opportunity(Name = 'New Deal', AccountId = getCustomerId(), CurrencyIsoCode = 'EUR', StageName = 'Qualification', CloseDate = Date.today().addDays(30), Transportation_Needed__c = 'Yes');
        Test.startTest();
        insert deal;
        Test.stopTest();
        Assert.areEqual(OpportunityTransportationService.WAITING_FOR_PRODUCTS, getCalculation(deal.Id), 'The deal should wait for products');
    }

    @isTest
    static void shouldAddLine_WhenProductAddedAfterYes() {
        Opportunity deal = CabopolTestDataFactory.createDeals(getCustomerId(), 'EUR', 1)[0];
        setNeeded(deal.Id, 'Yes');
        Test.startTest();
        addProduct(deal.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Spain_Vigo', LOAD_KG), getTransportLines(deal.Id)[0].UnitPrice, 'Adding a product should add the Transportation line');
    }

    @isTest
    static void shouldRecalculate_WhenQuantityChanges() {
        Opportunity deal = CabopolTestDataFactory.createDeals(getCustomerId(), 'EUR', 1)[0];
        OpportunityLineItem line = addProduct(deal.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        setNeeded(deal.Id, 'Yes');
        Test.startTest();
        update new OpportunityLineItem(Id = line.Id, Quantity = 30000);
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Spain_Vigo', 30000), getTransportLines(deal.Id)[0].UnitPrice, 'A new weight should give a new price');
    }

    @isTest
    static void shouldKeepPrice_WhenOnlyProductPriceChanges() {
        Opportunity deal = CabopolTestDataFactory.createDeals(getCustomerId(), 'EUR', 1)[0];
        OpportunityLineItem line = addProduct(deal.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        setNeeded(deal.Id, 'Yes');
        OpportunityLineItem transportLine = getTransportLines(deal.Id)[0];
        update new OpportunityLineItem(Id = transportLine.Id, UnitPrice = 999);
        Test.startTest();
        update new OpportunityLineItem(Id = line.Id, UnitPrice = 5);
        Test.stopTest();
        Assert.areEqual(999, getTransportLines(deal.Id)[0].UnitPrice, 'A compound price change should not touch the transport price');
    }

    @isTest
    static void shouldKeepManualPrice_WhenTransportLineEdited() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        setNeeded(deal.Id, 'Yes');
        OpportunityLineItem line = getTransportLines(deal.Id)[0];
        Test.startTest();
        update new OpportunityLineItem(Id = line.Id, UnitPrice = 999);
        Test.stopTest();
        Assert.areEqual(999, getTransportLines(deal.Id)[0].UnitPrice, 'A price typed by hand should stay');
    }

    @isTest
    static void shouldRemoveLine_WhenLastProductDeleted() {
        Opportunity deal = CabopolTestDataFactory.createDeals(getCustomerId(), 'EUR', 1)[0];
        OpportunityLineItem line = addProduct(deal.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        setNeeded(deal.Id, 'Yes');
        Test.startTest();
        delete new OpportunityLineItem(Id = line.Id);
        Test.stopTest();
        Assert.isTrue(getTransportLines(deal.Id).isEmpty(), 'With no weight there is nothing to transport');
        Assert.areEqual(OpportunityTransportationService.WAITING_FOR_PRODUCTS, getCalculation(deal.Id), 'The deal should wait for products');
    }

    @isTest
    static void shouldKeepOneLine_WhenDuplicateTransportLineExists() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        setNeeded(deal.Id, 'Yes');
        addProduct(deal.Id, OpportunityTransportationService.TRANSPORT_PRODUCT_CODE, 'EUR', 1);
        Test.startTest();
        OpportunityTransportationService.synchronize(new Set<Id>{ deal.Id });
        Test.stopTest();
        Assert.areEqual(1, getTransportLines(deal.Id).size(), 'A second Transportation line should be removed');
    }

    @isTest
    static void shouldIgnoreProduct_WhenNotSoldByWeight() {
        Opportunity deal = CabopolTestDataFactory.createDeals(getCustomerId(), 'EUR', 1)[0];
        addProduct(deal.Id, EACH_CODE, 'EUR', 3);
        Test.startTest();
        setNeeded(deal.Id, 'Yes');
        Test.stopTest();
        Assert.isTrue(getTransportLines(deal.Id).isEmpty(), 'Only products in kg count as weight');
    }

    @isTest
    static void shouldUseCountryAverage_WhenCityHasNoRate() {
        Id customerId = CabopolTestDataFactory.createDeliveryCustomer('Madrid', SPAIN).Id;
        Opportunity deal = createDealWithLoad(customerId, 'EUR');
        Test.startTest();
        setNeeded(deal.Id, 'Yes');
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Spain_Default', LOAD_KG), getTransportLines(deal.Id)[0].UnitPrice, 'An unknown city should use the country rate');
        Assert.isTrue(getCalculation(deal.Id).contains('country average'), 'The calculation should say it used the average');
    }

    @isTest
    static void shouldPreferShippingAddress_WhenCustomerHasOne() {
        Id customerId = getCustomerId();
        update new Account(Id = customerId, ShippingCity = 'Leiria', ShippingCountry = 'Portugal');
        Opportunity deal = createDealWithLoad(customerId, 'EUR');
        Test.startTest();
        setNeeded(deal.Id, 'Yes');
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Portugal_Leiria', LOAD_KG), getTransportLines(deal.Id)[0].UnitPrice, 'The shipping address is where the goods go');
    }

    @isTest
    static void shouldConvertToDealCurrency_WhenRateInAnotherCurrency() {
        Map<String, Decimal> rates = new Map<String, Decimal>();
        for (CurrencyType rate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsoCode IN ('EUR', 'RSD')]) {
            rates.put(rate.IsoCode, rate.ConversionRate);
        }
        Id customerId = CabopolTestDataFactory.createDeliveryCustomer('Novi Sad', 'Serbia').Id;
        Opportunity deal = createDealWithLoad(customerId, 'RSD');
        Test.startTest();
        setNeeded(deal.Id, 'Yes');
        Test.stopTest();
        Decimal euros = OpportunityTransportationService.calculateCharge(Transportation_Rate__mdt.getInstance('Serbia_Novi_Sad'), LOAD_KG);
        Decimal expected = (euros / rates.get('EUR') * rates.get('RSD')).setScale(2, System.RoundingMode.HALF_UP);
        Assert.areEqual(expected, getTransportLines(deal.Id)[0].UnitPrice, 'A rate in EUR should become RSD on an RSD deal');
    }

    @isTest
    static void shouldRecalculate_WhenCustomerChanges() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        setNeeded(deal.Id, 'Yes');
        Id otherCustomerId = CabopolTestDataFactory.createDeliveryCustomer('Leiria', 'Portugal').Id;
        Test.startTest();
        update new Opportunity(Id = deal.Id, AccountId = otherCustomerId);
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Portugal_Leiria', LOAD_KG), getTransportLines(deal.Id)[0].UnitPrice, 'A new customer location should give a new price');
    }

    @isTest
    static void shouldBlockSave_WhenCountryHasNoRate() {
        Id customerId = CabopolTestDataFactory.createDeliveryCustomer('Rome', 'Italy').Id;
        Opportunity deal = createDealWithLoad(customerId, 'EUR');
        Test.startTest();
        try {
            setNeeded(deal.Id, 'Yes');
            Assert.fail('Expected the save to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('No transportation rate'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldBlockProduct_WhenCountryLosesItsRate() {
        Id customerId = getCustomerId();
        Opportunity deal = CabopolTestDataFactory.createDeals(customerId, 'EUR', 1)[0];
        setNeeded(deal.Id, 'Yes');
        update new Account(Id = customerId, BillingCity = 'Rome', BillingCountry = 'Italy');
        Test.startTest();
        try {
            addProduct(deal.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
            Assert.fail('Expected the product to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('No transportation rate'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldBlockSave_WhenPriceBookHasNoTransportation() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        delete [SELECT Id FROM OpportunityLineItem WHERE OpportunityId = :deal.Id];
        delete [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :OpportunityTransportationService.TRANSPORT_PRODUCT_CODE AND CurrencyIsoCode = 'EUR'];
        addProduct(deal.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        Test.startTest();
        try {
            setNeeded(deal.Id, 'Yes');
            Assert.fail('Expected the save to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('price book'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldAddNothing_WhenAnswerIsNo() {
        Opportunity deal = createDealWithLoad(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(deal.Id, 'No');
        Test.stopTest();
        Assert.isTrue(getTransportLines(deal.Id).isEmpty(), 'No should add nothing');
    }

    @isTest
    static void shouldReturnNoProblems_WhenDealIdsAreNull() {
        Test.startTest();
        Map<Id, String> problems = OpportunityTransportationService.synchronize(null);
        Test.stopTest();
        Assert.isTrue(problems.isEmpty(), 'Null input should do nothing');
    }

    @isTest
    static void shouldAddLineToEveryDeal_WhenManyDealsSetToYes() {
        Id customerId = getCustomerId();
        List<Opportunity> deals = CabopolTestDataFactory.createDeals(customerId, 'EUR', BULK_SIZE);
        PricebookEntry entry = [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :COMPOUND_CODE AND CurrencyIsoCode = 'EUR' LIMIT 1];
        List<OpportunityLineItem> lines = new List<OpportunityLineItem>();
        for (Opportunity deal : deals) {
            lines.add(new OpportunityLineItem(OpportunityId = deal.Id, PricebookEntryId = entry.Id, Quantity = LOAD_KG, UnitPrice = 2));
            deal.Transportation_Needed__c = 'Yes';
        }
        insert lines;
        Test.startTest();
        update deals;
        Test.stopTest();
        Assert.areEqual(BULK_SIZE, [SELECT COUNT() FROM OpportunityLineItem WHERE Product2.ProductCode = :OpportunityTransportationService.TRANSPORT_PRODUCT_CODE], 'Every deal should get one line');
    }
}