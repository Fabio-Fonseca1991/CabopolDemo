trigger CabopolOpportunityTrigger on Opportunity (after insert, after update) {
    OpportunityTransportationService.handleDealChanges(Trigger.new, Trigger.oldMap);
}