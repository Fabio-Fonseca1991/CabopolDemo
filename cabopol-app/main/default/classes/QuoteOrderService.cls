/**
 * Turns an quoted Cabopol quote into what it sold. A one-off order quote becomes a Draft order with the
 * quote's products at their net prices, linked to the quote and, when there is one, to the contract. A supply
 * contract quote becomes a Draft contract through ContractSetupService, the same code as the Create Contract
 * button; its shipments are then created as call-offs with New Shipment. The deal moves to Awaiting Delivery.
 * Only the synced quote can be quoted (validation rule Accept_Only_Synced_Quote), and each quote converts once.
 * Orders are never Activated here: activation starts the org's RC_ asset and billing flows.
 */
public with sharing class QuoteOrderService {
    @TestVisible
    private static final String ACCEPTED = 'Accepted';
    @TestVisible
    private static final String SUPPLY_CONTRACT = 'Supply contract';
    @TestVisible
    private static final String SOURCE_QUOTE = 'Quote';
    private static final String DRAFT = 'Draft';
    private static final String AWAITING_DELIVERY = 'Awaiting Delivery';
    private static final Set<String> STAGES_NOT_TO_MOVE = new Set<String>{ 'Awaiting Delivery', 'Closed Won', 'Closed Lost' };
    private static final String CABOPOL_DEAL_TYPE = 'Negocio_Cabopol';

    /**
     * Raised when an quoted quote can't be converted, with a message for the person accepting it.
     */
    public class QuoteOrderException extends Exception {
    }

    /**
     * Ticks Converted on Cabopol quotes that are being quoted and haven't converted yet, so the after-update
     * step creates their order or contract. If that step fails, the save is rolled back, tick included.
     *
     * @param quotes Quotes after the change, before they are saved.
     * @param oldQuotesById Quotes before the change.
     */
    public static void markConverting(List<Quote> quotes, Map<Id, Quote> oldQuotesById) {
        List<Quote> beingAccepted = new List<Quote>();
        Set<Id> dealIds = new Set<Id>();
        for (Quote changed : quotes) {
            if (changed.Status == ACCEPTED && oldQuotesById.get(changed.Id).Status != ACCEPTED && changed.Converted__c != true && changed.OpportunityId != null) {
                beingAccepted.add(changed);
                dealIds.add(changed.OpportunityId);
            }
        }
        if (beingAccepted.isEmpty()) {
            return;
        }
        Set<Id> cabopolDealIds = new Map<Id, Opportunity>([SELECT Id FROM Opportunity WHERE Id IN :dealIds AND RecordType.DeveloperName = :CABOPOL_DEAL_TYPE WITH SYSTEM_MODE]).keySet();
        for (Quote changed : beingAccepted) {
            if (cabopolDealIds.contains(changed.OpportunityId)) {
                changed.Converted__c = true;
            }
        }
    }

    /**
     * Creates the order or contract for quotes that markConverting ticked in this save.
     * A problem is shown on the quote and stops the save.
     *
     * @param quotes Quotes after the change.
     * @param oldQuotesById Quotes before the change.
     */
    public static void convertAcceptedQuotes(List<Quote> quotes, Map<Id, Quote> oldQuotesById) {
        Map<Id, Quote> triggerQuotesById = new Map<Id, Quote>();
        for (Quote changed : quotes) {
            if (changed.Converted__c == true && oldQuotesById.get(changed.Id).Converted__c != true) {
                triggerQuotesById.put(changed.Id, changed);
            }
        }
        if (triggerQuotesById.isEmpty()) {
            return;
        }
        List<Quote> oneOffQuotes = new List<Quote>();
        Set<Id> dealIdsToMove = new Set<Id>();
        for (Quote quoted : getQuotes(triggerQuotesById.keySet())) {
            if (quoted.Order_Type__c == SUPPLY_CONTRACT) {
                convertToContract(quoted, triggerQuotesById.get(quoted.Id));
            } else {
                oneOffQuotes.add(quoted);
            }
            if (!STAGES_NOT_TO_MOVE.contains(quoted.Opportunity.StageName)) {
                dealIdsToMove.add(quoted.OpportunityId);
            }
        }
        convertToOrders(oneOffQuotes, triggerQuotesById);
        moveDeals(dealIdsToMove);
    }

    private static List<Quote> getQuotes(Set<Id> quoteIds) {
        return [
            SELECT Id, Name, OpportunityId, ContractId, Pricebook2Id, CurrencyIsoCode, Order_Type__c, Contract_Start_Date__c, Contract_Term_Months__c, Requested_Delivery_Date__c,
                BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry, ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry,
                Opportunity.AccountId, Opportunity.ContractId, Opportunity.StageName,
                (SELECT PricebookEntryId, Quantity, TotalPrice, Description FROM QuoteLineItems ORDER BY SortOrder)
            FROM Quote
            WHERE Id IN :quoteIds
            WITH SYSTEM_MODE
        ];
    }

    // A supply contract quote is usually quoted on its own, so the contract is created one quote at a time,
    // through the same service as the Create Contract button.
    private static void convertToContract(Quote quoted, Quote triggerQuote) {
        try {
            Id contractId = ContractSetupService.createFromDeal(quoted.OpportunityId, quoted.Contract_Start_Date__c, Integer.valueOf(quoted.Contract_Term_Months__c));
            Database.update(new Quote(Id = quoted.Id, ContractId = contractId), AccessLevel.SYSTEM_MODE);
        } catch (ContractSetupService.ContractSetupException problem) {
            triggerQuote.addError('The contract could not be created: ' + problem.getMessage());
        } catch (DmlException problem) {
            triggerQuote.addError('The contract could not be created: ' + problem.getDmlMessage(0));
        }
    }

    private static void convertToOrders(List<Quote> quotedList, Map<Id, Quote> triggerQuotesById) {
        if (quotedList.isEmpty()) {
            return;
        }
        Map<Id, Contract> contractsById = getContracts(quotedList);
        List<Order> orders = new List<Order>();
        List<Quote> orderedQuotes = new List<Quote>();
        for (Quote quoted : quotedList) {
            try {
                orders.add(buildOrder(quoted, contractsById.get(quoted.ContractId ?? quoted.Opportunity.ContractId)));
                orderedQuotes.add(quoted);
            } catch (QuoteOrderException problem) {
                triggerQuotesById.get(quoted.Id).addError(problem.getMessage());
            }
        }
        List<Database.SaveResult> orderResults = Database.insert(orders, false, AccessLevel.SYSTEM_MODE);
        List<OrderItem> items = new List<OrderItem>();
        Map<Integer, Id> quoteIdByItem = new Map<Integer, Id>();
        for (Integer i = 0; i < orders.size(); i++) {
            Quote quoted = orderedQuotes[i];
            if (!orderResults[i].isSuccess()) {
                triggerQuotesById.get(quoted.Id).addError('The order could not be created: ' + orderResults[i].getErrors()[0].getMessage());
                continue;
            }
            for (QuoteLineItem line : quoted.QuoteLineItems) {
                quoteIdByItem.put(items.size(), quoted.Id);
                items.add(buildItem(orders[i].Id, line));
            }
        }
        List<Database.SaveResult> itemResults = Database.insert(items, false, AccessLevel.SYSTEM_MODE);
        for (Integer i = 0; i < items.size(); i++) {
            if (!itemResults[i].isSuccess()) {
                triggerQuotesById.get(quoteIdByItem.get(i)).addError('The order products could not be created: ' + itemResults[i].getErrors()[0].getMessage());
            }
        }
    }

    private static Map<Id, Contract> getContracts(List<Quote> quotedList) {
        Set<Id> contractIds = new Set<Id>();
        for (Quote quoted : quotedList) {
            contractIds.add(quoted.ContractId ?? quoted.Opportunity.ContractId);
        }
        contractIds.remove(null);
        return new Map<Id, Contract>([SELECT Id, ContractNumber, StartDate, EndDate FROM Contract WHERE Id IN :contractIds WITH SYSTEM_MODE]);
    }

    // The platform also refuses an order outside its contract's dates; checking first gives a message that says what to change.
    private static Order buildOrder(Quote quoted, Contract agreement) {
        if (quoted.QuoteLineItems.isEmpty()) {
            throw new QuoteOrderException('This quote has no products, so there is nothing to order.');
        }
        Date startDate = quoted.Requested_Delivery_Date__c ?? Date.today();
        if (agreement != null && (startDate < agreement.StartDate || (agreement.EndDate != null && startDate > agreement.EndDate))) {
            throw new QuoteOrderException('The Requested Delivery Date must fall within contract ' + agreement.ContractNumber + ', from ' + agreement.StartDate.format() + ' to ' + agreement.EndDate?.format() + '.');
        }
        return new Order(
            AccountId = quoted.Opportunity.AccountId,
            OpportunityId = quoted.OpportunityId,
            Quote__c = quoted.Id,
            ContractId = agreement?.Id,
            Pricebook2Id = quoted.Pricebook2Id,
            CurrencyIsoCode = quoted.CurrencyIsoCode,
            EffectiveDate = startDate,
            Status = DRAFT,
            Order_Source__c = SOURCE_QUOTE,
            Description = ('Created from quoted quote ' + quoted.Name + '.').abbreviate(255),
            BillingStreet = quoted.BillingStreet,
            BillingCity = quoted.BillingCity,
            BillingState = quoted.BillingState,
            BillingPostalCode = quoted.BillingPostalCode,
            BillingCountry = quoted.BillingCountry,
            ShippingStreet = quoted.ShippingStreet,
            ShippingCity = quoted.ShippingCity,
            ShippingState = quoted.ShippingState,
            ShippingPostalCode = quoted.ShippingPostalCode,
            ShippingCountry = quoted.ShippingCountry
        );
    }

    // Order products have no discount field, so each takes the quote line's net unit price.
    private static OrderItem buildItem(Id orderId, QuoteLineItem line) {
        Decimal netUnitPrice = line.Quantity == null || line.Quantity == 0 ? 0 : (line.TotalPrice / line.Quantity).setScale(2, System.RoundingMode.HALF_UP);
        return new OrderItem(OrderId = orderId, PricebookEntryId = line.PricebookEntryId, Quantity = line.Quantity, UnitPrice = netUnitPrice, Description = line.Description);
    }

    private static void moveDeals(Set<Id> dealIds) {
        if (dealIds.isEmpty()) {
            return;
        }
        List<Opportunity> deals = new List<Opportunity>();
        for (Id dealId : dealIds) {
            deals.add(new Opportunity(Id = dealId, StageName = AWAITING_DELIVERY));
        }
        Database.update(deals, AccessLevel.SYSTEM_MODE);
    }
}