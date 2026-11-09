/** Claim and generation use separate transactions so no DML precedes an AI callout. */
public without sharing class CabopolAISummaryJob implements Queueable, Database.AllowsCallouts {
    private List<Id> remaining;
    private Id current;
    private Datetime requestedAt;
    @TestVisible static Boolean suppressChaining = false;
    @TestVisible static String testResponse = 'This customer has recorded Salesforce information. Review the available opportunities and outstanding follow-up.';
    @TestVisible static Boolean testFailure = false;
    public CabopolAISummaryJob(List<Id> ids) { remaining = new List<Id>(ids); }
    public static void enqueue(List<Id> ids, Integer delayMinutes) {
        if (ids.isEmpty()) return;
        AsyncOptions options = new AsyncOptions();
        options.MinimumQueueableDelayInMinutes = Test.isRunningTest() ? 0 : delayMinutes;
        options.MaximumQueueableStackDepth = 1000;
        System.enqueueJob(new CabopolAISummaryJob(ids), options);
    }
    public void execute(QueueableContext context) {
        if (!CabopolAISummaryService.enabled()) return;
        if (context != null) System.attachFinalizer(new Recovery(current,requestedAt,remaining));
        if (current == null) claim(); else generate();
    }
    @TestVisible private void claim() {
        if (remaining.isEmpty()) return;
        Id typeId = CabopolAISummaryService.customerType();
        List<Account> eligible = [SELECT Id, AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id IN :remaining AND RecordTypeId = :typeId AND AI_Summary_Status__c = 'Pending' WITH SYSTEM_MODE FOR UPDATE];
        if (eligible.isEmpty()) return;
        Account a = eligible[0];
        remaining.remove(remaining.indexOf(a.Id));
        Database.update(new Account(Id=a.Id, AI_Summary_Status__c='Processing'), AccessLevel.SYSTEM_MODE);
        CabopolAISummaryJob next = new CabopolAISummaryJob(remaining);
        next.current = a.Id; next.requestedAt = a.AI_Summary_Refresh_Requested_At__c;
        if (!suppressChaining) System.enqueueJob(next);
    }
    @TestVisible private void generate() {
        String output;
        Boolean failed = false;
        try {
            List<Account> scope = [SELECT Id, RecordTypeId, AI_Summary_Status__c, AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id = :current WITH SYSTEM_MODE];
            if (scope.isEmpty() || scope[0].RecordTypeId != CabopolAISummaryService.customerType()) { advance(); return; }
            if (scope[0].AI_Summary_Status__c != 'Processing' || scope[0].AI_Summary_Refresh_Requested_At__c != requestedAt) { remaining.add(current); advance(); return; }
            String grounding = CabopolAISummaryContext.build(current);
            output = validateOutput(invokePrompt(grounding));
        } catch (Exception failure) {
            failed = true;
            // Do not copy customer data, resolved prompts or provider messages into shared fields/logs.
        }
        List<Account> latest = [SELECT Id, RecordTypeId, AI_Summary_Status__c, AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id = :current WITH SYSTEM_MODE FOR UPDATE];
        if (!latest.isEmpty() && latest[0].RecordTypeId == CabopolAISummaryService.customerType()) {
            Account a = latest[0];
            if (a.AI_Summary_Status__c != 'Processing' || a.AI_Summary_Refresh_Requested_At__c != requestedAt) remaining.add(current);
            else {
                Account updateRow = new Account(Id=current, AI_Summary_Status__c=failed ? 'Error' : 'Updated');
                if (!failed) { updateRow.AI_Account_Summary__c=output; updateRow.AI_Summary_Last_Updated__c=System.now(); }
                Database.update(updateRow, AccessLevel.SYSTEM_MODE);
            }
        }
        advance();
    }
    private void advance() { if (!remaining.isEmpty() && !suppressChaining) System.enqueueJob(new CabopolAISummaryJob(remaining)); }
    @TestVisible private static String invokePrompt(String grounding) {
        if (Test.isRunningTest()) {
            if (testFailure) throw new SummaryException('Test provider failure');
            return testResponse;
        }
        ConnectApi.EinsteinPromptTemplateGenerationsInput input = new ConnectApi.EinsteinPromptTemplateGenerationsInput();
        input.isPreview = false;
        ConnectApi.WrappedValue wrapped = new ConnectApi.WrappedValue(); wrapped.value=grounding;
        input.inputParams = new Map<String,ConnectApi.WrappedValue>{'Input:Context'=>wrapped};
        input.additionalConfig = new ConnectApi.EinsteinLlmAdditionalConfigInput();
        // Must be an AI application Salesforce has registered; a custom name is rejected ("Application Name is a required field").
        input.additionalConfig.applicationName='PromptTemplateGenerationsInvocable';
        ConnectApi.EinsteinPromptTemplateGenerationsRepresentation result = ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate('Cabopol_Account_AI_Summary',input);
        if (result.generations == null || result.generations.isEmpty()) throw new SummaryException('No generation returned');
        return result.generations[0].text;
    }
    @TestVisible private static String validateOutput(String raw) {
        if (String.isBlank(raw)) throw new SummaryException('Empty response');
        String normalized=raw.replace('\r\n','\n').replace('\r','\n').trim();
        List<String> paragraphs=normalized.split('\\n\\s*\\n');
        if (paragraphs.size()>2 || normalized.split('\\s+').size()>180 || normalized.length()>6000) throw new SummaryException('Response exceeds short-summary contract');
        for (String line : normalized.split('\n')) if (Pattern.matches('^\\s*(?:[-*#]|[0-9]+[.)])\\s+.*',line)) throw new SummaryException('Response must be paragraphs');
        return normalized;
    }
    @TestVisible static void runGeneration(Id accountId, Datetime token) {
        CabopolAISummaryJob job=new CabopolAISummaryJob(new List<Id>());job.current=accountId;job.requestedAt=token;job.generate();
    }
    public class SummaryException extends Exception {}
    /** An unhandled platform/limit failure must not leave a permanent Processing badge. */
    private class Recovery implements Finalizer {
        private Id accountId;
        private Datetime token;
        private List<Id> pending;
        Recovery(Id accountId, Datetime token, List<Id> pending) {
            this.accountId=accountId;this.token=token;this.pending=new List<Id>(pending);
        }
        public void execute(FinalizerContext context) {
            if (context.getResult()==System.ParentJobResult.SUCCESS) return;
            recover(accountId,token,pending);
        }
    }
    @TestVisible private static void recover(Id accountId,Datetime token,List<Id> pending) {
        Set<Id> affected=new Set<Id>(pending);
        if (accountId!=null) affected.add(accountId);
        List<Account> failed=new List<Account>();
        List<Id> retry=new List<Id>();
        for (Account a:[SELECT Id,AI_Summary_Status__c,AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id IN :affected WITH SYSTEM_MODE FOR UPDATE]) {
            if (a.Id==accountId && a.AI_Summary_Status__c=='Pending') { retry.add(a.Id); continue; }
            if (a.Id==accountId && a.AI_Summary_Refresh_Requested_At__c!=token) continue;
            if (a.AI_Summary_Status__c=='Pending' || a.AI_Summary_Status__c=='Processing') failed.add(new Account(Id=a.Id,AI_Summary_Status__c='Error'));
        }
        if (!failed.isEmpty()) Database.update(failed,AccessLevel.SYSTEM_MODE);
        if (!retry.isEmpty() && !suppressChaining) enqueue(retry,0);
    }
}