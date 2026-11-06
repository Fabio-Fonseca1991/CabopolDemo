trigger CabopolAI_OrderItem on OrderItem (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('OrderItem', Trigger.new, Trigger.oldMap);
}