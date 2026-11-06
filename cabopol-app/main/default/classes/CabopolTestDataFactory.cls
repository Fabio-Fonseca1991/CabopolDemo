/**
 * Builds Cabopol test records. Named to avoid clashing with test factories already in the SDO org.
 */
@isTest
public class CabopolTestDataFactory {
    /**
     * @param count Number of customers.
     * @param doInsert Whether to insert them.
     * @return The customers.
     */
    public static List<Account> createCustomers(Integer count, Boolean doInsert) {
        List<Account> customers = new List<Account>();
        for (Integer i = 0; i < count; i++) {
            customers.add(new Account(Name = 'Payment Test Customer ' + i));
        }
        if (doInsert) {
            insert customers;
        }
        return customers;
    }

    /**
     * @param customerId Customer the entry belongs to.
     * @param entryType Entry type API value, such as Debito or Credito.
     * @param status Entry status API value, such as Em Aberto or Regularizado.
     * @param dueDate Due date.
     * @return An uninserted statement entry.
     */
    public static Conta_Corrente__c buildStatementEntry(Id customerId, String entryType, String status, Date dueDate) {
        return new Conta_Corrente__c(Name = 'ST TEST', Cliente__c = customerId, Tipo_Movimento__c = entryType, Estado__c = status, Data_Documento__c = dueDate, Data_Vencimento__c = dueDate, Valor__c = 100);
    }
}