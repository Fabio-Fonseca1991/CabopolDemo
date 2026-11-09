trigger CabopolQuoteTrigger on Quote (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        if (Trigger.isInsert) {
            QuoteTransportationService.inheritAnswerFromDeals(Trigger.new);
        } else {
            QuoteApprovalService.applyApprovalStatus(Trigger.new, Trigger.oldMap);
            QuoteOrderService.markConverting(Trigger.new, Trigger.oldMap);
        }
    } else {
        QuoteTransportationService.handleQuoteChanges(Trigger.new, Trigger.oldMap);
        if (Trigger.isUpdate) {
            QuoteOrderService.convertAcceptedQuotes(Trigger.new, Trigger.oldMap);
        }
    }
}