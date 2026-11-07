trigger CabopolOpportunityTrigger on Opportunity (before update) {
    DealDeliveryService.checkDealsCanClose(Trigger.new, Trigger.oldMap);
}