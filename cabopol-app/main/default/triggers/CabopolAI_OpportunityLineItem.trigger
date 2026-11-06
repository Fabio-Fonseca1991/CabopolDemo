trigger CabopolAI_OpportunityLineItem on OpportunityLineItem (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('OpportunityLineItem', Trigger.new, Trigger.oldMap);
}