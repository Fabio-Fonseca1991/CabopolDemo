trigger CabopolAI_Account on Account (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Account', Trigger.new, Trigger.oldMap);
}