/** Grounding honors the editing user's record sharing and field permissions. */
public with sharing class CabopolAISummaryContext {
    private static final Integer EXCERPT_LIMIT = 20;
    public static String build(Id accountId) {
        List<Account> authorized = [SELECT Id FROM Account WHERE Id = :accountId WITH USER_MODE];
        if (authorized.isEmpty()) throw new ContextException('Account is not accessible');
        Date first = Date.today().addDays(-30), last = Date.today().addDays(30);
        Datetime firstTime = Datetime.newInstance(first, Time.newInstance(0,0,0,0));
        Datetime lastTime = Datetime.newInstance(last.addDays(1), Time.newInstance(0,0,0,0));
        Map<String,Object> binds = new Map<String,Object>{'accountId'=>accountId,'first'=>first,'last'=>last,'firstTime'=>firstTime,'lastTime'=>lastTime};
        Map<String,Object> result = new Map<String,Object>{
            'asOf'=>System.now(),
            'activityWindow'=>new Map<String,Object>{'from'=>first,'through'=>last},
            'coverage'=>'Each category contains at most 20 authorized record excerpts, with a total authorized count. Excerpts are not exhaustive. Amounts retain their record currency. A missing or inaccessible category is not evidence that no such records exist.',
            'balanceMeaning'=>'Account Open_Amount__c is the stored account-statement-derived open amount in Account.CurrencyIsoCode, net of credits on the same invoice. Invoice Valor__c is face value, not outstanding debt. Do not sum different currencies or extrapolate totals from excerpts.'
        };
        result.put('customer',category('Account','Id = :accountId','Name,Description,Owner.Name,Industry,BillingCountry,BillingCity,Tipo_Cliente__c,Setor_Atividade__c,Aplicacoes__c,Familias_Interesse__c,Solucoes_Eco__c,Numero_Cliente_PHC__c,CurrencyIsoCode,Open_Amount__c,Open_Statement_Entries__c,Oldest_Open_Due_Date__c,Payment_Status_Label__c','Name',binds));
        result.put('contacts',category('Contact','AccountId = :accountId','Name,Title,Department,Description','LastModifiedDate DESC',binds));
        result.put('openOpportunities',category('Opportunity','AccountId = :accountId AND IsClosed = false','Name,StageName,Amount,CurrencyIsoCode,CloseDate,NextStep,Description,Familias_Discutidas__c,Seguimento_Recomendado__c','CloseDate ASC',binds));
        result.put('wonOpportunities',category('Opportunity','AccountId = :accountId AND IsWon = true','Name,StageName,Amount,CurrencyIsoCode,CloseDate,Description','CloseDate DESC',binds));
        result.put('opportunityProducts',category('OpportunityLineItem','Opportunity.AccountId = :accountId AND (Opportunity.IsClosed = false OR Opportunity.IsWon = true)','Opportunity.Name,Opportunity.IsWon,Product2.Name,Product2.Family,Product2.QuantityUnitOfMeasure,Quantity,UnitPrice,TotalPrice,CurrencyIsoCode','LastModifiedDate DESC',binds));
        result.put('orders',category('Order','AccountId = :accountId','OrderNumber,Status,EffectiveDate,EndDate,TotalAmount,CurrencyIsoCode,Description','EffectiveDate DESC',binds));
        result.put('orderedProducts',category('OrderItem','Order.AccountId = :accountId','Order.OrderNumber,Order.Status,Product2.Name,Product2.Family,Product2.QuantityUnitOfMeasure,Quantity,UnitPrice,TotalPrice,CurrencyIsoCode','Order.EffectiveDate DESC',binds));
        result.put('invoices',category('Fatura__c','Cliente__c = :accountId','Name,Estado__c,Valor__c,CurrencyIsoCode,Data_Emissao__c,Data_Vencimento__c','Data_Emissao__c DESC',binds));
        result.put('statementEntries',category('Conta_Corrente__c','Cliente__c = :accountId','Name,Tipo_Movimento__c,Estado__c,Valor__c,CurrencyIsoCode,Data_Documento__c,Data_Vencimento__c','Data_Documento__c DESC',binds));
        result.put('openCases',category('Case','AccountId = :accountId AND IsClosed = false','CaseNumber,Subject,Status,Priority,Description','LastModifiedDate DESC',binds));
        result.put('contracts',category('Contract','AccountId = :accountId','ContractNumber,Status,StartDate,EndDate,Description','LastModifiedDate DESC',binds));
        result.put('tasks',category('Task','AccountId = :accountId AND ((ActivityDate >= :first AND ActivityDate <= :last) OR (ActivityDate = null AND CreatedDate >= :firstTime))','Subject,Status,Priority,ActivityDate,Description','ActivityDate ASC NULLS LAST',binds));
        result.put('events',category('Event','AccountId = :accountId AND StartDateTime < :lastTime AND EndDateTime >= :firstTime','Subject,StartDateTime,EndDateTime,Location,Description','StartDateTime DESC',binds));
        String payload=JSON.serialize(result);
        if (payload.length()>80000) throw new ContextException('Authorized context exceeds safe prompt size');
        return payload;
    }
    private static Map<String,Object> category(String objectName, String whereClause, String fields, String ordering, Map<String,Object> binds) {
        try {
            Integer total=Database.countQueryWithBinds('SELECT COUNT() FROM '+objectName+' WHERE '+whereClause,binds,AccessLevel.USER_MODE);
            List<SObject> rows=Database.queryWithBinds('SELECT '+fields+' FROM '+objectName+' WHERE '+whereClause+' ORDER BY '+ordering+' LIMIT '+EXCERPT_LIMIT,binds,AccessLevel.USER_MODE);
            List<Object> excerpts=new List<Object>();
            for (SObject row:rows) excerpts.add(clean(row.getPopulatedFieldsAsMap()));
            return new Map<String,Object>{'available'=>true,'totalAuthorizedRecords'=>total,'shown'=>rows.size(),'excerptsOnly'=>total>rows.size(),'records'=>excerpts};
        } catch (QueryException inaccessible) {
            return new Map<String,Object>{'available'=>false,'reason'=>'Some required object/field access is unavailable. Do not infer absence of records.'};
        }
    }
    private static Map<String,Object> clean(Map<String,Object> values) {
        Map<String,Object> result=new Map<String,Object>();
        for (String key:values.keySet()) {
            if (key=='Id') continue;
            Object value=values.get(key);
            if (value instanceof SObject) value=clean(((SObject)value).getPopulatedFieldsAsMap());
            else if (value instanceof String && ((String)value).length()>400) value=((String)value).substring(0,400)+' [excerpt]';
            result.put(key,value);
        }
        return result;
    }
    public class ContextException extends Exception {}
}