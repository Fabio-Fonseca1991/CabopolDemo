trigger CabopolQuoteLineItemTrigger on QuoteLineItem (after insert, after update, after delete) {
    QuoteTransportationService.handleLineChanges(Trigger.new, Trigger.old);
}