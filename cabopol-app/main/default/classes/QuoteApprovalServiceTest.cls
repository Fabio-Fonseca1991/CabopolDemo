@isTest
private class QuoteApprovalServiceTest {
    private static final String COMPOUND = 'TEST-QA-A';
    private static final Decimal THRESHOLD_KG_AT_2_EUR = 250000;

    @TestSetup
    static void setupTestData() {
        CabopolTestDataFactory.createPricedProduct('Approval Compound', COMPOUND, 'kg', new List<String>{ 'EUR' });
        CabopolTestDataFactory.createCustomers(1, true);
    }

    private static Id entryId() {
        return [SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :COMPOUND AND CurrencyIsoCode = 'EUR' LIMIT 1].Id;
    }

    // A Cabopol deal and a quote on it with one line at 2 EUR per kg.
    private static Quote quoteWith(Decimal weightKg, Decimal discount) {
        Opportunity deal = CabopolTestDataFactory.createCabopolDeal([SELECT Id FROM Account LIMIT 1].Id, 'EUR', new Map<Id, Decimal>{ entryId() => 1000 });
        Quote quoted = new Quote(Name = 'Approval Test Quote', OpportunityId = deal.Id, Pricebook2Id = Test.getStandardPricebookId());
        insert quoted;
        insert new QuoteLineItem(QuoteId = quoted.Id, PricebookEntryId = entryId(), Quantity = weightKg, UnitPrice = 2, Discount = discount);
        return quoted;
    }

    private static Quote saved(Id quoteId) {
        return [SELECT Status, Requires_Approval__c, Approval_Valid__c, Approval_Status__c, Approval_Granted__c, Total_EUR__c FROM Quote WHERE Id = :quoteId];
    }

