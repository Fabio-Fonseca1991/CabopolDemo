trigger Conta_CorrenteTrigger on Conta_Corrente__c (after insert, after update, after delete, after undelete) {
    AccountPaymentStatusService.recalculate(AccountPaymentStatusService.getAffectedAccountIds(Trigger.new, Trigger.old));
}