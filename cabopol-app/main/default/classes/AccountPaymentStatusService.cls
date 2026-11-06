/**
 * Keeps each customer's payment fields in step with its account statement.
 * The statement is linked by a lookup, so a roll-up summary field is not available.
 * The Payment_Status__c formula reads these fields to show the coloured dot.
 * Uses system mode so that the summary stays correct for any user who edits a statement entry.
 */
public with sharing class AccountPaymentStatusService {
    private static final String ENTRY_TYPE_DEBIT = 'Debito';
    private static final String ENTRY_STATUS_OPEN = 'Em Aberto';
    private static final String RESULT_ACCOUNT = 'accountId';
    private static final String RESULT_COUNT = 'openCount';
    private static final String RESULT_OLDEST = 'oldestDue';

    /**
     * Recalculates the open entry count and oldest open due date for the given customers.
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
        Map<Id, AggregateResult> summaryByAccountId = getOpenSummaries(targetIds);
        List<Account> changedAccounts = new List<Account>();
        for (Account customer : [SELECT Id, Open_Statement_Entries__c, Oldest_Open_Due_Date__c FROM Account WHERE Id IN :targetIds WITH SYSTEM_MODE]) {
            AggregateResult summary = summaryByAccountId.get(customer.Id);
            Decimal openCount = summary == null ? 0 : (Decimal) summary.get(RESULT_COUNT);
            Date oldestDue = summary == null ? null : (Date) summary.get(RESULT_OLDEST);
            if ((customer.Open_Statement_Entries__c ?? 0) != openCount || customer.Oldest_Open_Due_Date__c != oldestDue) {
                changedAccounts.add(new Account(Id = customer.Id, Open_Statement_Entries__c = openCount, Oldest_Open_Due_Date__c = oldestDue));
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

    private static Map<Id, AggregateResult> getOpenSummaries(Set<Id> accountIds) {
        Map<Id, AggregateResult> summaryByAccountId = new Map<Id, AggregateResult>();
        for (AggregateResult row : [
            SELECT Cliente__c accountId, COUNT(Id) openCount, MIN(Data_Vencimento__c) oldestDue
            FROM Conta_Corrente__c
            WHERE Cliente__c IN :accountIds AND Tipo_Movimento__c = :ENTRY_TYPE_DEBIT AND Estado__c = :ENTRY_STATUS_OPEN
            WITH SYSTEM_MODE
            GROUP BY Cliente__c
        ]) {
            summaryByAccountId.put((Id) row.get(RESULT_ACCOUNT), row);
        }
        return summaryByAccountId;
    }
}