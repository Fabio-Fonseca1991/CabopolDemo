trigger CabopolAI_Conta_Corrente on Conta_Corrente__c (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Conta_Corrente__c', Trigger.new, Trigger.oldMap);
}