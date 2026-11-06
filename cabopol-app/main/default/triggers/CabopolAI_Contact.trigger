trigger CabopolAI_Contact on Contact (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Contact', Trigger.new, Trigger.oldMap);
}