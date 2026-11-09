/**
 * The two contract actions people start by hand: creating a contract from a deal, and bringing the
 * deal and contract up to an order that went over the contract. Both run in user mode, because they
 * are a user's choice and should respect what that user may change.
 */
public with sharing class ContractSetupService {
    private static final String DRAFT = 'Draft';
    private static final Integer MAX_TERM_MONTHS = 120;

    /**
     * Raised when an action can't be done, with a message meant for the person who asked.
     */
    public class ContractSetupException extends Exception {
    }

    /**
     * Creates a Draft contract for a deal, with one line per material sold in kg, links it to the deal,
     * and moves the deal's orders that have no contract and start on or after the contract onto it.
     *
     * @param dealId The deal.
     * @param startDate The contract start date.
     * @param termMonths The contract term in months, 1 to 120.
     * @return The new contract's id.
     * @throws ContractSetupException When the deal already has a contract, has no materials in kg, or the term is invalid.
     * @example
     * Id contractId = ContractSetupService.createFromDeal(dealId, Date.today(), 12);
     */
    public static Id createFromDeal(Id dealId, Date startDate, Integer termMonths) {
        if (dealId == null || startDate == null || termMonths == null || termMonths < 1 || termMonths > MAX_TERM_MONTHS) {
            throw new ContractSetupException('Give a start date and a term between 1 and ' + MAX_TERM_MONTHS + ' months.');
        }
        Opportunity deal = [
            SELECT Id, Name, AccountId, CurrencyIsoCode, ContractId,
                (SELECT Product2Id, Quantity FROM OpportunityLineItems WHERE Product2.QuantityUnitOfMeasure = :ContractDeliveryService.WEIGHT_UNIT AND Product2.ProductCode != :ContractDeliveryService.TRANSPORT_PRODUCT_CODE)
            FROM Opportunity
            WHERE Id = :dealId
            WITH USER_MODE
        ];
        if (deal.ContractId != null) {
            throw new ContractSetupException('This deal already has a contract.');
        }
        Map<Id, Decimal> weightKgByProduct = new Map<Id, Decimal>();
        for (OpportunityLineItem line : deal.OpportunityLineItems) {
            weightKgByProduct.put(line.Product2Id, (weightKgByProduct.get(line.Product2Id) ?? 0) + line.Quantity);
        }
        if (weightKgByProduct.isEmpty()) {
            throw new ContractSetupException('Add the materials to the deal first. Only products sold in kg go on a contract.');
        }
        Contract agreement = new Contract(AccountId = deal.AccountId, StartDate = startDate, ContractTerm = termMonths, Status = DRAFT, CurrencyIsoCode = deal.CurrencyIsoCode, Description = ('Supply contract for ' + deal.Name).abbreviate(255));
        Database.insert(agreement, AccessLevel.USER_MODE);
        List<Contract_Line__c> lines = new List<Contract_Line__c>();
        for (Id productId : weightKgByProduct.keySet()) {
            lines.add(new Contract_Line__c(Contract__c = agreement.Id, Product__c = productId, Contracted_Tons__c = ContractDeliveryService.toTons(weightKgByProduct.get(productId))));
        }
        Database.insert(lines, AccessLevel.USER_MODE);
        Database.update(new Opportunity(Id = deal.Id, ContractId = agreement.Id), AccessLevel.USER_MODE);
        List<Order> ordersToMove = new List<Order>();
        for (Order placed : [SELECT Id FROM Order WHERE OpportunityId = :deal.Id AND ContractId = null AND EffectiveDate >= :startDate WITH USER_MODE]) {
            ordersToMove.add(new Order(Id = placed.Id, ContractId = agreement.Id));
        }
        Database.update(ordersToMove, AccessLevel.USER_MODE);
        ContractDeliveryService.recalculate(new Set<Id>{ agreement.Id });
        return agreement.Id;
    }

    /**
     * For each material on the order that goes over its contract, or is not in it, raises the contract
     * line to the ordered tons and the deal's product by the same amount. The deal's synced quote follows.
     *
     * @param orderId The order.
     * @return What was changed, for the person who asked.
     * @throws ContractSetupException When the order has no contract or deal, or a material isn't in the deal's price book.
     */
    public static String applyOrderDifference(Id orderId) {
        Order placed = [
            SELECT Id, ContractId, OpportunityId,
                (SELECT Product2Id, Product2.Name, UnitPrice FROM OrderItems WHERE Product2.QuantityUnitOfMeasure = :ContractDeliveryService.WEIGHT_UNIT AND Product2.ProductCode != :ContractDeliveryService.TRANSPORT_PRODUCT_CODE)
            FROM Order
            WHERE Id = :orderId
            WITH USER_MODE
        ];
        if (placed.ContractId == null) {
            throw new ContractSetupException('This order has no contract.');
        }
        Map<Id, OrderItem> orderItemsByProduct = new Map<Id, OrderItem>();
        for (OrderItem item : placed.OrderItems) {
            orderItemsByProduct.put(item.Product2Id, item);
        }
        Set<Id> missingProductIds = new Set<Id>(orderItemsByProduct.keySet());
        List<Contract_Line__c> overLines = new List<Contract_Line__c>();
        for (Contract_Line__c line : [SELECT Id, Product__c, Contracted_Tons__c, Ordered_Tons__c FROM Contract_Line__c WHERE Contract__c = :placed.ContractId AND Product__c IN :orderItemsByProduct.keySet() AND Contracted_Tons__c > 0 WITH USER_MODE]) {
            missingProductIds.remove(line.Product__c);
            if (line.Ordered_Tons__c > line.Contracted_Tons__c) {
                overLines.add(line);
            }
        }
        List<Contract_Line__c> newLines = getNewLines(placed.ContractId, missingProductIds);
        if (overLines.isEmpty() && newLines.isEmpty()) {
            return 'Nothing to update: the contract already covers this order.';
        }
        List<Contract_Line__c> changedLines = new List<Contract_Line__c>(overLines);
        changedLines.addAll(newLines);
        Opportunity deal = findDeal(placed);
        List<String> changes = new DealUpdate(deal, orderItemsByProduct).apply(changedLines);
        Database.update(overLines, AccessLevel.USER_MODE);
        // Inserted with only the contracted tons; the ordered, shipped and delivered figures come from the recalculation.
        List<Contract_Line__c> linesToInsert = new List<Contract_Line__c>();
        for (Contract_Line__c line : newLines) {
            linesToInsert.add(new Contract_Line__c(Contract__c = line.Contract__c, Product__c = line.Product__c, Contracted_Tons__c = line.Contracted_Tons__c));
        }
        Database.insert(linesToInsert, AccessLevel.USER_MODE);
        ContractDeliveryService.recalculate(new Set<Id>{ placed.ContractId });
        return 'Updated the opportunity and the contract: ' + String.join(changes, ', ') + '.';
    }

    // Materials on the order that are not in the contract: one unsaved line each, with nothing contracted yet and the
    // tons ordered against the contract so far, so the answer can add them.
    private static List<Contract_Line__c> getNewLines(Id contractId, Set<Id> productIds) {
        List<Contract_Line__c> lines = new List<Contract_Line__c>();
        if (productIds.isEmpty()) {
            return lines;
        }
        for (AggregateResult row : [
            SELECT Product2Id productId, SUM(Quantity) weightKg
            FROM OrderItem
            WHERE Order.ContractId = :contractId AND Product2Id IN :productIds
            WITH USER_MODE
            GROUP BY Product2Id
        ]) {
            lines.add(new Contract_Line__c(Contract__c = contractId, Product__c = (Id) row.get('productId'), Contracted_Tons__c = 0,
                Ordered_Tons__c = ContractDeliveryService.toTons((Decimal) row.get('weightKg'))));
        }
        return lines;
    }

    /**
     * Marks the order's contract difference as answered, so the question stops showing.
     *
     * @param orderId The order.
     */
    public static void markReviewed(Id orderId) {
        Database.update(new Order(Id = orderId, Contract_Review_Done__c = true), AccessLevel.USER_MODE);
    }

    private static Opportunity findDeal(Order placed) {
        List<Opportunity> deals = [
            SELECT Id, Pricebook2Id, CurrencyIsoCode, (SELECT Id, Product2Id, Quantity, UnitPrice FROM OpportunityLineItems)
            FROM Opportunity
            WHERE Id = :placed.OpportunityId OR ContractId = :placed.ContractId
            WITH USER_MODE
            ORDER BY CreatedDate
            LIMIT 1
        ];
        if (deals.isEmpty()) {
            throw new ContractSetupException('No opportunity is linked to this order or its contract.');
        }
        return deals[0];
    }

    private with sharing class DealUpdate {
        private final Opportunity deal;
        private final Map<Id, OrderItem> orderItemsByProduct;

        DealUpdate(Opportunity deal, Map<Id, OrderItem> orderItemsByProduct) {
            this.deal = deal;
            this.orderItemsByProduct = orderItemsByProduct;
        }

        List<String> apply(List<Contract_Line__c> overLines) {
            Map<Id, OpportunityLineItem> dealLinesByProduct = new Map<Id, OpportunityLineItem>();
            for (OpportunityLineItem line : deal.OpportunityLineItems) {
                dealLinesByProduct.put(line.Product2Id, line);
            }
            Map<Id, Id> entryIdByProduct = getPriceBookEntries();
            List<OpportunityLineItem> dealLinesToUpdate = new List<OpportunityLineItem>();
            List<OpportunityLineItem> dealLinesToInsert = new List<OpportunityLineItem>();
            List<String> changes = new List<String>();
            for (Contract_Line__c line : overLines) {
                Decimal extraTons = line.Ordered_Tons__c - line.Contracted_Tons__c;
                Decimal extraKg = extraTons * ContractDeliveryService.KG_PER_TON;
                OpportunityLineItem dealLine = dealLinesByProduct.get(line.Product__c);
                if (dealLine != null) {
                    // Unit price is sent with the quantity, or Salesforce keeps the line total and changes the price.
                    dealLinesToUpdate.add(new OpportunityLineItem(Id = dealLine.Id, Quantity = dealLine.Quantity + extraKg, UnitPrice = dealLine.UnitPrice));
                } else if (entryIdByProduct.containsKey(line.Product__c)) {
                    dealLinesToInsert.add(new OpportunityLineItem(OpportunityId = deal.Id, PricebookEntryId = entryIdByProduct.get(line.Product__c), Quantity = extraKg, UnitPrice = orderItemsByProduct.get(line.Product__c).UnitPrice));
                } else {
                    throw new ContractSetupException(orderItemsByProduct.get(line.Product__c).Product2.Name + ' is not in the opportunity\'s price book for ' + deal.CurrencyIsoCode + '.');
                }
                line.Contracted_Tons__c = line.Ordered_Tons__c;
                changes.add(orderItemsByProduct.get(line.Product__c).Product2.Name + ' +' + extraTons.stripTrailingZeros().toPlainString() + ' t');
            }
            Database.update(dealLinesToUpdate, AccessLevel.USER_MODE);
            Database.insert(dealLinesToInsert, AccessLevel.USER_MODE);
            return changes;
        }

        private Map<Id, Id> getPriceBookEntries() {
            Map<Id, Id> entryIdByProduct = new Map<Id, Id>();
            for (PricebookEntry entry : [
                SELECT Id, Product2Id
                FROM PricebookEntry
                WHERE Pricebook2Id = :deal.Pricebook2Id AND CurrencyIsoCode = :deal.CurrencyIsoCode AND Product2Id IN :orderItemsByProduct.keySet() AND IsActive = true
                WITH USER_MODE
            ]) {
                entryIdByProduct.put(entry.Product2Id, entry.Id);
            }
            return entryIdByProduct;
        }
    }
}