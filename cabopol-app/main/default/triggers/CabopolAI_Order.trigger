trigger CabopolAI_Order on Order (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Order', Trigger.new, Trigger.oldMap);
}