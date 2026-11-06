trigger CabopolAI_Task on Task (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Task', Trigger.new, Trigger.oldMap);
}