trigger CabopolAI_Product2 on Product2 (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Product2', Trigger.new, Trigger.oldMap);
}