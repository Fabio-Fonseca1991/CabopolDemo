trigger CabopolAI_Event on Event (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Event', Trigger.new, Trigger.oldMap);
}