    private static User newUser(String alias, Id managerId) {
        return new User(
            Alias = alias,
            Email = alias + '@example.com',
            Username = alias + '.' + Crypto.getRandomInteger() + '@cabopol-test.example.com',
            LastName = 'Approval ' + alias,
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'System Administrator'].Id,
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'pt_PT',
            TimeZoneSidKey = 'Europe/Lisbon',
            DefaultCurrencyIsoCode = 'EUR',
            CurrencyIsoCode = 'EUR',
            ManagerId = managerId
        );
    }

    // Submits the quote as a rep and approves it as the rep's manager, as in the demo.
    private static void submitAndApprove(Id quoteId) {
        User manager = newUser('qamgr', null);
        User rep;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert manager;
            rep = newUser('qarep', manager.Id);
            insert rep;
        }
        System.runAs(rep) {
            Approval.ProcessSubmitRequest request = new Approval.ProcessSubmitRequest();
            request.setObjectId(quoteId);
            Approval.ProcessResult submitted = Approval.process(request);
            Assert.isTrue(submitted.isSuccess(), 'The quote can be submitted');
        }
        Assert.areEqual('In Review', saved(quoteId).Status, 'Submitting puts the quote In Review');
        System.runAs(manager) {
            Approval.ProcessWorkitemRequest decision = new Approval.ProcessWorkitemRequest();
            decision.setWorkitemId([SELECT Id FROM ProcessInstanceWorkitem WHERE ProcessInstance.TargetObjectId = :quoteId LIMIT 1].Id);
            decision.setAction('Approve');
            Assert.isTrue(Approval.process(decision).isSuccess(), 'The manager can approve');
        }
    }

    @isTest
    static void shouldNeedReview_WhenTotalReachesThreshold() {
        Test.startTest();
        Quote quoted = quoteWith(THRESHOLD_KG_AT_2_EUR, null);
        Test.stopTest();
        Quote result = saved(quoted.Id);
        Assert.isTrue(result.Requires_Approval__c, 'EUR 500,000 needs approval');
        Assert.areEqual(QuoteApprovalService.NEEDS_REVIEW, result.Status, 'The quote moves to Needs Review by itself');
        Assert.areEqual('Required', result.Approval_Status__c, 'The approval shows as required');
    }

    @isTest
    static void shouldNeedReview_WhenDiscountAboveMax() {
        Test.startTest();
        Quote quoted = quoteWith(1000, 6);
        Test.stopTest();
        Assert.areEqual(QuoteApprovalService.NEEDS_REVIEW, saved(quoted.Id).Status, 'A 6% discount needs approval');
    }

    @isTest
    static void shouldStayDraft_WhenWithinLimits() {
        Test.startTest();
        Quote quoted = quoteWith(1000, 5);
        Test.stopTest();
        Quote result = saved(quoted.Id);
        Assert.isFalse(result.Requires_Approval__c, 'A 5% discount on a small quote needs no approval');
        Assert.areEqual(QuoteApprovalService.DRAFT, result.Status, 'The quote stays Draft');
        Assert.areEqual('Not needed', result.Approval_Status__c, 'The approval shows as not needed');
    }

    @isTest
    static void shouldMeasureInEur_WhenQuoteInAnotherCurrency() {
        List<CurrencyType> rates = [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsActive = true AND IsCorporate = false LIMIT 1];
        if (rates.isEmpty()) {
            return;
        }
        Quote foreign = (Quote) JSON.deserialize('{"attributes":{"type":"Quote"},"TotalPrice":1000000,"CurrencyIsoCode":"' + rates[0].IsoCode + '"}', Quote.class);
        Test.startTest();
        Decimal inEur = QuoteApprovalService.totalInEur(foreign);
        Test.stopTest();
        Assert.areEqual((1000000 / rates[0].ConversionRate).setScale(2, System.RoundingMode.HALF_UP), inEur, 'The total is converted at the org rate');
    }

    @isTest
    static void shouldBlockPresenting_WhenApprovalMissing() {
        Quote quoted = quoteWith(THRESHOLD_KG_AT_2_EUR, null);
        Test.startTest();
        try {
            update new Quote(Id = quoted.Id, Status = 'Presented');
            Assert.fail('Expected presenting to be blocked');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('needs approval'), 'The message explains why');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldApprove_WhenManagerApproves() {
        Quote quoted = quoteWith(THRESHOLD_KG_AT_2_EUR, null);
        Test.startTest();
        submitAndApprove(quoted.Id);
        Test.stopTest();
        Quote result = saved(quoted.Id);
        Assert.areEqual('Approved', result.Status, 'Approval sets the quote to Approved');
        Assert.isTrue(result.Approval_Valid__c, 'The approval covers the quote as it is');
        update new Quote(Id = quoted.Id, Status = 'Presented');
        Assert.areEqual('Presented', saved(quoted.Id).Status, 'An approved quote can be presented');
    }

    @isTest
    static void shouldNeedApprovalAgain_WhenTotalChangesAfterApproval() {
        Quote quoted = quoteWith(THRESHOLD_KG_AT_2_EUR, null);
        submitAndApprove(quoted.Id);
        Test.startTest();
        insert new QuoteLineItem(QuoteId = quoted.Id, PricebookEntryId = entryId(), Quantity = 1000, UnitPrice = 2);
        Test.stopTest();
        Quote result = saved(quoted.Id);
        Assert.isFalse(result.Approval_Valid__c, 'The approval no longer matches the total');
        Assert.areEqual(QuoteApprovalService.NEEDS_REVIEW, result.Status, 'The quote needs approval again');
    }

    @isTest
    static void shouldReturnToDraft_WhenNoLongerNeeded() {
        Quote quoted = quoteWith(THRESHOLD_KG_AT_2_EUR, null);
        Test.startTest();
        update new QuoteLineItem(Id = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quoted.Id].Id, Quantity = 1000);
        Test.stopTest();
        Assert.areEqual(QuoteApprovalService.DRAFT, saved(quoted.Id).Status, 'A quote under the limits goes back to Draft');
    }
}