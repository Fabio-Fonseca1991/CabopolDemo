/**
 * Keeps each contract's lines in step with the orders placed against it: tons ordered, shipped and
 * delivered per material, how many orders are still open, and a warning on any order that goes over
 * the contract or includes a material not in it. Orders are in kg and contract lines in tons.
 * Uses system mode so the figures stay right for any user who changes an order.
 */
public with sharing class ContractDeliveryService {
    public static final String TRANSPORT_PRODUCT_CODE = 'DEMO-TRANSPORT';
    public static final String WEIGHT_UNIT = 'kg';
    public static final Decimal KG_PER_TON = 1000;
    public static final String DELIVERED = 'Delivered';
    private static final Set<String> SHIPPED_STATUSES = new Set<String>{ 'Shipped', 'in transportation', 'Delivered' };
    private static final Integer WARNING_MAX_LENGTH = 255;

    /**
     * Recalculates contracts and closes delivered deals after orders are created, changed or deleted.
     *
     * @param newOrders Orders after the change, or null on delete.
     * @param oldOrdersById Orders before the change, or null on insert.
     */
    public static void handleOrderChanges(List<Order> newOrders, Map<Id, Order> oldOrdersById) {
        Set<Id> contractIds = new Set<Id>();
        Set<Id> dealIds = new Set<Id>();
        List<Order> ordersToClear = new List<Order>();
        for (Order changed : newOrders ?? oldOrdersById.values()) {
            Order previous = newOrders == null ? null : oldOrdersById?.get(changed.Id);
            if (previous != null && !hasDeliveryChange(changed, previous)) {
                continue;
            }
            contractIds.add(changed.ContractId);
            contractIds.add(previous?.ContractId);
            dealIds.add(changed.OpportunityId);
            dealIds.add(previous?.OpportunityId);
            if (newOrders != null && changed.ContractId == null && String.isNotBlank(changed.Contract_Warning__c)) {
                ordersToClear.add(new Order(Id = changed.Id, Contract_Warning__c = null, Contract_Review_Done__c = false));
            }
        }
        contractIds.remove(null);
        dealIds.remove(null);
        recalculate(contractIds);
        if (!ordersToClear.isEmpty()) {
            Database.update(ordersToClear, AccessLevel.SYSTEM_MODE);
        }
        DealDeliveryService.closeDeliveredDeals(dealIds, contractIds);
    }

    /**
     * Recalculates contracts and closes delivered deals after order products are added, changed or removed.
     *
     * @param newItems Order products after the change, or null on delete.
     * @param oldItems Order products before the change, or null on insert.
     */
    public static void handleOrderItemChanges(List<OrderItem> newItems, List<OrderItem> oldItems) {
        Map<Id, OrderItem> oldItemsById = new Map<Id, OrderItem>(oldItems ?? new List<OrderItem>());
        Set<Id> orderIds = new Set<Id>();
        for (OrderItem item : newItems ?? oldItems) {
            OrderItem previous = newItems == null ? null : oldItemsById.get(item.Id);
            if (previous == null || previous.Quantity != item.Quantity || previous.Product2Id != item.Product2Id) {
                orderIds.add(item.OrderId);
            }
        }
        if (orderIds.isEmpty()) {
            return;
        }
        Set<Id> contractIds = new Set<Id>();
        Set<Id> dealIds = new Set<Id>();
        for (Order parent : [SELECT ContractId, OpportunityId FROM Order WHERE Id IN :orderIds WITH SYSTEM_MODE]) {
            contractIds.add(parent.ContractId);
            dealIds.add(parent.OpportunityId);
        }
        contractIds.remove(null);
        dealIds.remove(null);
        recalculate(contractIds);
        DealDeliveryService.closeDeliveredDeals(dealIds, contractIds);
    }

    /**
     * Refreshes the lines, open order count and order warnings of the given contracts.
     * A material ordered but not on the contract gets a line with 0 contracted tons, so it shows as over.
     *
     * @param contractIds Contracts to recalculate.
     * @example
     * ContractDeliveryService.recalculate(new Set<Id>{ contractId });
     */
    public static void recalculate(Set<Id> contractIds) {
        if (contractIds == null || contractIds.isEmpty()) {
            return;
        }
        Map<String, Totals> totalsByKey = getOrderTotals(contractIds);
        Map<String, Contract_Line__c> linesByKey = saveLines(contractIds, totalsByKey);
        saveOpenOrders(contractIds);
        saveOrderWarnings(contractIds, linesByKey);
    }

    /**
     * @param weightKg A weight in kg.
     * @return The same weight in tons, to 1 decimal.
     */
    public static Decimal toTons(Decimal weightKg) {
        return ((weightKg ?? 0) / KG_PER_TON).setScale(1, System.RoundingMode.HALF_UP);
    }

    private static Boolean hasDeliveryChange(Order changed, Order previous) {
        return changed.Status != previous.Status || changed.ContractId != previous.ContractId || changed.OpportunityId != previous.OpportunityId;
    }

    private static String keyOf(Id contractId, Id productId) {
        return String.valueOf(contractId) + String.valueOf(productId);
    }

    private static Map<String, Totals> getOrderTotals(Set<Id> contractIds) {
        Map<String, Totals> totalsByKey = new Map<String, Totals>();
        for (AggregateResult row : [
            SELECT Order.ContractId contractId, Product2Id productId, Order.Status status, SUM(Quantity) weightKg
            FROM OrderItem
            WHERE Order.ContractId IN :contractIds AND Product2.QuantityUnitOfMeasure = :WEIGHT_UNIT AND Product2.ProductCode != :TRANSPORT_PRODUCT_CODE
            WITH SYSTEM_MODE
            GROUP BY Order.ContractId, Product2Id, Order.Status
        ]) {
            String key = keyOf((Id) row.get('contractId'), (Id) row.get('productId'));
            Totals totals = totalsByKey.get(key) ?? new Totals((Id) row.get('contractId'), (Id) row.get('productId'));
            totals.add((String) row.get('status'), toTons((Decimal) row.get('weightKg')));
            totalsByKey.put(key, totals);
        }
        return totalsByKey;
    }

    private static Map<String, Contract_Line__c> saveLines(Set<Id> contractIds, Map<String, Totals> totalsByKey) {
        Map<String, Totals> unmatched = new Map<String, Totals>(totalsByKey);
        Map<String, Contract_Line__c> linesByKey = new Map<String, Contract_Line__c>();
        List<Contract_Line__c> linesToUpdate = new List<Contract_Line__c>();
        List<Contract_Line__c> linesToDelete = new List<Contract_Line__c>();
        for (Contract_Line__c line : [
            SELECT Id, Contract__c, Product__c, Contracted_Tons__c, Ordered_Tons__c, Shipped_Tons__c, Delivered_Tons__c
            FROM Contract_Line__c
            WHERE Contract__c IN :contractIds
            WITH SYSTEM_MODE
            ORDER BY CreatedDate
        ]) {
            String key = keyOf(line.Contract__c, line.Product__c);
            Totals totals = unmatched.remove(key) ?? new Totals(line.Contract__c, line.Product__c);
            if (line.Contracted_Tons__c == 0 && totals.orderedTons == 0) {
                linesToDelete.add(line);
                continue;
            }
            if (totals.differsFrom(line)) {
                totals.copyTo(line);
                linesToUpdate.add(line);
            }
            linesByKey.put(key, line);
        }
        List<Contract_Line__c> linesToInsert = new List<Contract_Line__c>();
        for (String key : unmatched.keySet()) {
            Contract_Line__c line = new Contract_Line__c(Contract__c = unmatched.get(key).contractId, Product__c = unmatched.get(key).productId, Contracted_Tons__c = 0);
            unmatched.get(key).copyTo(line);
            linesToInsert.add(line);
            linesByKey.put(key, line);
        }
        Database.delete(linesToDelete, AccessLevel.SYSTEM_MODE);
        Database.update(linesToUpdate, AccessLevel.SYSTEM_MODE);
        Database.insert(linesToInsert, AccessLevel.SYSTEM_MODE);
        return linesByKey;
    }

    private static void saveOpenOrders(Set<Id> contractIds) {
        Map<Id, Integer> openOrdersByContract = new Map<Id, Integer>();
        for (AggregateResult row : [SELECT ContractId contractId, COUNT(Id) openOrders FROM Order WHERE ContractId IN :contractIds AND Status != :DELIVERED WITH SYSTEM_MODE GROUP BY ContractId]) {
            openOrdersByContract.put((Id) row.get('contractId'), (Integer) row.get('openOrders'));
        }
        List<Contract> contractsToUpdate = new List<Contract>();
        for (Contract agreement : [SELECT Id, Open_Orders__c FROM Contract WHERE Id IN :contractIds WITH SYSTEM_MODE]) {
            Integer openOrders = openOrdersByContract.get(agreement.Id) ?? 0;
            if (agreement.Open_Orders__c != openOrders) {
                contractsToUpdate.add(new Contract(Id = agreement.Id, Open_Orders__c = openOrders));
            }
        }
        Database.update(contractsToUpdate, AccessLevel.SYSTEM_MODE);
    }

    /**
     * Orders are taken in date order, so a warning goes only to the order that takes a material past its
     * contracted tons, for the tons it adds beyond them, and not to the earlier orders that fit.
     */
    private static void saveOrderWarnings(Set<Id> contractIds, Map<String, Contract_Line__c> linesByKey) {
        List<Order> ordersToUpdate = new List<Order>();
        Map<String, Decimal> orderedSoFar = new Map<String, Decimal>();
        for (Order placed : [
            SELECT Id, ContractId, Contract_Warning__c, (SELECT Product2Id, Product2.Name, Quantity FROM OrderItems WHERE Product2.QuantityUnitOfMeasure = :WEIGHT_UNIT AND Product2.ProductCode != :TRANSPORT_PRODUCT_CODE ORDER BY Product2.Name)
            FROM Order
            WHERE ContractId IN :contractIds
            WITH SYSTEM_MODE
            ORDER BY EffectiveDate, OrderNumber
        ]) {
            String warning = describeDifference(placed, linesByKey, orderedSoFar);
            if (warning != placed.Contract_Warning__c) {
                Order changed = new Order(Id = placed.Id, Contract_Warning__c = warning);
                if (warning != null) {
                    changed.Contract_Review_Done__c = false;
                }
                ordersToUpdate.add(changed);
            }
        }
        Database.update(ordersToUpdate, AccessLevel.SYSTEM_MODE);
    }

    private static String describeDifference(Order placed, Map<String, Contract_Line__c> linesByKey, Map<String, Decimal> orderedSoFar) {
        Map<Id, Decimal> tonsByProduct = new Map<Id, Decimal>();
        Map<Id, String> namesByProduct = new Map<Id, String>();
        for (OrderItem item : placed.OrderItems) {
            tonsByProduct.put(item.Product2Id, (tonsByProduct.get(item.Product2Id) ?? 0) + toTons(item.Quantity));
            namesByProduct.put(item.Product2Id, item.Product2.Name);
        }
        List<String> overParts = new List<String>();
        List<String> missingNames = new List<String>();
        for (Id productId : tonsByProduct.keySet()) {
            String key = keyOf(placed.ContractId, productId);
            Contract_Line__c line = linesByKey.get(key);
            Decimal before = orderedSoFar.get(key) ?? 0;
            Decimal after = before + tonsByProduct.get(productId);
            orderedSoFar.put(key, after);
            if (line == null) {
                continue;
            }
            if (line.Contracted_Tons__c == 0) {
                missingNames.add(namesByProduct.get(productId));
            } else if (after > line.Contracted_Tons__c) {
                Decimal overBy = Math.min(tonsByProduct.get(productId), after - line.Contracted_Tons__c);
                overParts.add(namesByProduct.get(productId) + ' by ' + overBy.stripTrailingZeros().toPlainString() + ' t');
            }
        }
        String warning = (overParts.isEmpty() ? '' : 'Over the contract: ' + String.join(overParts, ', ') + '. ')
            + (missingNames.isEmpty() ? '' : 'Not in the contract: ' + String.join(missingNames, ', ') + '.');
        return String.isBlank(warning) ? null : warning.trim().abbreviate(WARNING_MAX_LENGTH);
    }

    private class Totals {
        final Id contractId;
        final Id productId;
        Decimal orderedTons = 0;
        Decimal shippedTons = 0;
        Decimal deliveredTons = 0;

        Totals(Id contractId, Id productId) {
            this.contractId = contractId;
            this.productId = productId;
        }

        void add(String status, Decimal tons) {
            orderedTons += tons;
            if (SHIPPED_STATUSES.contains(status)) {
                shippedTons += tons;
            }
            if (status == DELIVERED) {
                deliveredTons += tons;
            }
        }

        Boolean differsFrom(Contract_Line__c line) {
            return line.Ordered_Tons__c != orderedTons || line.Shipped_Tons__c != shippedTons || line.Delivered_Tons__c != deliveredTons;
        }

        void copyTo(Contract_Line__c line) {
            line.Ordered_Tons__c = orderedTons;
            line.Shipped_Tons__c = shippedTons;
            line.Delivered_Tons__c = deliveredTons;
        }
    }
}