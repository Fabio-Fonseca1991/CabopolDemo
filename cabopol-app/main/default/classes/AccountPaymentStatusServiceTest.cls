@isTest
private class AccountPaymentStatusServiceTest {
    private static final String DEBIT = 'Debito';
    private static final String CREDIT = 'Credito';
    private static final String OPEN_STATUS = 'Em Aberto';
    private static final String SETTLED = 'Regularizado';
    private static final Integer BULK_SIZE = 251;

    @TestSetup
    static void setupTestData() {
        CabopolTestDataFactory.createCustomers(2, true);
    }

    private static List<Account> getCustomers() {
        return [SELECT Id, Open_Statement_Entries__c, Oldest_Open_Due_Date__c, Payment_Status__c, Payment_Status_Label__c, Open_Amount__c, Days_Overdue__c FROM Account WHERE Name LIKE 'Payment Test Customer%' ORDER BY Name];
    }

    private static Account getCustomer(Id customerId) {
        return [SELECT Id, Open_Statement_Entries__c, Oldest_Open_Due_Date__c, Payment_Status__c, Payment_Status_Label__c, Open_Amount__c, Days_Overdue__c FROM Account WHERE Id = :customerId];
    }

    @isTest
    static void shouldSumOpenAmount_WhenSeveralDebitsOpen() {
        Id customerId = getCustomers()[0].Id;
        Conta_Corrente__c first = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(5));
        Conta_Corrente__c second = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(9));
        second.Valor__c = 250;
        Test.startTest();
        insert new List<Conta_Corrente__c>{ first, second };
        Test.stopTest();
        Assert.areEqual(350, getCustomer(customerId).Open_Amount__c, 'Open amount should add up the open debits');
    }

    @isTest
    static void shouldSubtractCredit_WhenInvoiceIsPartlyPaid() {
        Id customerId = getCustomers()[0].Id;
        Id invoiceId = CabopolTestDataFactory.createInvoice(customerId).Id;
        Conta_Corrente__c debit = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(5));
        debit.Fatura__c = invoiceId;
        Conta_Corrente__c credit = CabopolTestDataFactory.buildStatementEntry(customerId, CREDIT, SETTLED, Date.today());
        credit.Fatura__c = invoiceId;
        credit.Valor__c = 40;
        Test.startTest();
        insert new List<Conta_Corrente__c>{ debit, credit };
        Test.stopTest();
        Assert.areEqual(60, getCustomer(customerId).Open_Amount__c, 'A partial payment should reduce the open amount');
    }

    @isTest
    static void shouldConvertToCustomerCurrency_WhenEntryInAnotherCurrency() {
        Id customerId = getCustomers()[0].Id;
        Map<String, Decimal> rates = new Map<String, Decimal>();
        for (CurrencyType rate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsActive = true AND IsoCode IN ('EUR', 'USD')]) {
            rates.put(rate.IsoCode, rate.ConversionRate);
        }
        Conta_Corrente__c debit = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(5));
        debit.CurrencyIsoCode = 'USD';
        Test.startTest();
        insert debit;
        Test.stopTest();
        Decimal expected = (100 / rates.get('USD') * rates.get('EUR')).setScale(2, System.RoundingMode.HALF_UP);
        Assert.areEqual(expected, getCustomer(customerId).Open_Amount__c, 'A USD entry should count in the customer currency');
    }

    @isTest
    static void shouldCountDays_WhenEntryIsLate() {
        Id customerId = getCustomers()[0].Id;
        Integer daysLate = 12;
        Test.startTest();
        insert CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(-daysLate));
        Test.stopTest();
        Account customer = getCustomer(customerId);
        Assert.areEqual(daysLate, customer.Days_Overdue__c, 'Days overdue should count from the oldest due date');
        Assert.areEqual('Overdue', customer.Payment_Status_Label__c, 'The text label should say Overdue');
    }

    @isTest
    static void shouldLeaveDaysBlank_WhenNothingIsLate() {
        Id customerId = getCustomers()[0].Id;
        Test.startTest();
        insert CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(3));
        Test.stopTest();
        Account customer = getCustomer(customerId);
        Assert.isNull(customer.Days_Overdue__c, 'Nothing is late, so days overdue should be blank');
        Assert.areEqual('Payment pending', customer.Payment_Status_Label__c, 'The text label should say Payment pending');
    }

    @isTest
    static void shouldClearOpenAmount_WhenEntryIsSettled() {
        Id customerId = getCustomers()[0].Id;
        Conta_Corrente__c entry = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(-2));
        insert entry;
        Test.startTest();
        entry.Estado__c = SETTLED;
        update entry;
        Test.stopTest();
        Account customer = getCustomer(customerId);
        Assert.areEqual(0, customer.Open_Amount__c, 'Nothing should remain open');
        Assert.areEqual('Up to date', customer.Payment_Status_Label__c, 'The text label should say Up to date');
    }

    @isTest
    static void shouldShowUpToDate_WhenCustomerHasNoEntries() {
        Assert.isTrue(getCustomers()[0].Payment_Status__c.contains('Up to date'), 'A customer with no entries has nothing to pay');
        Assert.isTrue(getCustomers()[0].Payment_Status__c.contains('Cabopol_Dot_Green'), 'A customer with no entries shows green');
    }

    @isTest
    static void shouldShowPaymentPending_WhenOpenEntryNotYetDue() {
        Id customerId = getCustomers()[0].Id;
        Test.startTest();
        insert CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(10));
        Test.stopTest();
        Account customer = getCustomer(customerId);
        Assert.areEqual(1, customer.Open_Statement_Entries__c, 'One open debit should be counted');
        Assert.isTrue(customer.Payment_Status__c.contains('Payment pending'), 'An open entry not yet due shows Payment pending');
        Assert.isTrue(customer.Payment_Status__c.contains('Cabopol_Dot_Yellow'), 'An open entry not yet due shows yellow');
    }

    @isTest
    static void shouldShowOverdue_WhenOpenEntryIsLate() {
        Id customerId = getCustomers()[0].Id;
        Test.startTest();
        insert CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(-1));
        Test.stopTest();
        Account customer = getCustomer(customerId);
        Assert.isTrue(customer.Payment_Status__c.contains('Overdue'), 'A late open entry shows Overdue');
        Assert.isTrue(customer.Payment_Status__c.contains('Cabopol_Dot_Red'), 'A late open entry shows red');
    }

    @isTest
    static void shouldShowPaymentPending_WhenDueToday() {
        Id customerId = getCustomers()[0].Id;
        Test.startTest();
        insert CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today());
        Test.stopTest();
        Assert.isTrue(getCustomer(customerId).Payment_Status__c.contains('Cabopol_Dot_Yellow'), 'An entry due today is not yet past due');
    }

    @isTest
    static void shouldKeepOldestDueDate_WhenSeveralEntriesOpen() {
        Id customerId = getCustomers()[0].Id;
        Date oldest = Date.today().addDays(5);
        Test.startTest();
        insert new List<Conta_Corrente__c>{
            CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, oldest.addDays(20)),
            CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, oldest)
        };
        Test.stopTest();
        Account customer = getCustomer(customerId);
        Assert.areEqual(2, customer.Open_Statement_Entries__c, 'Both open debits should be counted');
        Assert.areEqual(oldest, customer.Oldest_Open_Due_Date__c, 'The earliest due date should be kept');
    }

    @isTest
    static void shouldIgnoreEntry_WhenCredit() {
        Id customerId = getCustomers()[0].Id;
        Test.startTest();
        insert CabopolTestDataFactory.buildStatementEntry(customerId, CREDIT, OPEN_STATUS, Date.today().addDays(-5));
        Test.stopTest();
        Assert.isTrue(getCustomer(customerId).Payment_Status__c.contains('Cabopol_Dot_Green'), 'A credit is not a payment to make');
    }

    @isTest
    static void shouldIgnoreEntry_WhenSettled() {
        Id customerId = getCustomers()[0].Id;
        Test.startTest();
        insert CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, SETTLED, Date.today().addDays(-5));
        Test.stopTest();
        Assert.isTrue(getCustomer(customerId).Payment_Status__c.contains('Cabopol_Dot_Green'), 'A settled debit is not a payment to make');
    }

    @isTest
    static void shouldReturnToRegulated_WhenEntryIsSettled() {
        Id customerId = getCustomers()[0].Id;
        Conta_Corrente__c entry = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(-5));
        insert entry;
        Test.startTest();
        entry.Estado__c = SETTLED;
        update entry;
        Test.stopTest();
        Account customer = getCustomer(customerId);
        Assert.areEqual(0, customer.Open_Statement_Entries__c, 'No open debit should remain');
        Assert.isNull(customer.Oldest_Open_Due_Date__c, 'The oldest due date should clear');
        Assert.isTrue(customer.Payment_Status__c.contains('Cabopol_Dot_Green'), 'Settling the only entry shows green');
    }

    @isTest
    static void shouldReturnToRegulated_WhenEntryIsDeleted() {
        Id customerId = getCustomers()[0].Id;
        Conta_Corrente__c entry = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(-5));
        insert entry;
        Test.startTest();
        delete entry;
        Test.stopTest();
        Assert.areEqual(0, getCustomer(customerId).Open_Statement_Entries__c, 'A deleted entry should not be counted');
    }

    @isTest
    static void shouldCountAgain_WhenEntryIsUndeleted() {
        Id customerId = getCustomers()[0].Id;
        Conta_Corrente__c entry = CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(-5));
        insert entry;
        delete entry;
        Test.startTest();
        undelete entry;
        Test.stopTest();
        Assert.areEqual(1, getCustomer(customerId).Open_Statement_Entries__c, 'A restored entry should be counted');
    }

    @isTest
    static void shouldUpdateBothCustomers_WhenEntryMoves() {
        List<Account> customers = getCustomers();
        Conta_Corrente__c entry = CabopolTestDataFactory.buildStatementEntry(customers[0].Id, DEBIT, OPEN_STATUS, Date.today().addDays(3));
        insert entry;
        Test.startTest();
        entry.Cliente__c = customers[1].Id;
        update entry;
        Test.stopTest();
        Assert.areEqual(0, getCustomer(customers[0].Id).Open_Statement_Entries__c, 'The previous customer should have no open entry');
        Assert.areEqual(1, getCustomer(customers[1].Id).Open_Statement_Entries__c, 'The new customer should have the open entry');
    }

    @isTest
    static void shouldCountAllEntries_WhenBulkInsert() {
        Id customerId = getCustomers()[0].Id;
        List<Conta_Corrente__c> entries = new List<Conta_Corrente__c>();
        for (Integer i = 0; i < BULK_SIZE; i++) {
            entries.add(CabopolTestDataFactory.buildStatementEntry(customerId, DEBIT, OPEN_STATUS, Date.today().addDays(1)));
        }
        Test.startTest();
        insert entries;
        Test.stopTest();
        Assert.areEqual(BULK_SIZE, getCustomer(customerId).Open_Statement_Entries__c, 'Every entry across trigger batches should be counted');
    }

    @isTest
    static void shouldDoNothing_WhenNullInput() {
        Test.startTest();
        AccountPaymentStatusService.recalculate(null);
        Test.stopTest();
        Assert.isNull(getCustomers()[0].Open_Statement_Entries__c, 'Nothing should change for null input');
    }

    @isTest
    static void shouldDoNothing_WhenEmptyInput() {
        Test.startTest();
        AccountPaymentStatusService.recalculate(new Set<Id>());
        Test.stopTest();
        Assert.isNull(getCustomers()[0].Open_Statement_Entries__c, 'Nothing should change for empty input');
    }

    @isTest
    static void shouldReturnEmptySet_WhenNoEntries() {
        Assert.isTrue(AccountPaymentStatusService.getAffectedAccountIds(null, null).isEmpty(), 'No entries should give no customers');
    }
}