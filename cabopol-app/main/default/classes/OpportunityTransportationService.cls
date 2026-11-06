/**
 * Keeps the Transportation line on a deal in step with the Transportation Needed answer, the weight
 * of the deal's products and the customer's delivery location.
 * Rates come from the Transportation Rate custom metadata, so they can be changed in Setup without a deploy.
 * Uses system mode so that the calculated line stays correct for any user who can edit the deal.
 */
public with sharing class OpportunityTransportationService {
    @TestVisible
    private static final String TRANSPORT_PRODUCT_CODE = 'DEMO-TRANSPORT';
    @TestVisible
    private static final String WAITING_FOR_PRODUCTS = 'Calculated when the deal has products sold by weight.';
    private static final String NEEDED = 'Yes';
    private static final String WEIGHT_UNIT = 'kg';
    private static final Decimal TRUCK_PAYLOAD_KG = 24000;
    // A part load reaches the price of a full truck at about 24 of a truck's 33 pallets (33 / 24).
    private static final Decimal PART_LOAD_FACTOR = 1.375;
    // Part-load rates per km are about a third of full-truck rates, so a small load never costs less than this share.
    private static final Decimal MINIMUM_PART_LOAD_SHARE = 0.33;
    private static final Integer CALCULATION_MAX_LENGTH = 255;

    /**
     * Synchronizes deals whose answer, customer or currency changed, and blocks the save when no price can be calculated.
     *
     * @param deals Deals after the change.
     * @param oldDealsById Deals before the change, or null on insert.
     */
    public static void handleDealChanges(List<Opportunity> deals, Map<Id, Opportunity> oldDealsById) {
        Set<Id> dealIds = new Set<Id>();
        for (Opportunity deal : deals) {
            Opportunity oldDeal = oldDealsById?.get(deal.Id);
            Boolean isNeeded = deal.Transportation_Needed__c == NEEDED;
            Boolean wasNeeded = oldDeal?.Transportation_Needed__c == NEEDED;
            if (isNeeded != wasNeeded || (isNeeded && (deal.AccountId != oldDeal.AccountId || deal.CurrencyIsoCode != oldDeal.CurrencyIsoCode))) {
                dealIds.add(deal.Id);
            }
        }
        Map<Id, String> problemsByDealId = synchronize(dealIds);
        for (Opportunity deal : deals) {
            if (problemsByDealId.containsKey(deal.Id)) {
                deal.addError(problemsByDealId.get(deal.Id));
            }
        }
    }

    /**
     * Recalculates deals when a product is added or removed, or its quantity changes.
     * Changes to the Transportation line itself are ignored, so a price typed by hand stays until the weight changes.
     *
     * @param newLines Lines after the change, or null on delete.
     * @param oldLines Lines before the change, or null on insert.
     */
    public static void handleLineChanges(List<OpportunityLineItem> newLines, List<OpportunityLineItem> oldLines) {
        List<OpportunityLineItem> changedLines = getWeightChanges(newLines, oldLines);
        Set<Id> dealIds = new Set<Id>();
        for (OpportunityLineItem line : changedLines) {
            dealIds.add(line.OpportunityId);
        }
        Map<Id, String> problemsByDealId = synchronize(dealIds);
        for (OpportunityLineItem line : changedLines) {
            if (problemsByDealId.containsKey(line.OpportunityId)) {
                line.addError(problemsByDealId.get(line.OpportunityId));
            }
        }
    }

    /**
     * Adds, updates or removes the Transportation line on the given deals and records how it was calculated.
     *
     * @param dealIds Deals to synchronize.
     * @return The reason for each deal that could not be priced, by deal id. Never null.
     * @example
     * Map<Id, String> problems = OpportunityTransportationService.synchronize(new Set<Id>{ dealId });
     */
    public static Map<Id, String> synchronize(Set<Id> dealIds) {
        Map<Id, String> problemsByDealId = new Map<Id, String>();
        if (dealIds == null || dealIds.isEmpty()) {
            return problemsByDealId;
        }
        List<Opportunity> deals = [
            SELECT Id, CurrencyIsoCode, Pricebook2Id, Transportation_Needed__c, Transportation_Calculation__c,
                Account.ShippingCity, Account.ShippingCountry, Account.BillingCity, Account.BillingCountry,
                (SELECT Id, Quantity, UnitPrice, Product2.ProductCode, Product2.QuantityUnitOfMeasure FROM OpportunityLineItems)
            FROM Opportunity
            WHERE Id IN :dealIds
            WITH SYSTEM_MODE
        ];
        ChangeSet changes = new ChangeSet(getTransportEntries(deals), getCurrencyRates());
        for (Opportunity deal : deals) {
            String problem = changes.plan(deal);
            if (problem != null) {
                problemsByDealId.put(deal.Id, problem);
            }
        }
        changes.save();
        return problemsByDealId;
    }

    @TestVisible
    private static Decimal calculateCharge(Transportation_Rate__mdt rate, Decimal weightKg) {
        Decimal truckPrice = Math.max(rate.Distance_Km__c * rate.Rate_Per_Km__c, rate.Minimum_Charge__c);
        Decimal fullTrucks = Math.floor(weightKg / TRUCK_PAYLOAD_KG);
        Decimal remainderKg = weightKg - fullTrucks * TRUCK_PAYLOAD_KG;
        Decimal partLoadShare = 0;
        if (remainderKg > 0) {
            partLoadShare = Math.min(1, Math.max(MINIMUM_PART_LOAD_SHARE, remainderKg / TRUCK_PAYLOAD_KG * PART_LOAD_FACTOR));
        }
        return (fullTrucks + partLoadShare) * truckPrice;
    }

    private static List<OpportunityLineItem> getWeightChanges(List<OpportunityLineItem> newLines, List<OpportunityLineItem> oldLines) {
        Set<Id> transportProductIds = new Map<Id, Product2>([SELECT Id FROM Product2 WHERE ProductCode = :TRANSPORT_PRODUCT_CODE WITH SYSTEM_MODE]).keySet();
        Map<Id, OpportunityLineItem> oldLinesById = new Map<Id, OpportunityLineItem>(oldLines ?? new List<OpportunityLineItem>());
        List<OpportunityLineItem> changedLines = new List<OpportunityLineItem>();
        for (OpportunityLineItem line : newLines ?? oldLines) {
            OpportunityLineItem oldLine = newLines == null ? null : oldLinesById.get(line.Id);
            if (!transportProductIds.contains(line.Product2Id) && (oldLine == null || oldLine.Quantity != line.Quantity)) {
                changedLines.add(line);
            }
        }
        return changedLines;
    }

    private static Map<String, Id> getTransportEntries(List<Opportunity> deals) {
        Set<Id> priceBookIds = new Set<Id>();
        for (Opportunity deal : deals) {
            priceBookIds.add(deal.Pricebook2Id);
        }
        priceBookIds.remove(null);
        Map<String, Id> entryIdsByKey = new Map<String, Id>();
        for (PricebookEntry entry : [SELECT Id, Pricebook2Id, CurrencyIsoCode FROM PricebookEntry WHERE Pricebook2Id IN :priceBookIds AND Product2.ProductCode = :TRANSPORT_PRODUCT_CODE AND IsActive = true WITH SYSTEM_MODE]) {
            entryIdsByKey.put(entry.Pricebook2Id + entry.CurrencyIsoCode, entry.Id);
        }
        return entryIdsByKey;
    }

    private static Map<String, Decimal> getCurrencyRates() {
        Map<String, Decimal> ratesByCurrency = new Map<String, Decimal>();
        for (CurrencyType currencyRate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsActive = true WITH SYSTEM_MODE]) {
            ratesByCurrency.put(currencyRate.IsoCode, currencyRate.ConversionRate);
        }
        return ratesByCurrency;
    }

    private static Transportation_Rate__mdt findRate(Account customer) {
        Boolean hasShippingCountry = String.isNotBlank(customer?.ShippingCountry);
        String country = hasShippingCountry ? customer.ShippingCountry : customer?.BillingCountry;
        String city = hasShippingCountry ? customer.ShippingCity : customer?.BillingCity;
        Map<String, Transportation_Rate__mdt> ratesByLocation = new Map<String, Transportation_Rate__mdt>();
        for (Transportation_Rate__mdt rate : Transportation_Rate__mdt.getAll().values()) {
            ratesByLocation.put(locationKey(rate.Country__c, rate.City__c), rate);
        }
        return ratesByLocation.get(locationKey(country, city)) ?? ratesByLocation.get(locationKey(country, null));
    }

    private static String locationKey(String country, String city) {
        return ((country ?? '') + '|' + (city ?? '')).trim().toLowerCase();
    }

    private static String describeCalculation(Transportation_Rate__mdt rate, Decimal weightKg, String currencyCode, Decimal charge) {
        String location = String.isBlank(rate.City__c) ? rate.Country__c + ' (country average)' : rate.City__c + ', ' + rate.Country__c;
        Decimal fullTrucks = Math.floor(weightKg / TRUCK_PAYLOAD_KG);
        Boolean hasPartLoad = weightKg > fullTrucks * TRUCK_PAYLOAD_KG;
        String load = (fullTrucks > 0 ? fullTrucks.intValue() + ' full truck(s)' : '') + (fullTrucks > 0 && hasPartLoad ? ' and ' : '') + (hasPartLoad ? 'a part load' : '');
        return (currencyCode + ' ' + charge.format() + ' for ' + weightKg.format() + ' kg to ' + location + ', ' + rate.Distance_Km__c.format() + ' km from ' + rate.Origin_Plant__c + ': ' + load + '.').abbreviate(CALCULATION_MAX_LENGTH);
    }

    private with sharing class ChangeSet {
        private final Map<String, Id> entryIdsByKey;
        private final Map<String, Decimal> ratesByCurrency;
        private final List<OpportunityLineItem> linesToInsert = new List<OpportunityLineItem>();
        private final List<OpportunityLineItem> linesToUpdate = new List<OpportunityLineItem>();
        private final List<OpportunityLineItem> linesToDelete = new List<OpportunityLineItem>();
        private final List<Opportunity> dealsToUpdate = new List<Opportunity>();

        ChangeSet(Map<String, Id> entryIdsByKey, Map<String, Decimal> ratesByCurrency) {
            this.entryIdsByKey = entryIdsByKey;
            this.ratesByCurrency = ratesByCurrency;
        }

        String plan(Opportunity deal) {
            List<OpportunityLineItem> transportLines = new List<OpportunityLineItem>();
            Decimal weightKg = 0;
            for (OpportunityLineItem line : deal.OpportunityLineItems) {
                if (line.Product2.ProductCode == TRANSPORT_PRODUCT_CODE) {
                    transportLines.add(line);
                } else if (line.Product2.QuantityUnitOfMeasure == WEIGHT_UNIT) {
                    weightKg += line.Quantity;
                }
            }
            if (deal.Transportation_Needed__c != NEEDED) {
                linesToDelete.addAll(transportLines);
                recordCalculation(deal, null);
                return null;
            }
            Transportation_Rate__mdt rate = findRate(deal.Account);
            if (rate == null) {
                return 'No transportation rate is set up for this customer\'s country. Add one under Transportation Rates in Setup, or choose No.';
            }
            if (weightKg == 0) {
                linesToDelete.addAll(transportLines);
                recordCalculation(deal, WAITING_FOR_PRODUCTS);
                return null;
            }
            return planCharge(deal, rate, weightKg, transportLines);
        }

        void save() {
            if (!linesToDelete.isEmpty()) {
                Database.delete(linesToDelete, AccessLevel.SYSTEM_MODE);
            }
            if (!linesToInsert.isEmpty()) {
                Database.insert(linesToInsert, AccessLevel.SYSTEM_MODE);
            }
            if (!linesToUpdate.isEmpty()) {
                Database.update(linesToUpdate, AccessLevel.SYSTEM_MODE);
            }
            if (!dealsToUpdate.isEmpty()) {
                Database.update(dealsToUpdate, AccessLevel.SYSTEM_MODE);
            }
        }

        private String planCharge(Opportunity deal, Transportation_Rate__mdt rate, Decimal weightKg, List<OpportunityLineItem> transportLines) {
            Id entryId = entryIdsByKey.get(deal.Pricebook2Id + deal.CurrencyIsoCode);
            if (entryId == null) {
                return 'The Transportation product is not in this deal\'s price book for ' + deal.CurrencyIsoCode + '. Add it to the price book, or choose No.';
            }
            Decimal charge = convert(calculateCharge(rate, weightKg), rate.Rate_Currency__c, deal.CurrencyIsoCode).setScale(2, System.RoundingMode.HALF_UP);
            String calculation = describeCalculation(rate, weightKg, deal.CurrencyIsoCode, charge);
            if (transportLines.isEmpty()) {
                linesToInsert.add(new OpportunityLineItem(OpportunityId = deal.Id, PricebookEntryId = entryId, Quantity = 1, UnitPrice = charge, Description = calculation));
            } else {
                OpportunityLineItem line = transportLines.remove(0);
                linesToDelete.addAll(transportLines);
                if (line.UnitPrice != charge) {
                    linesToUpdate.add(new OpportunityLineItem(Id = line.Id, UnitPrice = charge, Description = calculation));
                }
            }
            recordCalculation(deal, calculation);
            return null;
        }

        private void recordCalculation(Opportunity deal, String calculation) {
            if (deal.Transportation_Calculation__c != calculation) {
                dealsToUpdate.add(new Opportunity(Id = deal.Id, Transportation_Calculation__c = calculation));
            }
        }

        private Decimal convert(Decimal amount, String fromCurrency, String toCurrency) {
            if (fromCurrency == toCurrency || !ratesByCurrency.containsKey(fromCurrency) || !ratesByCurrency.containsKey(toCurrency)) {
                return amount;
            }
            return amount / ratesByCurrency.get(fromCurrency) * ratesByCurrency.get(toCurrency);
        }
    }
}