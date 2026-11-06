trigger CabopolAI_Fatura on Fatura__c (after insert, after update, after delete, after undelete) {
    CabopolAISummaryService.changed('Fatura__c', Trigger.new, Trigger.oldMap);
}