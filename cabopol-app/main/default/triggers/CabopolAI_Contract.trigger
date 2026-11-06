trigger CabopolAI_Contract on Contract (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Contract', Trigger.new, Trigger.oldMap);
}