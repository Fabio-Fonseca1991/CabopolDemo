/**
 * Serves the Contract and Orders panel on the deal page: the deal's contract and delivery progress,
 * its orders with their dates, and the two actions the panel offers, Mark as Delivered and New Shipment.
 * Reads and writes in user mode, so the panel shows and changes only what the user may.
 */
public with sharing class DealDeliveryPanelController {
    private static final String AWAITING_DELIVERY = 'Awaiting Delivery';
    private static final String DRAFT = 'Draft';
    private static final String SOURCE_SHIPMENT = 'Shipment';
    private static final Integer MAX_ORDERS = 50;

    /**
     * @param dealId The deal shown on the page.
     * @return Everything the panel shows. Never null.
     */
    @AuraEnabled(cacheable=true)
    public static Panel getPanel(Id dealId) {
        Opportunity deal = getDeal(dealId);
        Panel panel = new Panel();
        panel.currencyCode = deal.CurrencyIsoCode;
        panel.dealClosed = deal.IsClosed;
        panel.canAddShipment = !deal.IsClosed && deal.StageName == AWAITING_DELIVERY;
        panel.materials = getMaterials(deal);
        Set<Id> contractProductIds = new Set<Id>();
        if (deal.ContractId != null) {
            contractProductIds = addContract(panel, deal.ContractId);
        } else {
            addDealProgress(panel, deal);
        }
        panel.orders = getOrders(deal, contractProductIds);
        panel.percentShipped = percentOf(panel.shippedTons, panel.totalTons);
        panel.percentDelivered = percentOf(panel.deliveredTons, panel.totalTons);
        // Pending tons show after the shipped ones, so they only fill what is left of the bar.
        panel.percentPending = Math.min(percentOf(panel.pendingTons, panel.totalTons), 100 - panel.percentShipped);
        return panel;
    }

    /**
     * Sets an order to Delivered, as the order system would. The contract and deal update through their triggers.
     *
     * @param orderId The order.
     * @param dealId The deal shown on the page, to tell whether it closed.
     * @return What happened, for a toast.
     */
    @AuraEnabled
    public static ActionResult markDelivered(Id orderId, Id dealId) {
        try {
            Order placed = [SELECT Id, OrderNumber, Status FROM Order WHERE Id = :orderId WITH USER_MODE];
            if (placed.Status == ContractDeliveryService.DELIVERED) {
                throw userError('Order ' + placed.OrderNumber + ' is already Delivered.');
            }
            Database.update(new Order(Id = orderId, Status = ContractDeliveryService.DELIVERED), AccessLevel.USER_MODE);
            ActionResult result = new ActionResult();
            result.dealClosed = [SELECT IsClosed FROM Opportunity WHERE Id = :dealId WITH USER_MODE].IsClosed;
            result.message = 'Order ' + placed.OrderNumber + ' is Delivered.' + (result.dealClosed ? ' Everything is delivered, so the opportunity closed as Won.' : '');
            return result;
        } catch (AuraHandledException problem) {
            throw problem;
        } catch (Exception problem) {
            throw handled('The order could not be marked as Delivered: ', problem);
        }
    }

    /**
     * Creates a Draft order for one material of the deal, at the deal's price, against its contract if it has one.
     *
     * @param dealId The deal.
     * @param productId The material.
     * @param tons How much, in tons.
     * @param shipDate The planned shipping date, used as the order start date.
     * @return What happened, for a toast.
     */
    @AuraEnabled
    public static ActionResult createShipment(Id dealId, Id productId, Decimal tons, Date shipDate) {
        if (tons == null || tons <= 0 || shipDate == null || productId == null) {
            throw userError('Choose a material, the tons and a shipping date.');
        }
        try {
            Opportunity deal = getDeal(dealId);
            if (!getMaterialIds(deal).contains(productId)) {
                throw userError('That material is not on this opportunity or its contract.');
            }
            Date contractStart = deal.ContractId == null ? null : [SELECT StartDate FROM Contract WHERE Id = :deal.ContractId WITH USER_MODE].StartDate;
            if (contractStart != null && shipDate < contractStart) {
                throw userError('The shipping date can\'t be before the contract starts.');
            }
            if (deal.SyncedQuoteId == null) {
                throw userError('This opportunity has no synced quote. Every order comes from an accepted quote, so sync it first.');
            }
            // A call-off carries the accepted quote it comes from (validation rule Order_From_Quote).
            Order placed = new Order(AccountId = deal.AccountId, OpportunityId = deal.Id, ContractId = deal.ContractId, EffectiveDate = shipDate, Status = DRAFT,
                Pricebook2Id = deal.Pricebook2Id, CurrencyIsoCode = deal.CurrencyIsoCode, Description = 'Shipment created from the opportunity.',
                Quote__c = deal.SyncedQuoteId, Order_Source__c = SOURCE_SHIPMENT);
            Database.insert(placed, AccessLevel.USER_MODE);
            Database.insert(new OrderItem(OrderId = placed.Id, PricebookEntryId = getEntryId(deal, productId), Quantity = tons * ContractDeliveryService.KG_PER_TON, UnitPrice = getUnitPrice(deal, productId)), AccessLevel.USER_MODE);
            Order saved = [SELECT OrderNumber, Contract_Warning__c FROM Order WHERE Id = :placed.Id WITH USER_MODE];
            ActionResult result = new ActionResult();
            result.message = 'Order ' + saved.OrderNumber + ' was created for ' + tons.stripTrailingZeros().toPlainString() + ' t'
                + (String.isBlank(saved.Contract_Warning__c) ? '.' : ', at the opportunity\'s price. It goes over the contract, so agree the price of the extra tons: they are outside the contract terms.');
            return result;
        } catch (AuraHandledException problem) {
            throw problem;
        } catch (Exception problem) {
            throw handled('The shipment could not be created: ', problem);
        }
    }

    private static AuraHandledException handled(String prefix, Exception problem) {
        String detail = problem instanceof DmlException ? ((DmlException) problem).getDmlMessage(0) : problem.getMessage();
        return userError(prefix + detail);
    }

    // The message is set twice because AuraHandledException hides it from Apex (and tests) unless setMessage is called.
    private static AuraHandledException userError(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }

    private static Opportunity getDeal(Id dealId) {
        return [
            SELECT Id, AccountId, StageName, IsClosed, ContractId, Pricebook2Id, CurrencyIsoCode, SyncedQuoteId,
                (SELECT Product2Id, Product2.Name, Quantity, UnitPrice FROM OpportunityLineItems WHERE Product2.QuantityUnitOfMeasure = :ContractDeliveryService.WEIGHT_UNIT AND Product2.ProductCode != :ContractDeliveryService.TRANSPORT_PRODUCT_CODE ORDER BY Product2.Name)
            FROM Opportunity
            WHERE Id = :dealId
            WITH USER_MODE
        ];
    }

    private static List<Option> getMaterials(Opportunity deal) {
        Map<Id, String> namesById = new Map<Id, String>();
        if (deal.ContractId != null) {
            for (Contract_Line__c line : [SELECT Product__c, Product__r.Name FROM Contract_Line__c WHERE Contract__c = :deal.ContractId AND Product__c != null WITH USER_MODE ORDER BY Product__r.Name]) {
                namesById.put(line.Product__c, line.Product__r.Name);
            }
        }
        for (OpportunityLineItem line : deal.OpportunityLineItems) {
            namesById.put(line.Product2Id, line.Product2.Name);
        }
        List<Option> options = new List<Option>();
        for (Id productId : namesById.keySet()) {
            options.add(new Option(namesById.get(productId), productId));
        }
        return options;
    }

    private static Set<Id> getMaterialIds(Opportunity deal) {
        Set<Id> ids = new Set<Id>();
        for (Option material : getMaterials(deal)) {
            ids.add(material.value);
        }
        return ids;
    }

    private static Id getEntryId(Opportunity deal, Id productId) {
        List<PricebookEntry> entries = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :deal.Pricebook2Id AND CurrencyIsoCode = :deal.CurrencyIsoCode AND Product2Id = :productId AND IsActive = true WITH USER_MODE LIMIT 1];
        if (entries.isEmpty()) {
            throw userError('That material has no price in the opportunity\'s price book for ' + deal.CurrencyIsoCode + '.');
        }
        return entries[0].Id;
    }

    private static Decimal getUnitPrice(Opportunity deal, Id productId) {
        for (OpportunityLineItem line : deal.OpportunityLineItems) {
            if (line.Product2Id == productId) {
                return line.UnitPrice;
            }
        }
        return [SELECT UnitPrice FROM PricebookEntry WHERE Pricebook2Id = :deal.Pricebook2Id AND CurrencyIsoCode = :deal.CurrencyIsoCode AND Product2Id = :productId WITH USER_MODE LIMIT 1].UnitPrice;
    }

    private static List<OrderRow> getOrders(Opportunity deal, Set<Id> contractProductIds) {
        List<OrderRow> rows = new List<OrderRow>();
        Id contractId = deal.ContractId;
        Map<String, String> labelsByStatus = new Map<String, String>();
        for (Schema.PicklistEntry entry : Order.Status.getDescribe().getPicklistValues()) {
            labelsByStatus.put(entry.getValue(), entry.getLabel());
        }
        for (Order placed : [
            SELECT Id, OrderNumber, Status, EffectiveDate, Shipped_Date__c, Delivered_Date__c, TotalAmount, Contract_Warning__c, ContractId,
                (SELECT Product2Id, Product2.Name, Quantity FROM OrderItems WHERE Product2.QuantityUnitOfMeasure = :ContractDeliveryService.WEIGHT_UNIT AND Product2.ProductCode != :ContractDeliveryService.TRANSPORT_PRODUCT_CODE ORDER BY Product2.Name)
            FROM Order
            WHERE OpportunityId = :deal.Id OR (ContractId != null AND ContractId = :contractId)
            WITH USER_MODE
            ORDER BY EffectiveDate DESC, OrderNumber DESC
            LIMIT :MAX_ORDERS
        ]) {
            OrderRow row = new OrderRow(placed, labelsByStatus.get(placed.Status) ?? placed.Status);
            row.outsideContract = contractId != null && placed.ContractId != contractId;
            if (contractId != null && !row.outsideContract) {
                row.outsideMaterials = describeOutsideMaterials(placed, contractProductIds);
            }
            rows.add(row);
        }
        return rows;
    }

    // A contract order's materials that are not in the contract, such as "Sofiprime TEC 4 t", or null.
    private static String describeOutsideMaterials(Order placed, Set<Id> contractProductIds) {
        List<String> parts = new List<String>();
        for (OrderItem item : placed.OrderItems) {
            if (!contractProductIds.contains(item.Product2Id)) {
                parts.add(item.Product2.Name + ' ' + ContractDeliveryService.toTons(item.Quantity).stripTrailingZeros().toPlainString() + ' t');
            }
        }
        return parts.isEmpty() ? null : String.join(parts, ', ');
    }

    // Returns the materials in the contract.
    private static Set<Id> addContract(Panel panel, Id contractId) {
        Contract agreement = [
            SELECT Id, ContractNumber, toLabel(Status), StartDate, EndDate, Contracted_Tons__c, Ordered_Tons__c, Shipped_Tons__c, Delivered_Tons__c, Remaining_Tons__c, Contract_Warning__c, Delivery_Complete__c,
                (SELECT Product__c, Product__r.Name, Contracted_Tons__c, Ordered_Tons__c, Shipped_Tons__c, Delivered_Tons__c, Line_Status__c FROM Contract_Lines__r WHERE Contracted_Tons__c > 0 ORDER BY Product__r.Name)
            FROM Contract
            WHERE Id = :contractId
            WITH USER_MODE
        ];
        panel.hasContract = true;
        panel.contractId = agreement.Id;
        panel.contractNumber = agreement.ContractNumber;
        panel.contractStatus = agreement.Status;
        panel.startDate = agreement.StartDate;
        panel.endDate = agreement.EndDate;
        panel.totalTons = agreement.Contracted_Tons__c ?? 0;
        panel.shippedTons = agreement.Shipped_Tons__c ?? 0;
        panel.deliveredTons = agreement.Delivered_Tons__c ?? 0;
        panel.remainingTons = agreement.Remaining_Tons__c ?? 0;
        panel.pendingTons = Math.max(0, (agreement.Ordered_Tons__c ?? 0) - panel.shippedTons);
        panel.warning = agreement.Contract_Warning__c;
        panel.deliveryComplete = agreement.Delivery_Complete__c;
        panel.lines = new List<MaterialRow>();
        Set<Id> productIds = new Set<Id>();
        for (Contract_Line__c line : agreement.Contract_Lines__r) {
            panel.lines.add(new MaterialRow(line));
            productIds.add(line.Product__c);
        }
        return productIds;
    }

    private static void addDealProgress(Panel panel, Opportunity deal) {
        panel.hasContract = false;
        Decimal soldKg = 0;
        for (OpportunityLineItem line : deal.OpportunityLineItems) {
            soldKg += line.Quantity;
        }
        Decimal shippedKg = 0;
        Decimal deliveredKg = 0;
        Decimal pendingKg = 0;
        for (AggregateResult row : [
            SELECT Order.Status status, SUM(Quantity) weightKg
            FROM OrderItem
            WHERE Order.OpportunityId = :deal.Id AND Product2.QuantityUnitOfMeasure = :ContractDeliveryService.WEIGHT_UNIT AND Product2.ProductCode != :ContractDeliveryService.TRANSPORT_PRODUCT_CODE
            WITH USER_MODE
            GROUP BY Order.Status
        ]) {
            String status = (String) row.get('status');
            Decimal weightKg = (Decimal) row.get('weightKg');
            if (status != DRAFT) {
                shippedKg += weightKg;
            } else {
                pendingKg += weightKg;
            }
            if (status == ContractDeliveryService.DELIVERED) {
                deliveredKg += weightKg;
            }
        }
        panel.totalTons = ContractDeliveryService.toTons(soldKg);
        panel.shippedTons = ContractDeliveryService.toTons(shippedKg);
        panel.deliveredTons = ContractDeliveryService.toTons(deliveredKg);
        panel.pendingTons = ContractDeliveryService.toTons(pendingKg);
        panel.remainingTons = Math.max(0, panel.totalTons - panel.shippedTons);
    }

    private static Decimal percentOf(Decimal part, Decimal whole) {
        return whole == null || whole == 0 ? 0 : Math.min(100, (part ?? 0) / whole * 100).setScale(0, System.RoundingMode.HALF_UP);
    }

    /**
     * What the panel shows.
     */
    public class Panel {
        @AuraEnabled public String currencyCode;
        @AuraEnabled public Boolean dealClosed;
        @AuraEnabled public Boolean canAddShipment;
        @AuraEnabled public Boolean hasContract;
        @AuraEnabled public Id contractId;
        @AuraEnabled public String contractNumber;
        @AuraEnabled public String contractStatus;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date endDate;
        @AuraEnabled public Decimal totalTons;
        @AuraEnabled public Decimal shippedTons;
        @AuraEnabled public Decimal deliveredTons;
        @AuraEnabled public Decimal remainingTons;
        @AuraEnabled public Decimal pendingTons = 0;
        @AuraEnabled public Decimal percentPending = 0;
        @AuraEnabled public String warning;
        @AuraEnabled public Boolean deliveryComplete;
        @AuraEnabled public List<MaterialRow> lines;
        @AuraEnabled public List<OrderRow> orders;
        @AuraEnabled public List<Option> materials;
        @AuraEnabled public Decimal percentShipped;
        @AuraEnabled public Decimal percentDelivered;
    }

    /**
     * One material of the contract.
     */
    public class MaterialRow {
        @AuraEnabled public String name;
        @AuraEnabled public Decimal contractedTons;
        @AuraEnabled public Decimal orderedTons;
        @AuraEnabled public Decimal shippedTons;
        @AuraEnabled public Decimal deliveredTons;
        @AuraEnabled public Decimal pendingTons;
        @AuraEnabled public String status;
        @AuraEnabled public Decimal percentShipped;

        MaterialRow(Contract_Line__c line) {
            name = line.Product__r?.Name;
            contractedTons = line.Contracted_Tons__c ?? 0;
            orderedTons = line.Ordered_Tons__c ?? 0;
            shippedTons = line.Shipped_Tons__c ?? 0;
            deliveredTons = line.Delivered_Tons__c ?? 0;
            pendingTons = Math.max(0, orderedTons - shippedTons);
            status = line.Line_Status__c;
            percentShipped = percentOf(shippedTons, contractedTons);
        }
    }

    /**
     * One order. On a contract deal, an order without that contract is outside it and doesn't count in its figures.
     */
    public class OrderRow {
        @AuraEnabled public Id id;
        @AuraEnabled public Boolean outsideContract = false;
        @AuraEnabled public String outsideMaterials;
        @AuraEnabled public String orderNumber;
        @AuraEnabled public String status;
        @AuraEnabled public String statusLabel;
        @AuraEnabled public Date orderDate;
        @AuraEnabled public Date shippedDate;
        @AuraEnabled public Date deliveredDate;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public Decimal tons;
        @AuraEnabled public String materials;
        @AuraEnabled public String warning;
        @AuraEnabled public Boolean canDeliver;

        OrderRow(Order placed, String statusLabel) {
            id = placed.Id;
            orderNumber = placed.OrderNumber;
            status = placed.Status;
            this.statusLabel = statusLabel;
            orderDate = placed.EffectiveDate;
            shippedDate = placed.Shipped_Date__c;
            deliveredDate = placed.Delivered_Date__c;
            amount = placed.TotalAmount;
            warning = placed.Contract_Warning__c;
            canDeliver = placed.Status != ContractDeliveryService.DELIVERED;
            Decimal weightKg = 0;
            List<String> parts = new List<String>();
            for (OrderItem item : placed.OrderItems) {
                weightKg += item.Quantity;
                parts.add(item.Product2.Name + ' ' + ContractDeliveryService.toTons(item.Quantity).stripTrailingZeros().toPlainString() + ' t');
            }
            tons = ContractDeliveryService.toTons(weightKg);
            materials = String.join(parts, ', ');
        }
    }

    /**
     * A material the user can pick for a new shipment.
     */
    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public Id value;

        Option(String label, Id value) {
            this.label = label;
            this.value = value;
        }
    }

    /**
     * The outcome of an action.
     */
    public class ActionResult {
        @AuraEnabled public String message;
        @AuraEnabled public Boolean dealClosed = false;
    }
}