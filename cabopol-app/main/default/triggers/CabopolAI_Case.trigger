trigger CabopolAI_Case on Case (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Case', Trigger.new, Trigger.oldMap);
}