/**
 * Keeps a Cabopol quote's Status in step with whether it needs approval. A quote whose total in EUR reaches
 * the Cabopol Quote Approval threshold, or whose discount is above the maximum, and has no approval for its
 * current total and discount moves to Needs Review; one that no longer needs approval moves back to Draft.
 * Runs before update, so it works from the quote's own values: formula fields are not recalculated yet.
 * The approval itself is the approval process Cabopol_Quote_Approval.
 */
public with sharing class QuoteApprovalService {
    @TestVisible
    private static final String DRAFT = 'Draft';
    @TestVisible
    private static final String NEEDS_REVIEW = 'Needs Review';
    private static final Set<String> STATUSES_TO_REVIEW = new Set<String>{ 'Draft', 'Approved', 'Presented' };
    private static final String CABOPOL_DEAL_TYPE = 'Negocio_Cabopol';
    private static final String SETTINGS_RECORD = 'Default';
    private static Map<String, Decimal> ratesByCurrency;

    /**
     * Moves Cabopol quotes to Needs Review, or back to Draft, as their total and discount require.
     * Quotes whose Status the user is changing in the same save are left alone; the validation rules check those.
     *
     * @param quotes Quotes after the change, before they are saved.
     * @param oldQuotesById Quotes before the change.
     */
    public static void applyApprovalStatus(List<Quote> quotes, Map<Id, Quote> oldQuotesById) {
        List<Quote> candidates = new List<Quote>();
        Set<Id> dealIds = new Set<Id>();
        for (Quote changed : quotes) {
            if (changed.OpportunityId != null && changed.Status == oldQuotesById.get(changed.Id).Status) {
                candidates.add(changed);
                dealIds.add(changed.OpportunityId);
            }
        }
        if (candidates.isEmpty()) {
            return;
        }
        Set<Id> cabopolDealIds = new Map<Id, Opportunity>([SELECT Id FROM Opportunity WHERE Id IN :dealIds AND RecordType.DeveloperName = :CABOPOL_DEAL_TYPE WITH SYSTEM_MODE]).keySet();
        for (Quote changed : candidates) {
            if (!cabopolDealIds.contains(changed.OpportunityId)) {
                continue;
            }
            Boolean needsApproval = requiresApproval(changed);
            if (needsApproval && !hasValidApproval(changed) && STATUSES_TO_REVIEW.contains(changed.Status)) {
                changed.Status = NEEDS_REVIEW;
            } else if (!needsApproval && changed.Status == NEEDS_REVIEW) {
                changed.Status = DRAFT;
            }
        }
    }

    /**
     * @param subject A quote with TotalPrice, Discount and CurrencyIsoCode.
     * @return Whether its total in EUR reaches the threshold or its discount is above the maximum.
     */
    public static Boolean requiresApproval(Quote subject) {
        Cabopol_Quote_Approval__mdt settings = Cabopol_Quote_Approval__mdt.getInstance(SETTINGS_RECORD);
        if (settings == null) {
            return false;
        }
        Boolean overThreshold = settings.Threshold_EUR__c != null && totalInEur(subject) >= settings.Threshold_EUR__c;
        Boolean overDiscount = settings.Max_Discount__c != null && (subject.Discount ?? 0) > settings.Max_Discount__c;
        return overThreshold || overDiscount;
    }

    /**
     * @param subject A quote.
     * @return Its total price converted to EUR, the corporate currency, to 2 decimals.
     */
    public static Decimal totalInEur(Quote subject) {
        Decimal rate = getRates().get(subject.CurrencyIsoCode) ?? 1;
        return ((subject.TotalPrice ?? 0) / rate).setScale(2, System.RoundingMode.HALF_UP);
    }

    // The same test as the formula Approval_Valid__c: approval granted, for this total and this discount.
    private static Boolean hasValidApproval(Quote subject) {
        if (subject.Approval_Granted__c != true || subject.Approved_Total_EUR__c == null) {
            return false;
        }
        Boolean sameTotal = subject.Approved_Total_EUR__c.setScale(2, System.RoundingMode.HALF_UP) == totalInEur(subject);
        Boolean sameDiscount = (subject.Approved_Discount__c ?? 0).setScale(4, System.RoundingMode.HALF_UP) == (subject.Discount ?? 0).setScale(4, System.RoundingMode.HALF_UP);
        return sameTotal && sameDiscount;
    }

    private static Map<String, Decimal> getRates() {
        if (ratesByCurrency == null) {
            ratesByCurrency = new Map<String, Decimal>();
            for (CurrencyType rate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsActive = true WITH SYSTEM_MODE]) {
                ratesByCurrency.put(rate.IsoCode, rate.ConversionRate);
            }
        }
        return ratesByCurrency;
    }
}