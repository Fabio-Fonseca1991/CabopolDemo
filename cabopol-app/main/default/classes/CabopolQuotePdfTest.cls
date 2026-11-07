@isTest
private class CabopolQuotePdfTest {
    private static final String COMPOUND = 'TEST-PDF-C';

    @TestSetup
    static void setupTestData() {
        Map<String, PricebookEntry> entries = CabopolTestDataFactory.createPricedProduct('Test Compound', COMPOUND, 'kg', new List<String>{ 'EUR' });
        Account customer = CabopolTestDataFactory.createDeliveryCustomer('Leiria', 'Portugal');
        Opportunity deal = CabopolTestDataFactory.createDeals(customer.Id, 'EUR', 1)[0];
        Quote quote = CabopolTestDataFactory.createQuotes(new List<Opportunity>{ deal })[0];
        insert new QuoteLineItem(QuoteId = quote.Id, PricebookEntryId = entries.get('EUR').Id, Product2Id = entries.get('EUR').Product2Id, Quantity = 15000, UnitPrice = 1.6);
    }

    private static CabopolQuotePdfController controller() {
        Quote quote = [SELECT Id FROM Quote LIMIT 1];
        return new CabopolQuotePdfController(new ApexPages.StandardController(quote));
    }

    @isTest
    static void shouldGroupThousands_WhenFormattingNumber() {
        Test.startTest();
        String formatted = CabopolQuotePdfController.formatNumber(1234567.891, 2);
        Test.stopTest();
        Assert.areEqual('1 234 567,89', formatted, 'Thousands get a space and decimals a comma');
    }

    @isTest
    static void shouldKeepSign_WhenNumberIsNegative() {
        Test.startTest();
        String formatted = CabopolQuotePdfController.formatNumber(-1500, 0);
        Test.stopTest();
        Assert.areEqual('-1 500', formatted, 'A negative number keeps its sign');
    }

    @isTest
    static void shouldReturnBlank_WhenNumberIsNull() {
        Test.startTest();
        String formatted = CabopolQuotePdfController.formatNumber(null, 2);
        Test.stopTest();
        Assert.areEqual('', formatted, 'A missing number prints as nothing');
    }

    @isTest
    static void shouldPrintEachLine_WhenQuoteHasProducts() {
        Test.startTest();
        CabopolQuotePdfController pdf = controller();
        Test.stopTest();
        Assert.areEqual(1, pdf.lines.size(), 'Each quote line should be printed');
        Assert.areEqual('15 000', pdf.lines[0].quantity, 'The quantity should be in kg with grouped thousands');
        Assert.areEqual('1,60', pdf.lines[0].unitPrice, 'A unit price has two decimals');
        Assert.areEqual('24 000,00', pdf.lines[0].amount, 'The line amount should have two decimals');
    }

    @isTest
    static void shouldPrintTotalAndAddress_WhenQuoteLoads() {
        Test.startTest();
        CabopolQuotePdfController pdf = controller();
        Test.stopTest();
        Assert.areEqual('24 000,00', pdf.total, 'The total should match the lines');
        Assert.isTrue(String.join(pdf.customerAddress, ' ').contains('Leiria'), 'The customer address should come from the account');
        Assert.areEqual('Not included', pdf.transportation, 'Transportation is only included when the quote says so');
    }

    @isTest
    static void shouldShowDiscount_WhenQuoteHasOne() {
        QuoteLineItem line = [SELECT Id FROM QuoteLineItem LIMIT 1];
        update new QuoteLineItem(Id = line.Id, Discount = 10);
        Test.startTest();
        CabopolQuotePdfController pdf = controller();
        Test.stopTest();
        Assert.areEqual('10,0%', pdf.lines[0].discount, 'The line discount should print');
        Assert.areEqual('21 600,00', pdf.lines[0].amount, 'The line amount should be after the discount');
        Assert.areEqual('21 600,00', pdf.total, 'The total should be after the discount');
    }

    @isTest
    static void shouldSaveQuotePdf_WhenActionRuns() {
        GenerateQuotePdfAction.Request request = new GenerateQuotePdfAction.Request();
        request.quoteId = [SELECT Id FROM Quote LIMIT 1].Id;
        Test.startTest();
        GenerateQuotePdfAction.Response response = GenerateQuotePdfAction.generate(new List<GenerateQuotePdfAction.Request>{ request })[0];
        Test.stopTest();
        Assert.isTrue(response.isSuccess, 'The PDF should be saved');
        Assert.areEqual(1, [SELECT COUNT() FROM QuoteDocument WHERE QuoteId = :request.quoteId], 'It should appear under Quote PDFs');
    }

    @isTest
    static void shouldReportProblem_WhenQuoteIsMissing() {
        Quote quote = [SELECT Id FROM Quote LIMIT 1];
        GenerateQuotePdfAction.Request request = new GenerateQuotePdfAction.Request();
        request.quoteId = quote.Id;
        delete quote;
        Test.startTest();
        GenerateQuotePdfAction.Response response = GenerateQuotePdfAction.generate(new List<GenerateQuotePdfAction.Request>{ request })[0];
        Test.stopTest();
        Assert.isFalse(response.isSuccess, 'A missing quote cannot get a PDF');
        Assert.isTrue(response.message.startsWith('The PDF could not be created'), 'The message should explain it');
    }
}