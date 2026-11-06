@isTest
private class QuoteTransportationServiceTest {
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
        CabopolTestDataFactory.createPricedProduct('Transportation', QuoteTransportationService.TRANSPORT_PRODUCT_CODE, 'Order', currencies);
        CabopolTestDataFactory.createDeliveryCustomer(VIGO, SPAIN);
    }

    private static Id getCustomerId() {
        return [SELECT Id FROM Account WHERE BillingCity = :VIGO LIMIT 1].Id;
    }

    private static Quote createQuote(Id customerId, String currencyCode) {
        Opportunity deal = CabopolTestDataFactory.createDeals(customerId, currencyCode, 1)[0];
        return CabopolTestDataFactory.createQuotes(new List<Opportunity>{ deal })[0];
    }

    private static Quote createQuoteWithLoad(Id customerId, String currencyCode) {
        Quote quote = createQuote(customerId, currencyCode);
        addProduct(quote.Id, COMPOUND_CODE, currencyCode, LOAD_KG);
        return quote;
    }

    private static QuoteLineItem addProduct(Id quoteId, String productCode, String currencyCode, Decimal quantity) {
        PricebookEntry entry = [SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode = :productCode AND CurrencyIsoCode = :currencyCode LIMIT 1];
        QuoteLineItem line = new QuoteLineItem(QuoteId = quoteId, PricebookEntryId = entry.Id, Product2Id = entry.Product2Id, Quantity = quantity, UnitPrice = 2);
        insert line;
        return line;
    }

    private static void setNeeded(Id quoteId, String answer) {
        update new Quote(Id = quoteId, Transportation_Needed__c = answer);
    }

    private static void startSync(Quote quote) {
        Id dealId = [SELECT OpportunityId FROM Quote WHERE Id = :quote.Id].OpportunityId;
        update new Opportunity(Id = dealId, SyncedQuoteId = quote.Id);
    }

    private static List<QuoteLineItem> getTransportLines(Id quoteId) {
        return [SELECT Id, Quantity, UnitPrice, Description FROM QuoteLineItem WHERE QuoteId = :quoteId AND Product2.ProductCode = :QuoteTransportationService.TRANSPORT_PRODUCT_CODE];
    }

    private static String getCalculation(Id quoteId) {
        return [SELECT Transportation_Calculation__c FROM Quote WHERE Id = :quoteId].Transportation_Calculation__c;
    }

    private static Opportunity getDeal(Id quoteId) {
        Id dealId = [SELECT OpportunityId FROM Quote WHERE Id = :quoteId].OpportunityId;
        return [SELECT Id, Amount, Quote_Transportation_Needed__c, Quote_Transportation_Calculation__c, (SELECT Id, Product2.ProductCode, UnitPrice FROM OpportunityLineItems) FROM Opportunity WHERE Id = :dealId];
    }

    private static Integer countTransportLines(Opportunity deal) {
        Integer count = 0;
        for (OpportunityLineItem line : deal.OpportunityLineItems) {
            if (line.Product2.ProductCode == QuoteTransportationService.TRANSPORT_PRODUCT_CODE) {
                count++;
            }
        }
        return count;
    }

    private static Decimal expectedEuroCharge(String rateName, Decimal weightKg) {
        return QuoteTransportationService.calculateCharge(Transportation_Rate__mdt.getInstance(rateName), weightKg).setScale(2, System.RoundingMode.HALF_UP);
    }

    private static Transportation_Rate__mdt buildRate(Decimal distanceKm, Decimal ratePerKm, Decimal minimumCharge) {
        return new Transportation_Rate__mdt(Distance_Km__c = distanceKm, Rate_Per_Km__c = ratePerKm, Minimum_Charge__c = minimumCharge);
    }

    @isTest
    static void shouldChargeTrucksAndPartLoad_WhenLoadExceedsOneTruck() {
        Decimal charge = QuoteTransportationService.calculateCharge(buildRate(100, 2, 50), 36000);
        Assert.areEqual(337.5, charge.setScale(2), 'One truck of 200 plus half a truck at the part-load factor');
    }

    @isTest
    static void shouldChargeOnlyFullTrucks_WhenLoadFillsThemExactly() {
        Decimal charge = QuoteTransportationService.calculateCharge(buildRate(100, 2, 50), 48000);
        Assert.areEqual(400, charge.setScale(2), 'Two full trucks should cost twice the truck price');
    }

    @isTest
    static void shouldUseMinimumCharge_WhenDistanceIsShort() {
        Decimal charge = QuoteTransportationService.calculateCharge(buildRate(10, 2, 300), 24000);
        Assert.areEqual(300, charge.setScale(2), 'A short haul should cost the minimum charge');
    }

    @isTest
    static void shouldUseMinimumPartLoadShare_WhenLoadIsSmall() {
        Decimal charge = QuoteTransportationService.calculateCharge(buildRate(100, 2, 50), 1000);
        Assert.areEqual(66, charge.setScale(2), 'A small load should cost at least a third of a truck');
    }

    @isTest
    static void shouldCapPartLoadAtOneTruck_WhenLoadIsNearlyFull() {
        Decimal charge = QuoteTransportationService.calculateCharge(buildRate(100, 2, 50), 23000);
        Assert.areEqual(200, charge.setScale(2), 'A part load should never cost more than a full truck');
    }

    @isTest
    static void shouldAddLine_WhenQuoteSetToYes() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        List<QuoteLineItem> lines = getTransportLines(quote.Id);
        Assert.areEqual(1, lines.size(), 'One Transportation line should be added');
        Assert.areEqual(expectedEuroCharge('Spain_Vigo', LOAD_KG), lines[0].UnitPrice, 'The price should follow the weight and the location');
    }

    @isTest
    static void shouldRecordCalculation_WhenQuoteSetToYes() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Assert.isTrue(getCalculation(quote.Id).contains('Vigo, Spain'), 'The calculation should name the delivery location');
    }

    @isTest
    static void shouldRemoveLine_WhenQuoteChangedToNo() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        setNeeded(quote.Id, 'No');
        Test.stopTest();
        Assert.isTrue(getTransportLines(quote.Id).isEmpty(), 'The Transportation line should be removed');
        Assert.isNull(getCalculation(quote.Id), 'The calculation should be cleared');
    }

    @isTest
    static void shouldWaitForProducts_WhenQuoteHasNoProducts() {
        Quote quote = createQuote(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Assert.areEqual(QuoteTransportationService.WAITING_FOR_PRODUCTS, getCalculation(quote.Id), 'The quote should wait for products');
    }

    @isTest
    static void shouldAddLine_WhenProductAddedAfterYes() {
        Quote quote = createQuote(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        addProduct(quote.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Spain_Vigo', LOAD_KG), getTransportLines(quote.Id)[0].UnitPrice, 'Adding a product should add the Transportation line');
    }

    @isTest
    static void shouldRecalculate_WhenQuantityChanges() {
        Quote quote = createQuote(getCustomerId(), 'EUR');
        QuoteLineItem line = addProduct(quote.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        update new QuoteLineItem(Id = line.Id, Quantity = 30000);
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Spain_Vigo', 30000), getTransportLines(quote.Id)[0].UnitPrice, 'A new weight should give a new price');
    }

    @isTest
    static void shouldKeepPrice_WhenOnlyProductPriceChanges() {
        Quote quote = createQuote(getCustomerId(), 'EUR');
        QuoteLineItem line = addProduct(quote.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        setNeeded(quote.Id, 'Yes');
        update new QuoteLineItem(Id = getTransportLines(quote.Id)[0].Id, UnitPrice = 999);
        Test.startTest();
        update new QuoteLineItem(Id = line.Id, UnitPrice = 5);
        Test.stopTest();
        Assert.areEqual(999, getTransportLines(quote.Id)[0].UnitPrice, 'A compound price change should not touch the transport price');
    }

    @isTest
    static void shouldKeepManualPrice_WhenTransportLineEdited() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        update new QuoteLineItem(Id = getTransportLines(quote.Id)[0].Id, UnitPrice = 999);
        Test.stopTest();
        Assert.areEqual(999, getTransportLines(quote.Id)[0].UnitPrice, 'A price typed by hand should stay');
    }

    @isTest
    static void shouldRemoveLine_WhenLastProductDeleted() {
        Quote quote = createQuote(getCustomerId(), 'EUR');
        QuoteLineItem line = addProduct(quote.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        delete new QuoteLineItem(Id = line.Id);
        Test.stopTest();
        Assert.isTrue(getTransportLines(quote.Id).isEmpty(), 'With no weight there is nothing to transport');
    }

    @isTest
    static void shouldKeepOneLine_WhenDuplicateTransportLineExists() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        addProduct(quote.Id, QuoteTransportationService.TRANSPORT_PRODUCT_CODE, 'EUR', 1);
        Test.startTest();
        QuoteTransportationService.synchronize(new Set<Id>{ quote.Id });
        Test.stopTest();
        Assert.areEqual(1, getTransportLines(quote.Id).size(), 'A second Transportation line should be removed');
    }

    @isTest
    static void shouldIgnoreProduct_WhenNotSoldByWeight() {
        Quote quote = createQuote(getCustomerId(), 'EUR');
        addProduct(quote.Id, EACH_CODE, 'EUR', 3);
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Assert.isTrue(getTransportLines(quote.Id).isEmpty(), 'Only products in kg count as weight');
    }

    @isTest
    static void shouldUseCountryAverage_WhenCityHasNoRate() {
        Id customerId = CabopolTestDataFactory.createDeliveryCustomer('Madrid', SPAIN).Id;
        Quote quote = createQuoteWithLoad(customerId, 'EUR');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Spain_Default', LOAD_KG), getTransportLines(quote.Id)[0].UnitPrice, 'An unknown city should use the country rate');
        Assert.isTrue(getCalculation(quote.Id).contains('country average'), 'The calculation should say it used the average');
    }

    @isTest
    static void shouldUseCustomerShipping_WhenCustomerHasOne() {
        Id customerId = getCustomerId();
        update new Account(Id = customerId, ShippingCity = 'Leiria', ShippingCountry = 'Portugal');
        Quote quote = createQuoteWithLoad(customerId, 'EUR');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Portugal_Leiria', LOAD_KG), getTransportLines(quote.Id)[0].UnitPrice, 'The customer shipping address comes before billing');
    }

    @isTest
    static void shouldUseQuoteShipping_WhenQuoteHasOne() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        update new Quote(Id = quote.Id, ShippingCity = 'Aveiro', ShippingCountry = 'Portugal');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Portugal_Aveiro', LOAD_KG), getTransportLines(quote.Id)[0].UnitPrice, 'The quote address comes first');
    }

    @isTest
    static void shouldRecalculate_WhenQuoteAddressChanges() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        update new Quote(Id = quote.Id, ShippingCity = 'Leiria', ShippingCountry = 'Portugal');
        Test.stopTest();
        Assert.areEqual(expectedEuroCharge('Portugal_Leiria', LOAD_KG), getTransportLines(quote.Id)[0].UnitPrice, 'A new delivery address should give a new price');
    }

    @isTest
    static void shouldConvertToQuoteCurrency_WhenRateInAnotherCurrency() {
        Map<String, Decimal> rates = new Map<String, Decimal>();
        for (CurrencyType rate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsoCode IN ('EUR', 'RSD')]) {
            rates.put(rate.IsoCode, rate.ConversionRate);
        }
        Id customerId = CabopolTestDataFactory.createDeliveryCustomer('Novi Sad', 'Serbia').Id;
        Quote quote = createQuoteWithLoad(customerId, 'RSD');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Decimal euros = QuoteTransportationService.calculateCharge(Transportation_Rate__mdt.getInstance('Serbia_Novi_Sad'), LOAD_KG);
        Decimal expected = (euros / rates.get('EUR') * rates.get('RSD')).setScale(2, System.RoundingMode.HALF_UP);
        Assert.areEqual(expected, getTransportLines(quote.Id)[0].UnitPrice, 'A rate in EUR should become RSD on an RSD quote');
    }

    @isTest
    static void shouldBlockSave_WhenCountryHasNoRate() {
        Id customerId = CabopolTestDataFactory.createDeliveryCustomer('Rome', 'Italy').Id;
        Quote quote = createQuoteWithLoad(customerId, 'EUR');
        Test.startTest();
        try {
            setNeeded(quote.Id, 'Yes');
            Assert.fail('Expected the save to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('No transportation rate'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldBlockProduct_WhenCountryLosesItsRate() {
        Id customerId = getCustomerId();
        Quote quote = createQuote(customerId, 'EUR');
        setNeeded(quote.Id, 'Yes');
        update new Account(Id = customerId, BillingCity = 'Rome', BillingCountry = 'Italy');
        Test.startTest();
        try {
            addProduct(quote.Id, COMPOUND_CODE, 'EUR', LOAD_KG);
            Assert.fail('Expected the product to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('No transportation rate'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldBlockSave_WhenPriceBookHasNoTransportation() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        delete [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :QuoteTransportationService.TRANSPORT_PRODUCT_CODE AND CurrencyIsoCode = 'EUR'];
        Test.startTest();
        try {
            setNeeded(quote.Id, 'Yes');
            Assert.fail('Expected the save to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('price book'), 'The message should explain the problem');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldAddNothing_WhenAnswerIsNo() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(quote.Id, 'No');
        Test.stopTest();
        Assert.isTrue(getTransportLines(quote.Id).isEmpty(), 'No should add nothing');
    }

    @isTest
    static void shouldReturnNoProblems_WhenQuoteIdsAreNull() {
        Test.startTest();
        Map<Id, String> problems = QuoteTransportationService.synchronize(null);
        Test.stopTest();
        Assert.isTrue(problems.isEmpty(), 'Null input should do nothing');
    }

    @isTest
    static void shouldInheritAnswer_WhenNewQuoteCreatedOnSyncedDeal() {
        Quote firstQuote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(firstQuote.Id, 'Yes');
        startSync(firstQuote);
        Opportunity deal = getDeal(firstQuote.Id);
        Test.startTest();
        Quote secondQuote = CabopolTestDataFactory.createQuotes(new List<Opportunity>{ deal })[0];
        Test.stopTest();
        Assert.areEqual('Yes', [SELECT Transportation_Needed__c FROM Quote WHERE Id = :secondQuote.Id].Transportation_Needed__c, 'A new quote should start from the answer the deal shows');
    }

    @isTest
    static void shouldNotChangeDeal_WhenQuoteIsNotSyncing() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Opportunity deal = getDeal(quote.Id);
        Assert.isNull(deal.Quote_Transportation_Needed__c, 'The deal only follows a synced quote');
        Assert.areEqual(0, countTransportLines(deal), 'The deal gets the line only through sync');
    }

    @isTest
    static void shouldCopyLineToDeal_WhenSyncStarts() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        startSync(quote);
        Test.stopTest();
        Assert.areEqual(1, countTransportLines(getDeal(quote.Id)), 'Sync should carry the Transportation line to the deal');
    }

    @isTest
    static void shouldShowAnswerOnDeal_WhenSyncStarts() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        Test.startTest();
        startSync(quote);
        Test.stopTest();
        Opportunity deal = getDeal(quote.Id);
        Assert.areEqual('Yes', deal.Quote_Transportation_Needed__c, 'The deal should show the quote answer');
        Assert.areEqual(getCalculation(quote.Id), deal.Quote_Transportation_Calculation__c, 'The deal should show the quote calculation');
    }

    @isTest
    static void shouldUpdateDeal_WhenSyncedQuoteSetToYes() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        startSync(quote);
        Test.startTest();
        setNeeded(quote.Id, 'Yes');
        Test.stopTest();
        Opportunity deal = getDeal(quote.Id);
        Assert.areEqual('Yes', deal.Quote_Transportation_Needed__c, 'A synced deal should follow the answer');
        Assert.areEqual(1, countTransportLines(deal), 'A synced deal should get the line');
    }

    @isTest
    static void shouldRemoveLineFromDeal_WhenSyncedQuoteChangedToNo() {
        Quote quote = createQuoteWithLoad(getCustomerId(), 'EUR');
        setNeeded(quote.Id, 'Yes');
        startSync(quote);
        Test.startTest();
        setNeeded(quote.Id, 'No');
        Test.stopTest();
        Opportunity deal = getDeal(quote.Id);
        Assert.areEqual('No', deal.Quote_Transportation_Needed__c, 'A synced deal should follow the answer');
        Assert.areEqual(0, countTransportLines(deal), 'A synced deal should lose the line');
    }

    @isTest
    static void shouldAddLineToEveryQuote_WhenManyQuotesSetToYes() {
        List<Opportunity> deals = CabopolTestDataFactory.createDeals(getCustomerId(), 'EUR', BULK_SIZE);
        List<Quote> quotes = CabopolTestDataFactory.createQuotes(deals);
        PricebookEntry entry = [SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode = :COMPOUND_CODE AND CurrencyIsoCode = 'EUR' LIMIT 1];
        List<QuoteLineItem> lines = new List<QuoteLineItem>();
        for (Quote quote : quotes) {
            lines.add(new QuoteLineItem(QuoteId = quote.Id, PricebookEntryId = entry.Id, Product2Id = entry.Product2Id, Quantity = LOAD_KG, UnitPrice = 2));
            quote.Transportation_Needed__c = 'Yes';
        }
        insert lines;
        Test.startTest();
        update quotes;
        Test.stopTest();
        Assert.areEqual(BULK_SIZE, [SELECT COUNT() FROM QuoteLineItem WHERE Product2.ProductCode = :QuoteTransportationService.TRANSPORT_PRODUCT_CODE], 'Every quote should get one line');
    }
}