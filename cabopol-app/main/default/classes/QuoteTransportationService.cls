/**
 * Keeps the Transportation line on a quote in step with the Transportation Needed answer, the weight
 * of the quote's products and the delivery location. Start Sync then carries the line to the deal,
 * and formula fields on the deal show the answer and the calculation of its synced quote.
 * Rates come from the Transportation Rate custom metadata, so they can be changed in Setup without a deploy.
 * Uses system mode so that the calculated line stays correct for any user who can edit the quote.
 */
public with sharing class QuoteTransportationService {
    @TestVisible
    private static final String TRANSPORT_PRODUCT_CODE = 'DEMO-TRANSPORT';
    @TestVisible
    private static final String WAITING_FOR_PRODUCTS = 'Calculated when the quote has products sold by weight.';
    private static final String NEEDED = 'Yes';
    private static final String WEIGHT_UNIT = 'kg';
    private static final Decimal TRUCK_PAYLOAD_KG = 24000;
    // A part load reaches the price of a full truck at about 73% of the truck (Calcargo: near 10 of 13.6 loading metres).
    private static final Decimal PART_LOAD_FACTOR = 1.375;
    // Assumption: a small load never costs less than about a third of a truck.
    private static final Decimal MINIMUM_PART_LOAD_SHARE = 0.33;
    private static final Integer CALCULATION_MAX_LENGTH = 255;

    /**
     * Gives a new quote the deal's answer, so a second proposal on a deal keeps what the first one said.
     *
     * @param quotes New quotes, before they are saved.
     */
    public static void inheritAnswerFromDeals(List<Quote> quotes) {
        Set<Id> dealIds = new Set<Id>();
        for (Quote quote : quotes) {
            dealIds.add(quote.OpportunityId);
        }
        Map<Id, Opportunity> dealsById = new Map<Id, Opportunity>([SELECT Id, Quote_Transportation_Needed__c FROM Opportunity WHERE Id IN :dealIds WITH SYSTEM_MODE]);
        for (Quote quote : quotes) {
            if (String.isBlank(quote.Transportation_Needed__c) && dealsById.containsKey(quote.OpportunityId)) {
                quote.Transportation_Needed__c = dealsById.get(quote.OpportunityId).Quote_Transportation_Needed__c;
            }
        }
    }

    /**
     * Synchronizes quotes whose answer or delivery address changed, and blocks the save when no price can be calculated.
     *
     * @param quotes Quotes after the change.
     * @param oldQuotesById Quotes before the change, or null on insert.
     */
    public static void handleQuoteChanges(List<Quote> quotes, Map<Id, Quote> oldQuotesById) {
        Set<Id> quoteIds = new Set<Id>();
        for (Quote quote : quotes) {
            Quote oldQuote = oldQuotesById?.get(quote.Id);
            Boolean isNeeded = quote.Transportation_Needed__c == NEEDED;
            Boolean wasNeeded = oldQuote?.Transportation_Needed__c == NEEDED;
            if (isNeeded != wasNeeded || (isNeeded && hasNewAddress(quote, oldQuote))) {
                quoteIds.add(quote.Id);
            }
        }
        Map<Id, String> problemsByQuoteId = synchronize(quoteIds);
        for (Quote quote : quotes) {
            if (problemsByQuoteId.containsKey(quote.Id)) {
                quote.addError(problemsByQuoteId.get(quote.Id));
            }
        }
    }

    /**
     * Recalculates quotes when a product is added or removed, or its quantity changes.
     * Changes to the Transportation line itself are ignored, so a price typed by hand stays until the weight changes.
     *
     * @param newLines Lines after the change, or null on delete.
     * @param oldLines Lines before the change, or null on insert.
     */
    public static void handleLineChanges(List<QuoteLineItem> newLines, List<QuoteLineItem> oldLines) {
        List<QuoteLineItem> changedLines = getWeightChanges(newLines, oldLines);
        Set<Id> quoteIds = new Set<Id>();
        for (QuoteLineItem line : changedLines) {
            quoteIds.add(line.QuoteId);
        }
        Map<Id, String> problemsByQuoteId = synchronize(quoteIds);
        for (QuoteLineItem line : changedLines) {
            if (problemsByQuoteId.containsKey(line.QuoteId)) {
                line.addError(problemsByQuoteId.get(line.QuoteId));
            }
        }
    }

    /**
     * Adds, updates or removes the Transportation line on the given quotes and records how it was calculated.
     *
     * @param quoteIds Quotes to synchronize.
     * @return The reason for each quote that could not be priced, by quote id. Never null.
     * @example
     * Map<Id, String> problems = QuoteTransportationService.synchronize(new Set<Id>{ quoteId });
     */
    public static Map<Id, String> synchronize(Set<Id> quoteIds) {
        Map<Id, String> problemsByQuoteId = new Map<Id, String>();
        if (quoteIds == null || quoteIds.isEmpty()) {
            return problemsByQuoteId;
        }
        List<Quote> quotes = [
            SELECT Id, CurrencyIsoCode, Pricebook2Id, Transportation_Needed__c, Transportation_Calculation__c,
                ShippingCity, ShippingCountry, Account.ShippingCity, Account.ShippingCountry, Account.BillingCity, Account.BillingCountry,
                (SELECT Id, Quantity, UnitPrice, Product2.ProductCode, Product2.QuantityUnitOfMeasure FROM QuoteLineItems)
            FROM Quote
            WHERE Id IN :quoteIds
            WITH SYSTEM_MODE
        ];
        ChangeSet changes = new ChangeSet(getTransportEntries(quotes), getCurrencyRates());
        for (Quote quote : quotes) {
            String problem = changes.plan(quote);
            if (problem != null) {
                problemsByQuoteId.put(quote.Id, problem);
            }
        }
        changes.save();
        return problemsByQuoteId;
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

    private static Boolean hasNewAddress(Quote quote, Quote oldQuote) {
        return quote.ShippingCity != oldQuote?.ShippingCity || quote.ShippingCountry != oldQuote?.ShippingCountry;
    }

    private static List<QuoteLineItem> getWeightChanges(List<QuoteLineItem> newLines, List<QuoteLineItem> oldLines) {
        Set<Id> transportEntryIds = new Map<Id, PricebookEntry>([SELECT Id FROM PricebookEntry WHERE Product2.ProductCode = :TRANSPORT_PRODUCT_CODE WITH SYSTEM_MODE]).keySet();
        Map<Id, QuoteLineItem> oldLinesById = new Map<Id, QuoteLineItem>(oldLines ?? new List<QuoteLineItem>());
        List<QuoteLineItem> changedLines = new List<QuoteLineItem>();
        for (QuoteLineItem line : newLines ?? oldLines) {
            QuoteLineItem oldLine = newLines == null ? null : oldLinesById.get(line.Id);
            if (!transportEntryIds.contains(line.PricebookEntryId) && (oldLine == null || oldLine.Quantity != line.Quantity)) {
                changedLines.add(line);
            }
        }
        return changedLines;
    }

    private static Map<String, PricebookEntry> getTransportEntries(List<Quote> quotes) {
        Set<Id> priceBookIds = new Set<Id>();
        for (Quote quote : quotes) {
            priceBookIds.add(quote.Pricebook2Id);
        }
        priceBookIds.remove(null);
        Map<String, PricebookEntry> entriesByKey = new Map<String, PricebookEntry>();
        for (PricebookEntry entry : [SELECT Id, Product2Id, Pricebook2Id, CurrencyIsoCode FROM PricebookEntry WHERE Pricebook2Id IN :priceBookIds AND Product2.ProductCode = :TRANSPORT_PRODUCT_CODE AND IsActive = true WITH SYSTEM_MODE]) {
            entriesByKey.put(entry.Pricebook2Id + entry.CurrencyIsoCode, entry);
        }
        return entriesByKey;
    }

    private static Map<String, Decimal> getCurrencyRates() {
        Map<String, Decimal> ratesByCurrency = new Map<String, Decimal>();
        for (CurrencyType currencyRate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsActive = true WITH SYSTEM_MODE]) {
            ratesByCurrency.put(currencyRate.IsoCode, currencyRate.ConversionRate);
        }
        return ratesByCurrency;
    }

    /**
     * The delivery location is the quote's shipping address, then the customer's shipping address, then its billing address.
     */
    private static Transportation_Rate__mdt findRate(Quote quote) {
        String country = quote.ShippingCountry;
        String city = quote.ShippingCity;
        if (String.isBlank(country)) {
            country = quote.Account?.ShippingCountry;
            city = quote.Account?.ShippingCity;
        }
        if (String.isBlank(country)) {
            country = quote.Account?.BillingCountry;
            city = quote.Account?.BillingCity;
        }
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
        private final Map<String, PricebookEntry> entriesByKey;
        private final Map<String, Decimal> ratesByCurrency;
        private final List<QuoteLineItem> linesToInsert = new List<QuoteLineItem>();
        private final List<QuoteLineItem> linesToUpdate = new List<QuoteLineItem>();
        private final List<QuoteLineItem> linesToDelete = new List<QuoteLineItem>();
        private final List<Quote> quotesToUpdate = new List<Quote>();

        ChangeSet(Map<String, PricebookEntry> entriesByKey, Map<String, Decimal> ratesByCurrency) {
            this.entriesByKey = entriesByKey;
            this.ratesByCurrency = ratesByCurrency;
        }

        String plan(Quote quote) {
            List<QuoteLineItem> transportLines = new List<QuoteLineItem>();
            Decimal weightKg = 0;
            for (QuoteLineItem line : quote.QuoteLineItems) {
                if (line.Product2.ProductCode == TRANSPORT_PRODUCT_CODE) {
                    transportLines.add(line);
                } else if (line.Product2.QuantityUnitOfMeasure == WEIGHT_UNIT) {
                    weightKg += line.Quantity;
                }
            }
            if (quote.Transportation_Needed__c != NEEDED) {
                linesToDelete.addAll(transportLines);
                recordCalculation(quote, null);
                return null;
            }
            Transportation_Rate__mdt rate = findRate(quote);
            if (rate == null) {
                return 'No transportation rate is set up for this delivery country. Add one under Transportation Rates in Setup, or choose No.';
            }
            if (weightKg == 0) {
                linesToDelete.addAll(transportLines);
                recordCalculation(quote, WAITING_FOR_PRODUCTS);
                return null;
            }
            return planCharge(quote, rate, weightKg, transportLines);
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
            if (!quotesToUpdate.isEmpty()) {
                Database.update(quotesToUpdate, AccessLevel.SYSTEM_MODE);
            }
        }

        private String planCharge(Quote quote, Transportation_Rate__mdt rate, Decimal weightKg, List<QuoteLineItem> transportLines) {
            PricebookEntry entry = entriesByKey.get(quote.Pricebook2Id + quote.CurrencyIsoCode);
            if (entry == null) {
                return 'The Transportation product is not in this quote\'s price book for ' + quote.CurrencyIsoCode + '. Add it to the price book, or choose No.';
            }
            Decimal charge = convert(calculateCharge(rate, weightKg), rate.Rate_Currency__c, quote.CurrencyIsoCode).setScale(2, System.RoundingMode.HALF_UP);
            String calculation = describeCalculation(rate, weightKg, quote.CurrencyIsoCode, charge);
            if (transportLines.isEmpty()) {
                linesToInsert.add(new QuoteLineItem(QuoteId = quote.Id, PricebookEntryId = entry.Id, Product2Id = entry.Product2Id, Quantity = 1, UnitPrice = charge, Description = calculation));
            } else {
                QuoteLineItem line = transportLines.remove(0);
                linesToDelete.addAll(transportLines);
                if (line.UnitPrice != charge) {
                    linesToUpdate.add(new QuoteLineItem(Id = line.Id, UnitPrice = charge, Description = calculation));
                }
            }
            recordCalculation(quote, calculation);
            return null;
        }

        private void recordCalculation(Quote quote, String calculation) {
            if (quote.Transportation_Calculation__c != calculation) {
                quotesToUpdate.add(new Quote(Id = quote.Id, Transportation_Calculation__c = calculation));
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