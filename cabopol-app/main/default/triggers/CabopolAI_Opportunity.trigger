trigger CabopolAI_Opportunity on Opportunity (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Opportunity', Trigger.new, Trigger.oldMap);
}