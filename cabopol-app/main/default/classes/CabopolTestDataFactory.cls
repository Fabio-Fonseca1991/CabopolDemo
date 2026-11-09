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
     * @param customerId Customer the deal belongs to.
     * @param currencyCode Deal currency.
     * @param kgByEntryId Products to sell, as standard price book entry and kg.
     * @return An inserted Cabopol deal at Proposal/Quote, on the standard price book, with those products.
     */
    public static Opportunity createCabopolDeal(Id customerId, String currencyCode, Map<Id, Decimal> kgByEntryId) {
        Id cabopolType = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName().get('Negocio_Cabopol').getRecordTypeId();
        Opportunity deal = new Opportunity(Name = 'Contract Test Deal', AccountId = customerId, CurrencyIsoCode = currencyCode, StageName = 'Proposal/Quote', CloseDate = Date.today().addDays(90), Pricebook2Id = Test.getStandardPricebookId(), RecordTypeId = cabopolType);
        insert deal;
        List<OpportunityLineItem> lines = new List<OpportunityLineItem>();
        for (Id entryId : kgByEntryId.keySet()) {
            lines.add(new OpportunityLineItem(OpportunityId = deal.Id, PricebookEntryId = entryId, Quantity = kgByEntryId.get(entryId), UnitPrice = 2));
        }
        insert lines;
        return deal;
    }

    /**
     * @param customerId Customer the order is for.
     * @param contractId Contract the order is placed against, or null.
     * @param dealId Deal the order belongs to, or null.
     * @param startDate Order start date.
     * @return An unsaved Draft order with no price book, so it is filled from its deal on insert. Marked as sent
     * by the order system, so it needs no quote (validation rule Order_From_Quote).
     */
    public static Order buildOrder(Id customerId, Id contractId, Id dealId, Date startDate) {
        return new Order(AccountId = customerId, ContractId = contractId, OpportunityId = dealId, EffectiveDate = startDate, Status = 'Draft', Order_Source__c = 'Integration');
    }

    /**
     * @param deal A deal with products, on the standard price book.
     * @return An inserted quote with the same lines, synced to the deal, so the deal follows it as in the demo.
     */
    public static Quote createSyncedQuote(Opportunity deal) {
        Quote quoted = new Quote(Name = 'Synced Test Quote', OpportunityId = deal.Id, Pricebook2Id = Test.getStandardPricebookId(), Transportation_Needed__c = 'No');
        insert quoted;
        List<QuoteLineItem> lines = new List<QuoteLineItem>();
        for (OpportunityLineItem dealLine : [SELECT PricebookEntryId, Quantity, UnitPrice FROM OpportunityLineItem WHERE OpportunityId = :deal.Id]) {
            lines.add(new QuoteLineItem(QuoteId = quoted.Id, PricebookEntryId = dealLine.PricebookEntryId, Quantity = dealLine.Quantity, UnitPrice = dealLine.UnitPrice));
        }
        insert lines;
        update new Opportunity(Id = deal.Id, SyncedQuoteId = quoted.Id);
        return quoted;
    }

    /**
     * @param orderId Order to add to.
     * @param entryId Standard price book entry.
     * @param weightKg Quantity in kg.
     * @return An unsaved order product.
     */
    public static OrderItem buildOrderItem(Id orderId, Id entryId, Decimal weightKg) {
        return new OrderItem(OrderId = orderId, PricebookEntryId = entryId, Quantity = weightKg, UnitPrice = 2);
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