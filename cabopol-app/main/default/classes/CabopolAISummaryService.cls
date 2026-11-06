/** Requests a refresh on future business changes. No backfill and no AI calls in triggers. */
public without sharing class CabopolAISummaryService {
    @TestVisible static Boolean testEnabled;
    @TestVisible static Boolean suppressEnqueue = false;
    public static Boolean enabled() {
        if (Test.isRunningTest() && testEnabled != null) return testEnabled;
        Cabopol_AI_Summary_Config__mdt setting = Cabopol_AI_Summary_Config__mdt.getInstance('Default');
        return setting != null && setting.Enabled__c;
    }
    public static Id customerType() {
        Schema.RecordTypeInfo info = Account.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('Cliente_Cabopol');
        return info == null ? null : info.getRecordTypeId();
    }
    private static final Map<String,String> FIELDS = new Map<String,String>{
        'Account' => 'Name,RecordTypeId,OwnerId,Description,Industry,BillingCountry,BillingCity,Phone,Website,CurrencyIsoCode,Tipo_Cliente__c,Setor_Atividade__c,Aplicacoes__c,Familias_Interesse__c,Solucoes_Eco__c,Numero_Cliente_PHC__c,Open_Amount__c,Payment_Status_Label__c,Open_Statement_Entries__c,Oldest_Open_Due_Date__c',
        'Contact' => 'AccountId,Name,FirstName,LastName,Title,Department,Email,Phone,Description',
        'Opportunity' => 'AccountId,Name,StageName,Amount,CloseDate,NextStep,Description,CurrencyIsoCode,OwnerId,Familias_Discutidas__c,Seguimento_Recomendado__c',
        'OpportunityLineItem' => 'OpportunityId,Product2Id,Quantity,UnitPrice,TotalPrice,Description',
        'Order' => 'AccountId,Status,EffectiveDate,EndDate,ContractId,Description,CurrencyIsoCode',
        'OrderItem' => 'OrderId,Product2Id,Quantity,UnitPrice,TotalPrice,Description',
        'Fatura__c' => 'Cliente__c,Encomenda__c,Estado__c,Valor__c,Data_Emissao__c,Data_Vencimento__c,CurrencyIsoCode',
        'Conta_Corrente__c' => 'Cliente__c,Fatura__c,Estado__c,Tipo_Movimento__c,Valor__c,Data_Documento__c,Data_Vencimento__c,CurrencyIsoCode',
        'Case' => 'AccountId,ContactId,Subject,Description,Status,Priority,Reason,Type',
        'Contract' => 'AccountId,Status,StartDate,EndDate,ContractTerm,Description',
        'Task' => 'WhatId,WhoId,Subject,Description,Status,Priority,ActivityDate,OwnerId',
        'Event' => 'WhatId,WhoId,Subject,Description,StartDateTime,EndDateTime,Location,OwnerId',
        'Product2' => 'Name,ProductCode,Family,Description,QuantityUnitOfMeasure,IsActive'
    };
    public static void changed(String objectName, List<SObject> fresh, Map<Id,SObject> oldMap) {
        if (!enabled()) return;
        List<SObject> affected = new List<SObject>();
        if (fresh == null) {
            if (oldMap != null) affected.addAll(oldMap.values());
        } else {
            for (SObject row : fresh) {
                SObject previous = oldMap == null ? null : oldMap.get((Id)row.get('Id'));
                Boolean relevant = previous == null;
                if (!relevant) {
                    Map<String,Schema.SObjectField> schemaFields = row.getSObjectType().getDescribe().fields.getMap();
                    for (String field : FIELDS.get(objectName).split(',')) {
                        if (schemaFields.containsKey(field) && row.get(field) != previous.get(field)) { relevant = true; break; }
                    }
                }
                if (relevant) {
                    affected.add(row);
                    if (previous != null) affected.add(previous);
                }
            }
        }
        if (!affected.isEmpty()) request(resolveAccounts(objectName, affected));
    }
    private static Set<Id> resolveAccounts(String objectName, List<SObject> rows) {
        Set<Id> accounts = new Set<Id>();
        Set<Id> parents = new Set<Id>();
        Set<Id> contacts = new Set<Id>();
        Set<Id> related = new Set<Id>();
        for (SObject row : rows) {
            if (objectName == 'Account') accounts.add((Id)row.get('Id'));
            else if (objectName == 'Fatura__c' || objectName == 'Conta_Corrente__c') accounts.add((Id)row.get('Cliente__c'));
            else if (objectName == 'OpportunityLineItem') parents.add((Id)row.get('OpportunityId'));
            else if (objectName == 'OrderItem') parents.add((Id)row.get('OrderId'));
            else if (objectName == 'Product2') parents.add((Id)row.get('Id'));
            else if (objectName == 'Task' || objectName == 'Event') {
                related.add((Id)row.get('WhatId'));
                contacts.add((Id)row.get('WhoId'));
                accounts.add((Id)row.get('AccountId'));
            } else accounts.add((Id)row.get('AccountId'));
        }
        if (objectName == 'OpportunityLineItem') for (Opportunity x : [SELECT AccountId FROM Opportunity WHERE Id IN :parents WITH SYSTEM_MODE]) accounts.add(x.AccountId);
        if (objectName == 'OrderItem') for (Order x : [SELECT AccountId FROM Order WHERE Id IN :parents WITH SYSTEM_MODE]) accounts.add(x.AccountId);
        if (objectName == 'Product2') {
            for (OpportunityLineItem x : [SELECT Opportunity.AccountId FROM OpportunityLineItem WHERE Product2Id IN :parents WITH SYSTEM_MODE]) accounts.add(x.Opportunity.AccountId);
            for (OrderItem x : [SELECT Order.AccountId FROM OrderItem WHERE Product2Id IN :parents WITH SYSTEM_MODE]) accounts.add(x.Order.AccountId);
        }
        if (!related.isEmpty()) {
            for (Id idValue : related) if (idValue != null && idValue.getSObjectType() == Account.SObjectType) accounts.add(idValue);
            for (Opportunity x : [SELECT AccountId FROM Opportunity WHERE Id IN :related WITH SYSTEM_MODE]) accounts.add(x.AccountId);
            for (Order x : [SELECT AccountId FROM Order WHERE Id IN :related WITH SYSTEM_MODE]) accounts.add(x.AccountId);
            for (Contract x : [SELECT AccountId FROM Contract WHERE Id IN :related WITH SYSTEM_MODE]) accounts.add(x.AccountId);
            for (Fatura__c x : [SELECT Cliente__c FROM Fatura__c WHERE Id IN :related WITH SYSTEM_MODE]) accounts.add(x.Cliente__c);
            for (Conta_Corrente__c x : [SELECT Cliente__c FROM Conta_Corrente__c WHERE Id IN :related WITH SYSTEM_MODE]) accounts.add(x.Cliente__c);
        }
        if (!contacts.isEmpty()) for (Contact x : [SELECT AccountId FROM Contact WHERE Id IN :contacts WITH SYSTEM_MODE]) accounts.add(x.AccountId);
        accounts.remove(null);
        return accounts;
    }
    public static void request(Set<Id> accountIds) {
        if (accountIds == null || accountIds.isEmpty()) return;
        Id typeId = customerType();
        List<Account> updates = new List<Account>();
        List<Id> newlyPending = new List<Id>();
        for (Account a : [SELECT Id, AI_Summary_Status__c, AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id IN :accountIds AND RecordTypeId = :typeId WITH SYSTEM_MODE FOR UPDATE]) {
            if (a.AI_Summary_Status__c != 'Pending' && a.AI_Summary_Status__c != 'Processing') newlyPending.add(a.Id);
            Datetime stamp = System.now();
            updates.add(new Account(Id=a.Id, AI_Summary_Status__c='Pending', AI_Summary_Refresh_Requested_At__c=stamp));
        }
        if (!updates.isEmpty()) Database.update(updates, AccessLevel.SYSTEM_MODE);
        if (!newlyPending.isEmpty() && !suppressEnqueue) CabopolAISummaryJob.enqueue(newlyPending, 5);
    }
}