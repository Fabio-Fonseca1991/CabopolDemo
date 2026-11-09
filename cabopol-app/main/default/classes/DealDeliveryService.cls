/**
 * Applies the rule that a Cabopol deal closes as Won only once what it sold has been delivered.
 * A deal with a contract is delivered when its contract's Delivery Complete is ticked. A deal without
 * a contract is delivered when its orders have delivered at least the kg on the deal and none is open.
 * Also fills new orders from their deal, so orders created from a contract or a deal are ready to use, and
 * counts each deal's open orders for the validation rule that stops a deal closing while any is open.
 * Uses system mode so the rule gives the same answer for every user.
 */
public with sharing class DealDeliveryService {
    @TestVisible
    private static final String CABOPOL_DEAL_TYPE = 'Negocio_Cabopol';
    @TestVisible
    private static final String WON = 'Closed Won';
    @TestVisible
    private static final String CONTRACT_DEAL_MESSAGE = 'This deal closes as Won by itself once every ton on its contract is delivered. To close it earlier, set the contract to Contract Expired, Contract Terminated or Canceled.';
    @TestVisible
    private static final String PLAIN_DEAL_MESSAGE = 'This deal closes as Won by itself once its orders have delivered everything on the deal.';
    private static final String SOURCE_SHIPMENT = 'Shipment';
    private static final Set<String> ENDED_CONTRACT_STATUSES = new Set<String>{ 'Contract Expired', 'Contract Terminated', 'Canceled' };

    /**
     * Fills a new order's deal, contract, price book and currency from the deal it belongs to,
     * when it was created from a contract or from a deal. Values already set are kept,
     * except the currency, which follows the price book it is given. An order placed against a contract
     * with no quote and no source is a call-off: it takes the deal's synced quote and the source Shipment,
     * as New Shipment does, so the validation rule Order_From_Quote lets it through.
     *
     * @param orders New orders, before they are saved.
     */
    public static void fillOrdersFromDeals(List<Order> orders) {
        Set<Id> dealIds = new Set<Id>();
        Set<Id> contractIds = new Set<Id>();
        for (Order placed : orders) {
            dealIds.add(placed.OpportunityId);
            contractIds.add(placed.ContractId);
        }
        dealIds.remove(null);
        contractIds.remove(null);
        if (dealIds.isEmpty() && contractIds.isEmpty()) {
            return;
        }
        Map<Id, Opportunity> dealsById = new Map<Id, Opportunity>();
        Map<Id, Opportunity> dealsByContract = new Map<Id, Opportunity>();
        for (Opportunity deal : [SELECT Id, ContractId, Pricebook2Id, CurrencyIsoCode, SyncedQuoteId FROM Opportunity WHERE Id IN :dealIds OR ContractId IN :contractIds WITH SYSTEM_MODE ORDER BY CreatedDate]) {
            dealsById.put(deal.Id, deal);
            if (deal.ContractId != null && !dealsByContract.containsKey(deal.ContractId)) {
                dealsByContract.put(deal.ContractId, deal);
            }
        }
        for (Order placed : orders) {
            Opportunity deal = placed.OpportunityId != null ? dealsById.get(placed.OpportunityId) : dealsByContract.get(placed.ContractId);
            if (deal == null) {
                continue;
            }
            placed.OpportunityId = placed.OpportunityId ?? deal.Id;
            placed.ContractId = placed.ContractId ?? deal.ContractId;
            if (placed.Pricebook2Id == null && deal.Pricebook2Id != null) {
                placed.Pricebook2Id = deal.Pricebook2Id;
                placed.CurrencyIsoCode = deal.CurrencyIsoCode;
            }
            if (placed.ContractId != null && placed.Quote__c == null && placed.Order_Source__c == null && deal.SyncedQuoteId != null) {
                placed.Quote__c = deal.SyncedQuoteId;
                placed.Order_Source__c = SOURCE_SHIPMENT;
            }
        }
    }

    /**
     * Stops a Cabopol deal from being closed as Won by hand before its delivery is complete.
     * A deal whose contract has ended (expired, terminated or canceled) can be closed.
     *
     * @param deals Deals after the change.
     * @param oldDealsById Deals before the change.
     */
    public static void checkDealsCanClose(List<Opportunity> deals, Map<Id, Opportunity> oldDealsById) {
        Id cabopolType = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName().get(CABOPOL_DEAL_TYPE)?.getRecordTypeId();
        Map<Id, Id> contractIdByDealId = new Map<Id, Id>();
        for (Opportunity deal : deals) {
            // A deal with open orders is stopped by the validation rule Close_Only_Without_Open_Orders, with its own message.
            if (deal.RecordTypeId == cabopolType && deal.StageName == WON && oldDealsById.get(deal.Id).StageName != WON && (deal.Open_Orders__c ?? 0) == 0) {
                contractIdByDealId.put(deal.Id, deal.ContractId);
            }
        }
        if (contractIdByDealId.isEmpty()) {
            return;
        }
        Set<Id> deliveredDealIds = getDeliveredDealIds(contractIdByDealId);
        Set<Id> endedContractIds = new Map<Id, Contract>([SELECT Id FROM Contract WHERE Id IN :contractIdByDealId.values() AND Status IN :ENDED_CONTRACT_STATUSES WITH SYSTEM_MODE]).keySet();
        for (Opportunity deal : deals) {
            if (!contractIdByDealId.containsKey(deal.Id) || deliveredDealIds.contains(deal.Id) || endedContractIds.contains(deal.ContractId)) {
                continue;
            }
            deal.addError(deal.ContractId == null ? PLAIN_DEAL_MESSAGE : CONTRACT_DEAL_MESSAGE);
        }
    }

    /**
     * Closes as Won, dated today, every open Cabopol deal among the given ones whose delivery is complete.
     * A deal that can't be saved stays open, so a problem on the deal never blocks the order that triggered this.
     *
     * @param dealIds Deals whose orders changed.
     * @param contractIds Contracts whose orders changed; their deals are checked too.
     */
    public static void closeDeliveredDeals(Set<Id> dealIds, Set<Id> contractIds) {
        if (dealIds.isEmpty() && contractIds.isEmpty()) {
            return;
        }
        Map<Id, Id> contractIdByDealId = new Map<Id, Id>();
        // A deal with any open order, even one outside its contract, waits until that order is delivered.
        for (Opportunity deal : [
            SELECT Id, ContractId
            FROM Opportunity
            WHERE (Id IN :dealIds OR ContractId IN :contractIds) AND IsClosed = false AND RecordType.DeveloperName = :CABOPOL_DEAL_TYPE AND Open_Orders__c = 0
            WITH SYSTEM_MODE
        ]) {
            contractIdByDealId.put(deal.Id, deal.ContractId);
        }
        List<Opportunity> dealsToClose = new List<Opportunity>();
        for (Id dealId : getDeliveredDealIds(contractIdByDealId)) {
            dealsToClose.add(new Opportunity(Id = dealId, StageName = WON, CloseDate = Date.today()));
        }
        Database.update(dealsToClose, false, AccessLevel.SYSTEM_MODE);
    }

    /**
     * Stores on each Cabopol deal how many of its orders are not Delivered yet, for the validation rule
     * Close_Only_Without_Open_Orders. Only deals whose count changed are saved.
     *
     * @param dealIds Deals whose orders changed.
     * @example
     * DealDeliveryService.saveOpenOrders(new Set<Id>{ dealId });
     */
    public static void saveOpenOrders(Set<Id> dealIds) {
        if (dealIds == null || dealIds.isEmpty()) {
            return;
        }
        Map<Id, Integer> openOrdersByDeal = new Map<Id, Integer>();
        for (AggregateResult row : [
            SELECT OpportunityId dealId, COUNT(Id) openOrders
            FROM Order
            WHERE OpportunityId IN :dealIds AND Status != :ContractDeliveryService.DELIVERED
            WITH SYSTEM_MODE
            GROUP BY OpportunityId
        ]) {
            openOrdersByDeal.put((Id) row.get('dealId'), (Integer) row.get('openOrders'));
        }
        List<Opportunity> dealsToUpdate = new List<Opportunity>();
        for (Opportunity deal : [SELECT Id, Open_Orders__c FROM Opportunity WHERE Id IN :dealIds AND RecordType.DeveloperName = :CABOPOL_DEAL_TYPE WITH SYSTEM_MODE]) {
            Integer openOrders = openOrdersByDeal.get(deal.Id) ?? 0;
            if (deal.Open_Orders__c != openOrders) {
                dealsToUpdate.add(new Opportunity(Id = deal.Id, Open_Orders__c = openOrders));
            }
        }
        Database.update(dealsToUpdate, AccessLevel.SYSTEM_MODE);
    }

    /**
     * @param contractIdByDealId Deals to check, each with its contract or null.
     * @return The deals whose delivery is complete. Never null.
     */
    public static Set<Id> getDeliveredDealIds(Map<Id, Id> contractIdByDealId) {
        Set<Id> deliveredDealIds = new Set<Id>();
        Set<Id> plainDealIds = new Set<Id>();
        Set<Id> contractIds = new Set<Id>(contractIdByDealId.values());
        contractIds.remove(null);
        Map<Id, Contract> contractsById = new Map<Id, Contract>([SELECT Id, Delivery_Complete__c FROM Contract WHERE Id IN :contractIds WITH SYSTEM_MODE]);
        for (Id dealId : contractIdByDealId.keySet()) {
            Contract agreement = contractsById.get(contractIdByDealId.get(dealId));
            if (agreement == null) {
                plainDealIds.add(dealId);
            } else if (agreement.Delivery_Complete__c) {
                deliveredDealIds.add(dealId);
            }
        }
        deliveredDealIds.addAll(getDeliveredPlainDealIds(plainDealIds));
        return deliveredDealIds;
    }

    private static Set<Id> getDeliveredPlainDealIds(Set<Id> dealIds) {
        Set<Id> deliveredDealIds = new Set<Id>();
        if (dealIds.isEmpty()) {
            return deliveredDealIds;
        }
        Map<Id, Decimal> soldKgByDeal = new Map<Id, Decimal>();
        for (AggregateResult row : [
            SELECT OpportunityId dealId, SUM(Quantity) weightKg
            FROM OpportunityLineItem
            WHERE OpportunityId IN :dealIds AND Product2.QuantityUnitOfMeasure = :ContractDeliveryService.WEIGHT_UNIT AND Product2.ProductCode != :ContractDeliveryService.TRANSPORT_PRODUCT_CODE
            WITH SYSTEM_MODE
            GROUP BY OpportunityId
        ]) {
            soldKgByDeal.put((Id) row.get('dealId'), (Decimal) row.get('weightKg'));
        }
        Map<Id, Decimal> deliveredKgByDeal = new Map<Id, Decimal>();
        for (AggregateResult row : [
            SELECT Order.OpportunityId dealId, SUM(Quantity) weightKg
            FROM OrderItem
            WHERE Order.OpportunityId IN :dealIds AND Order.ContractId = null AND Order.Status = :ContractDeliveryService.DELIVERED
                AND Product2.QuantityUnitOfMeasure = :ContractDeliveryService.WEIGHT_UNIT AND Product2.ProductCode != :ContractDeliveryService.TRANSPORT_PRODUCT_CODE
            WITH SYSTEM_MODE
            GROUP BY Order.OpportunityId
        ]) {
            deliveredKgByDeal.put((Id) row.get('dealId'), (Decimal) row.get('weightKg'));
        }
        Set<Id> dealsWithOpenOrders = new Set<Id>();
        for (Order placed : [SELECT OpportunityId FROM Order WHERE OpportunityId IN :dealIds AND ContractId = null AND Status != :ContractDeliveryService.DELIVERED WITH SYSTEM_MODE]) {
            dealsWithOpenOrders.add(placed.OpportunityId);
        }
        for (Id dealId : dealIds) {
            Decimal soldKg = soldKgByDeal.get(dealId) ?? 0;
            Decimal deliveredKg = deliveredKgByDeal.get(dealId) ?? 0;
            if (soldKg > 0 && deliveredKg >= soldKg && !dealsWithOpenOrders.contains(dealId)) {
                deliveredDealIds.add(dealId);
            }
        }
        return deliveredDealIds;
    }
}