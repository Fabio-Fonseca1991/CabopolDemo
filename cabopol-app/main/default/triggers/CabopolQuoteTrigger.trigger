trigger CabopolQuoteTrigger on Quote (before insert, after insert, after update) {
    if (Trigger.isBefore) {
        QuoteTransportationService.inheritAnswerFromDeals(Trigger.new);
    } else {
        QuoteTransportationService.handleQuoteChanges(Trigger.new, Trigger.oldMap);
    }
}