@IsTest
private class CabopolAISummaryTest {
    @TestSetup static void seed() {
        CabopolAISummaryService.testEnabled=false;
        insert new List<Account>{
            new Account(Name='AI test customer A',RecordTypeId=CabopolAISummaryService.customerType(),CurrencyIsoCode='EUR',analyticsdemo_batch_id__c='AI-summary-test'),
            new Account(Name='AI test customer B',RecordTypeId=CabopolAISummaryService.customerType(),CurrencyIsoCode='EUR',analyticsdemo_batch_id__c='AI-summary-test'),
            new Account(Name='AI test out of scope',CurrencyIsoCode='EUR',analyticsdemo_batch_id__c='AI-summary-test')
        };
    }
    private static Map<String,Account> customers() {
        Map<String,Account> result=new Map<String,Account>();
        for (Account a:[SELECT Id,Name,AI_Summary_Status__c,AI_Summary_Refresh_Requested_At__c,AI_Summary_Last_Updated__c,AI_Account_Summary__c FROM Account]) result.put(a.Name,a);
        return result;
    }
    private static void enable() {
        CabopolAISummaryService.testEnabled=true;
        CabopolAISummaryService.suppressEnqueue=true;
        CabopolAISummaryJob.suppressChaining=true;
    }
    @IsTest static void scopeNoBackfillAndOutputDoesNotRecurse() {
        Map<String,Account> data=customers();enable();
        Account a=data.get('AI test customer A'), b=data.get('AI test out of scope');
        Assert.isNull(a.AI_Summary_Status__c,'Enabling alone must not backfill');
        update new List<Account>{new Account(Id=a.Id,Description='Relevant context changed'),new Account(Id=b.Id,Description='Out of scope')};
        a=[SELECT AI_Summary_Status__c,AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id=:a.Id];
        Assert.areEqual('Pending',a.AI_Summary_Status__c);
        Datetime stamp=a.AI_Summary_Refresh_Requested_At__c;
        update new Account(Id=a.Id,AI_Account_Summary__c='Existing generated paragraph.',AI_Summary_Status__c='Updated',AI_Summary_Last_Updated__c=System.now());
        a=[SELECT AI_Summary_Status__c,AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id=:a.Id];
        Assert.areEqual(stamp,a.AI_Summary_Refresh_Requested_At__c,'Generated fields must not request another generation');
        Assert.areEqual('Updated',a.AI_Summary_Status__c);
        Assert.isNull([SELECT AI_Summary_Status__c FROM Account WHERE Id=:b.Id].AI_Summary_Status__c);
    }
    @IsTest static void contactReparentDeleteRestoreAndBulk() {
        Map<String,Account> data=customers();Account a=data.get('AI test customer A'),b=data.get('AI test customer B');
        enable();
        List<Contact> people=new List<Contact>();
        for(Integer i=0;i<200;i++)people.add(new Contact(LastName='Stakeholder '+i,AccountId=a.Id));
        insert people;
        Assert.areEqual('Pending',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:a.Id].AI_Summary_Status__c);
        update new Account(Id=a.Id,AI_Summary_Status__c='Updated');
        people[0].AccountId=b.Id;update people[0];
        Assert.areEqual(2,[SELECT COUNT() FROM Account WHERE Id IN :new Set<Id>{a.Id,b.Id} AND AI_Summary_Status__c='Pending']);
        Datetime beforeDelete=[SELECT AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id=:b.Id].AI_Summary_Refresh_Requested_At__c;
        delete people[0];
        Datetime afterDelete=[SELECT AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id=:b.Id].AI_Summary_Refresh_Requested_At__c;
        Assert.isTrue(afterDelete>=beforeDelete);
        Assert.areEqual('Pending',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:b.Id].AI_Summary_Status__c);
        update new Account(Id=b.Id,AI_Summary_Status__c='Updated');
        undelete people[0];
        Assert.areEqual('Pending',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:b.Id].AI_Summary_Status__c,'Restoring a contact must request a new summary');
    }
    @IsTest static void opportunityActivityAndAuthorizedDateWindow() {
        Account a=customers().get('AI test customer A');enable();
        Opportunity deal=new Opportunity(Name='AI test open deal',AccountId=a.Id,StageName='Qualification',CloseDate=Date.today().addDays(10),Amount=250,CurrencyIsoCode='EUR');insert deal;
        insert new List<Task>{
            new Task(WhatId=deal.Id,Subject='Recent opportunity task',ActivityDate=Date.today().addDays(-5),Status='Not Started',Priority='Normal'),
            new Task(WhatId=a.Id,Subject='Upcoming account task',ActivityDate=Date.today().addDays(20),Status='Not Started',Priority='Normal'),
            new Task(WhatId=a.Id,Subject='Outside requested window',ActivityDate=Date.today().addDays(40),Status='Not Started',Priority='Normal')
        };
        insert new Event(WhatId=deal.Id,Subject='Upcoming opportunity meeting',StartDateTime=System.now().addDays(3),EndDateTime=System.now().addDays(3).addHours(1));
        String payload=CabopolAISummaryContext.build(a.Id);
        Map<String,Object> grounding=(Map<String,Object>)JSON.deserializeUntyped(payload);
        Assert.areEqual(2,((Map<String,Object>)grounding.get('tasks')).get('totalAuthorizedRecords'));
        Assert.areEqual(1,((Map<String,Object>)grounding.get('events')).get('totalAuthorizedRecords'));
        Assert.areEqual(1,((Map<String,Object>)grounding.get('openOpportunities')).get('totalAuthorizedRecords'));
        Assert.isFalse(payload.contains('Outside requested window'));
        Assert.isFalse(payload.contains('AI test customer B'));
    }
    @IsTest static void successFailureAndStaleResults() {
        Account a=customers().get('AI test customer A');enable();
        CabopolAISummaryService.request(new Set<Id>{a.Id});
        Datetime token=[SELECT AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id=:a.Id].AI_Summary_Refresh_Requested_At__c;
        update new Account(Id=a.Id,AI_Summary_Status__c='Processing');
        CabopolAISummaryJob.testResponse='A short factual English customer overview.\n\nReview the recorded open opportunity as the suggested next step.';
        CabopolAISummaryJob.runGeneration(a.Id,token);
        a=[SELECT AI_Summary_Status__c,AI_Account_Summary__c,AI_Summary_Last_Updated__c FROM Account WHERE Id=:a.Id];
        Assert.areEqual('Updated',a.AI_Summary_Status__c);Assert.isNotNull(a.AI_Summary_Last_Updated__c);
        String lastGood=a.AI_Account_Summary__c;Datetime lastSuccess=a.AI_Summary_Last_Updated__c;
        CabopolAISummaryService.request(new Set<Id>{a.Id});
        Datetime newToken=[SELECT AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id=:a.Id].AI_Summary_Refresh_Requested_At__c;
        CabopolAISummaryJob.runGeneration(a.Id,token);
        Assert.areEqual('Pending',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:a.Id].AI_Summary_Status__c,'Stale jobs must not overwrite the newer request');
        CabopolAISummaryJob.testFailure=true;
        update new Account(Id=a.Id,AI_Summary_Status__c='Processing');
        CabopolAISummaryJob.runGeneration(a.Id,newToken);
        a=[SELECT AI_Summary_Status__c,AI_Account_Summary__c,AI_Summary_Last_Updated__c FROM Account WHERE Id=:a.Id];
        Assert.areEqual('Error',a.AI_Summary_Status__c);Assert.areEqual(lastGood,a.AI_Account_Summary__c);Assert.areEqual(lastSuccess,a.AI_Summary_Last_Updated__c);
    }
    @IsTest static void paragraphAndLengthContract() {
        Assert.areEqual('One paragraph.',CabopolAISummaryJob.validateOutput(' One paragraph. '));
        Assert.areEqual('One.\n\nTwo.',CabopolAISummaryJob.validateOutput('One.\r\n\r\nTwo.'));
        for(String invalid:new List<String>{'', 'One.\n\nTwo.\n\nThree.', '- List item', 'word '.repeat(181)}) {
            Boolean rejected=false;
            try { CabopolAISummaryJob.validateOutput(invalid); } catch(CabopolAISummaryJob.SummaryException expected) { rejected=true; }
            Assert.isTrue(rejected,'Invalid long/list response must not be stored');
        }
    }
    @IsTest static void allBusinessSourceRelationships() {
        Account a=customers().get('AI test customer A');enable();
        Product2 product=new Product2(Name='AI test polymer',Family=null,IsActive=true);insert product;
        Id book=Test.getStandardPricebookId();
        PricebookEntry price=new PricebookEntry(Pricebook2Id=book,Product2Id=product.Id,UnitPrice=10,IsActive=true,CurrencyIsoCode='EUR');insert price;
        Opportunity deal=new Opportunity(Name='AI line test deal',AccountId=a.Id,StageName='Qualification',CloseDate=Date.today(),Pricebook2Id=book,CurrencyIsoCode='EUR');insert deal;
        OpportunityLineItem opportunityLine=new OpportunityLineItem(OpportunityId=deal.Id,PricebookEntryId=price.Id,Quantity=10,UnitPrice=10);insert opportunityLine;
        Contract agreement=new Contract(AccountId=a.Id,Status='Draft',StartDate=Date.today(),ContractTerm=12);insert agreement;
        Order purchase=new Order(AccountId=a.Id,ContractId=agreement.Id,Status='Draft',EffectiveDate=Date.today(),Pricebook2Id=book,CurrencyIsoCode='EUR',Order_Source__c='Integration');insert purchase;
        OrderItem line=new OrderItem(OrderId=purchase.Id,PricebookEntryId=price.Id,Quantity=5,UnitPrice=10);insert line;
        Fatura__c invoice=new Fatura__c(Cliente__c=a.Id,Encomenda__c=purchase.Id,Valor__c=50,Data_Emissao__c=Date.today(),Data_Vencimento__c=Date.today().addDays(10),CurrencyIsoCode='EUR');insert invoice;
        Conta_Corrente__c entry=new Conta_Corrente__c(Cliente__c=a.Id,Fatura__c=invoice.Id,Tipo_Movimento__c='Debito',Estado__c='Em Aberto',Valor__c=50,Data_Documento__c=Date.today(),Data_Vencimento__c=Date.today().addDays(10),CurrencyIsoCode='EUR');insert entry;
        insert new Case(AccountId=a.Id,Subject='AI test open service issue',Status='New',Origin='Phone');
        product.Description='Updated recorded product context';update product;
        String payload=CabopolAISummaryContext.build(a.Id);
        Map<String,Object> grounding=(Map<String,Object>)JSON.deserializeUntyped(payload);
        Assert.areEqual(1,((Map<String,Object>)grounding.get('orders')).get('totalAuthorizedRecords'));
        Assert.areEqual(1,((Map<String,Object>)grounding.get('invoices')).get('totalAuthorizedRecords'));
        Assert.areEqual(1,((Map<String,Object>)grounding.get('contracts')).get('totalAuthorizedRecords'));
        Assert.areEqual('Pending',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:a.Id].AI_Summary_Status__c);
    }
    @IsTest static void disabledAndQueueClaim() {
        Account a=customers().get('AI test customer A');
        CabopolAISummaryService.testEnabled=false;
        update new Account(Id=a.Id,Description='While disabled');
        Assert.isNull([SELECT AI_Summary_Status__c FROM Account WHERE Id=:a.Id].AI_Summary_Status__c);
        enable();CabopolAISummaryService.request(new Set<Id>{a.Id});
        new CabopolAISummaryJob(new List<Id>{a.Id}).execute(null);
        Assert.areEqual('Processing',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:a.Id].AI_Summary_Status__c);
        Datetime token=[SELECT AI_Summary_Refresh_Requested_At__c FROM Account WHERE Id=:a.Id].AI_Summary_Refresh_Requested_At__c;
        CabopolAISummaryJob.recover(a.Id,token,new List<Id>());
        Assert.areEqual('Error',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:a.Id].AI_Summary_Status__c,'Unhandled job failures must clear Processing');
        CabopolAISummaryService.request(new Set<Id>{a.Id});
        CabopolAISummaryJob.recover(a.Id,token,new List<Id>());
        Assert.areEqual('Pending',[SELECT AI_Summary_Status__c FROM Account WHERE Id=:a.Id].AI_Summary_Status__c,'Old failure must not overwrite a newer request');
        Test.startTest();CabopolAISummaryJob.enqueue(new List<Id>{customers().get('AI test customer B').Id},0);Test.stopTest();
    }
}