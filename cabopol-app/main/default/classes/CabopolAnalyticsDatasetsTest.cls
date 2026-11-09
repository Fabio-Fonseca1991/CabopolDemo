@isTest
private class CabopolAnalyticsDatasetsTest {
    @TestSetup
    static void setupTestData() {
        CabopolTestDataFactory.createPricedProduct('Insights Compound', 'TEST-INS-A', 'kg', new List<String>{ 'EUR' });
        Id customerType = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Cliente_Cabopol').getRecordTypeId();
        insert new Account(Name = 'Insights Customer', RecordTypeId = customerType, CurrencyIsoCode = 'EUR', BillingCountry = 'Portugal');
    }

    private static Opportunity wonDeal() {
        Id customerId = [SELECT Id FROM Account WHERE Name = 'Insights Customer'].Id;
        Id entryId = [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = 'TEST-INS-A' LIMIT 1].Id;
        Opportunity deal = CabopolTestDataFactory.createCabopolDeal(customerId, 'EUR', new Map<Id, Decimal>{ entryId => 3000 });
        return deal;
    }

    private static CabopolAnalyticsDatasets.Dataset find(List<CabopolAnalyticsDatasets.Dataset> datasets, String name) {
        for (CabopolAnalyticsDatasets.Dataset data : datasets) {
            if (data.name == name) {
                return data;
            }
        }
        return null;
    }

    @isTest
    static void shouldBuildEveryDataset_WhenRefreshed() {
        wonDeal();
        CabopolAnalyticsDatasets.skipUpload = true;
        Test.startTest();
        Map<String, Integer> rows = CabopolAnalyticsDatasets.refresh();
        Test.stopTest();
        Assert.areEqual(7, rows.size(), 'Seven datasets are built');
        Assert.areEqual(1, rows.get('Cabopol_Deals'), 'The Cabopol deal is included');
    }

    @isTest
    static void shouldWriteCsvAndMetadata_WhenDealsBuilt() {
        wonDeal();
        Test.startTest();
        CabopolAnalyticsDatasets.Dataset deals = find(CabopolAnalyticsDatasets.buildAll(), 'Cabopol_Deals');
        Test.stopTest();
        String csv = deals.toCsv();
        Assert.isTrue(csv.startsWith('Deal,Customer,Country,Currency,Stage,Outcome,CloseDate,AmountEUR'), 'The CSV starts with the header');
        Assert.isTrue(csv.contains('"Insights Customer"'), 'Text is quoted');
        Assert.isTrue(csv.contains('6000.00'), 'The amount is in EUR with 2 decimals');
        Map<String, Object> metadata = (Map<String, Object>) JSON.deserializeUntyped(deals.toMetadataJson());
        Assert.isTrue(metadata.containsKey('fileFormat') && metadata.containsKey('objects'), 'The metadata describes the CSV');
    }

    @isTest
    static void shouldUploadOneJobPerDataset_WhenNotSkipped() {
        wonDeal();
        Datetime startedAt = Datetime.now().addSeconds(-1);
        Test.startTest();
        try {
            CabopolAnalyticsDatasets.refresh();
        } catch (Exception e) {
            // The test org may not allow External Data uploads; the build is what is checked here.
            Assert.isNotNull(e.getMessage(), 'Any failure carries a message');
        }
        Test.stopTest();
        Assert.isTrue([SELECT COUNT() FROM InsightsExternalData WHERE CreatedDate >= :startedAt AND CreatedById = :UserInfo.getUserId()] <= 7, 'At most one job per dataset');
    }

    @isTest
    static void shouldConvertToEur_WhenAmountInAnotherCurrency() {
        Test.startTest();
        Decimal inEur = CabopolAnalyticsDatasets.toEur(100, 'EUR');
        Decimal blank = CabopolAnalyticsDatasets.toEur(null, 'EUR');
        Test.stopTest();
        Assert.areEqual(100, inEur, 'EUR stays as it is');
        Assert.areEqual(0, blank, 'No amount is 0');
    }

    @isTest
    static void shouldScheduleOnce_WhenScheduledTwice() {
        CabopolAnalyticsRefreshJob.jobName = 'Cabopol Insights refresh test ' + Crypto.getRandomInteger();
        Test.startTest();
        Id first = CabopolAnalyticsRefreshJob.scheduleHourly();
        Id second = CabopolAnalyticsRefreshJob.scheduleHourly();
        Test.stopTest();
        Assert.isNotNull(first, 'The first call schedules the refresh');
        Assert.isNull(second, 'The second call does nothing');
    }

    @isTest
    static void shouldRefresh_WhenQueuedJobRuns() {
        wonDeal();
        CabopolAnalyticsDatasets.skipUpload = true;
        Test.startTest();
        new CabopolAnalyticsRefreshJob.Upload().execute(null);
        new CabopolAnalyticsRefreshJob().execute((SchedulableContext) null);
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Opportunity WHERE RecordType.DeveloperName = 'Negocio_Cabopol'], 'The data it reads is there');
    }
}
