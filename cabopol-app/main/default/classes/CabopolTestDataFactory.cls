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
            customers.add(new Account(Name = 'Payment Test Customer ' + i, CurrencyIsoCode = 'EUR'));
        }
        if (doInsert) {
            insert customers;
        }
        return customers;
    }

    /**
     * @param city Billing city.
     * @param country Billing country.
     * @return An inserted customer at that location.
     */
    public static Account createDeliveryCustomer(String city, String country) {
        Account customer = new Account(Name = 'Transport Test Customer ' + city, CurrencyIsoCode = 'EUR', BillingCity = city, BillingCountry = country);
        insert customer;
        return customer;
    }

    /**
     * @param name Product name.
     * @param code Product code.
     * @param unit Quantity unit of measure.
     * @param currencies Currencies to price it in, in the standard price book.
     * @return The inserted price book entries, by currency.
     */
    public static Map<String, PricebookEntry> createPricedProduct(String name, String code, String unit, List<String> currencies) {
        Product2 product = new Product2(Name = name, ProductCode = code, QuantityUnitOfMeasure = unit, IsActive = true);
        insert product;
        Map<String, PricebookEntry> entriesByCurrency = new Map<String, PricebookEntry>();
        for (String currencyCode : currencies) {
            entriesByCurrency.put(currencyCode, new PricebookEntry(Pricebook2Id = Test.getStandardPricebookId(), Product2Id = product.Id, CurrencyIsoCode = currencyCode, UnitPrice = 1, IsActive = true));
        }
        insert entriesByCurrency.values();
        return entriesByCurrency;
    }

    /**
     * @param customerId Customer the deals belong to.
     * @param currencyCode Deal currency.
     * @param count Number of deals.
     * @return The inserted open deals, on the standard price book.
     */
    public static List<Opportunity> createDeals(Id customerId, String currencyCode, Integer count) {
        List<Opportunity> deals = new List<Opportunity>();
        for (Integer i = 0; i < count; i++) {
            deals.add(new Opportunity(Name = 'Transport Test Deal ' + i, AccountId = customerId, CurrencyIsoCode = currencyCode, StageName = 'Qualification', CloseDate = Date.today().addDays(30), Pricebook2Id = Test.getStandardPricebookId()));
        }
        insert deals;
        return deals;
    }

    /**
     * @param deals Deals to quote.
     * @return One inserted quote per deal, on the standard price book.
     */
    public static List<Quote> createQuotes(List<Opportunity> deals) {
        List<Quote> quotes = new List<Quote>();
        for (Opportunity deal : deals) {
            quotes.add(new Quote(Name = 'Transport Test Quote', OpportunityId = deal.Id, Pricebook2Id = Test.getStandardPricebookId()));
        }
        insert quotes;
        return quotes;
    }

    /**
     * @param customerId Customer the entry belongs to.
     * @param entryType Entry type API value, such as Debito or Credito.
     * @param status Entry status API value, such as Em Aberto or Regularizado.
     * @param dueDate Due date.
     * @return An uninserted statement entry.
     */
    public static Conta_Corrente__c buildStatementEntry(Id customerId, String entryType, String status, Date dueDate) {
        return new Conta_Corrente__c(Name = 'ST TEST', Cliente__c = customerId, Tipo_Movimento__c = entryType, Estado__c = status, Data_Documento__c = dueDate, Data_Vencimento__c = dueDate, Valor__c = 100, CurrencyIsoCode = 'EUR');
    }

    /**
     * @param customerId Customer the invoice belongs to.
     * @return An inserted invoice, for linking statement entries.
     */
    public static Fatura__c createInvoice(Id customerId) {
        Fatura__c invoice = new Fatura__c(Name = 'INV TEST', Cliente__c = customerId, CurrencyIsoCode = 'EUR');
        insert invoice;
        return invoice;
    }
}