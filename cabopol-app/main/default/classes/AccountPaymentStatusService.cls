/**
 * Keeps each customer's payment fields in step with its account statement.
 * The statement is linked by a lookup, so a roll-up summary field is not available.
 * The Payment Status formulas read these fields to show the coloured dot and label.
 * Uses system mode so that the summary stays correct for any user who edits a statement entry.
 */
public with sharing class AccountPaymentStatusService {
    private static final String ENTRY_TYPE_DEBIT = 'Debito';
    private static final String ENTRY_TYPE_CREDIT = 'Credito';
    private static final String ENTRY_STATUS_OPEN = 'Em Aberto';

    /**
     * Recalculates the open entry count, oldest open due date and open amount for the given customers.
     * The open amount is in each customer's currency, net of credits on the same invoice.
     * Only customers whose values changed are updated.
     *
     * @param accountIds Customers to recalculate. Null values are ignored.
     * @example
     * AccountPaymentStatusService.recalculate(new Set<Id>{ accountId });
     */
    public static void recalculate(Set<Id> accountIds) {
        if (accountIds == null) {
            return;
        }
        Set<Id> targetIds = new Set<Id>(accountIds);
        targetIds.remove(null);
        if (targetIds.isEmpty()) {
            return;
        }
        List<Account> customers = [SELECT Id, CurrencyIsoCode, Open_Statement_Entries__c, Oldest_Open_Due_Date__c, Open_Amount__c FROM Account WHERE Id IN :targetIds WITH SYSTEM_MODE];
        Map<Id, String> currencyByAccountId = new Map<Id, String>();
        for (Account customer : customers) {
            currencyByAccountId.put(customer.Id, customer.CurrencyIsoCode);
        }
        Map<Id, OpenSummary> summaryByAccountId = buildSummaries(currencyByAccountId);
        List<Account> changedAccounts = new List<Account>();
        for (Account customer : customers) {
            OpenSummary summary = summaryByAccountId.get(customer.Id) ?? new OpenSummary();
            if (customer.Open_Statement_Entries__c != summary.entryCount || customer.Oldest_Open_Due_Date__c != summary.oldestDue || customer.Open_Amount__c != summary.amount) {
                changedAccounts.add(new Account(Id = customer.Id, Open_Statement_Entries__c = summary.entryCount, Oldest_Open_Due_Date__c = summary.oldestDue, Open_Amount__c = summary.amount));
            }
        }
        if (!changedAccounts.isEmpty()) {
            Database.update(changedAccounts, AccessLevel.SYSTEM_MODE);
        }
    }

    /**
     * Collects the customers affected by a change to statement entries, including the previous
     * customer when an entry moves to another one.
     *
     * @param newEntries Entries after the change, or null on delete.
     * @param oldEntries Entries before the change, or null on insert and undelete.
     * @return The customer ids to recalculate. Never null.
     */
    public static Set<Id> getAffectedAccountIds(List<Conta_Corrente__c> newEntries, List<Conta_Corrente__c> oldEntries) {
        Set<Id> accountIds = new Set<Id>();
        for (Conta_Corrente__c entry : newEntries ?? new List<Conta_Corrente__c>()) {
            accountIds.add(entry.Cliente__c);
        }
        for (Conta_Corrente__c entry : oldEntries ?? new List<Conta_Corrente__c>()) {
            accountIds.add(entry.Cliente__c);
        }
        accountIds.remove(null);
        return accountIds;
    }

    private static Map<Id, OpenSummary> buildSummaries(Map<Id, String> currencyByAccountId) {
        Set<Id> accountIds = currencyByAccountId.keySet();
        List<Conta_Corrente__c> debits = [
            SELECT Cliente__c, Fatura__c, Valor__c, CurrencyIsoCode, Data_Vencimento__c
            FROM Conta_Corrente__c
            WHERE Cliente__c IN :accountIds AND Tipo_Movimento__c = :ENTRY_TYPE_DEBIT AND Estado__c = :ENTRY_STATUS_OPEN
            WITH SYSTEM_MODE
        ];
        Map<String, Decimal> rateByCurrency = getRates();
        Map<Id, Decimal> creditByInvoiceId = getCreditsByInvoice(debits, currencyByAccountId, rateByCurrency);
        Map<Id, OpenSummary> summaryByAccountId = new Map<Id, OpenSummary>();
        for (Conta_Corrente__c debit : debits) {
            Decimal amount = convert(debit.Valor__c, debit.CurrencyIsoCode, currencyByAccountId.get(debit.Cliente__c), rateByCurrency);
            Decimal credit = debit.Fatura__c == null ? 0 : (creditByInvoiceId.get(debit.Fatura__c) ?? 0);
            Decimal used = Math.min(credit, amount);
            if (debit.Fatura__c != null) {
                creditByInvoiceId.put(debit.Fatura__c, credit - used);
            }
            OpenSummary summary = summaryByAccountId.get(debit.Cliente__c) ?? new OpenSummary();
            summary.add(amount - used, debit.Data_Vencimento__c);
            summaryByAccountId.put(debit.Cliente__c, summary);
        }
        return summaryByAccountId;
    }

    private static Map<Id, Decimal> getCreditsByInvoice(List<Conta_Corrente__c> debits, Map<Id, String> currencyByAccountId, Map<String, Decimal> rateByCurrency) {
        Set<Id> invoiceIds = new Set<Id>();
        for (Conta_Corrente__c debit : debits) {
            invoiceIds.add(debit.Fatura__c);
        }
        invoiceIds.remove(null);
        Map<Id, Decimal> creditByInvoiceId = new Map<Id, Decimal>();
        if (invoiceIds.isEmpty()) {
            return creditByInvoiceId;
        }
        for (Conta_Corrente__c credit : [SELECT Cliente__c, Fatura__c, Valor__c, CurrencyIsoCode FROM Conta_Corrente__c WHERE Fatura__c IN :invoiceIds AND Tipo_Movimento__c = :ENTRY_TYPE_CREDIT WITH SYSTEM_MODE]) {
            Decimal amount = convert(credit.Valor__c, credit.CurrencyIsoCode, currencyByAccountId.get(credit.Cliente__c), rateByCurrency);
            creditByInvoiceId.put(credit.Fatura__c, (creditByInvoiceId.get(credit.Fatura__c) ?? 0) + amount);
        }
        return creditByInvoiceId;
    }

    private static Map<String, Decimal> getRates() {
        Map<String, Decimal> rateByCurrency = new Map<String, Decimal>();
        for (CurrencyType currencyRate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsActive = true WITH SYSTEM_MODE]) {
            rateByCurrency.put(currencyRate.IsoCode, currencyRate.ConversionRate);
        }
        return rateByCurrency;
    }

    private static Decimal convert(Decimal amount, String fromCurrency, String toCurrency, Map<String, Decimal> rateByCurrency) {
        Decimal value = amount ?? 0;
        if (fromCurrency == toCurrency || !rateByCurrency.containsKey(fromCurrency) || !rateByCurrency.containsKey(toCurrency)) {
            return value;
        }
        return value / rateByCurrency.get(fromCurrency) * rateByCurrency.get(toCurrency);
    }

    private class OpenSummary {
        public Decimal entryCount = 0;
        public Date oldestDue;
        public Decimal amount = 0;

        public void add(Decimal openAmount, Date dueDate) {
            entryCount += 1;
            amount = (amount + openAmount).setScale(2, System.RoundingMode.HALF_UP);
            if (dueDate != null && (oldestDue == null || dueDate < oldestDue)) {
                oldestDue = dueDate;
            }
        }
    }
}