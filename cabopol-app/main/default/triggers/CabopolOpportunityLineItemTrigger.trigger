trigger CabopolOpportunityLineItemTrigger on OpportunityLineItem (after insert, after update, after delete) {
    OpportunityTransportationService.handleLineChanges(Trigger.new, Trigger.old);
}