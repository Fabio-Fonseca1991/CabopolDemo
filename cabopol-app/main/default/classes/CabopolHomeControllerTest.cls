@IsTest
private class CabopolHomeControllerTest {
    @TestSetup
    static void seed() {
        Id cabopolType = [SELECT Id FROM RecordType WHERE SObjectType = 'Account' AND DeveloperName = 'Cliente_Cabopol' LIMIT 1].Id;
        Account customer = new Account(Name = 'Home test Cabopol', RecordTypeId = cabopolType, CurrencyIsoCode = 'EUR');
        Account other = new Account(Name = 'Home test unrelated', CurrencyIsoCode = 'EUR');
        insert new List<Account>{customer, other};
        Date today = Date.today();
        insert new List<Opportunity>{
            new Opportunity(Name='Home EUR won', AccountId=customer.Id, StageName='Closed Won', Amount=100, CloseDate=today, CurrencyIsoCode='EUR'),
            new Opportunity(Name='Home EUR previous', AccountId=customer.Id, StageName='Closed Won', Amount=40, CloseDate=Date.newInstance(today.year()-1,6,1), CurrencyIsoCode='EUR'),
            new Opportunity(Name='Home USD won', AccountId=customer.Id, StageName='Closed Won', Amount=300, CloseDate=today, CurrencyIsoCode='USD'),
            new Opportunity(Name='Home unrelated', AccountId=other.Id, StageName='Closed Won', Amount=999, CloseDate=today, CurrencyIsoCode='EUR'),
            new Opportunity(Name='Home EUR pipeline', AccountId=customer.Id, StageName='Qualification', Amount=250, CloseDate=today, CurrencyIsoCode='EUR')
        };
        Id bookId = Test.getStandardPricebookId();
        Product2 product = new Product2(Name='Home test product', IsActive=true);
        insert product;
        PricebookEntry entry = new PricebookEntry(Pricebook2Id=bookId, Product2Id=product.Id, CurrencyIsoCode='EUR', UnitPrice=25, IsActive=true);
        insert entry;
        List<Order> orders = new List<Order>{
            new Order(AccountId=customer.Id, EffectiveDate=today, Status='Draft', Pricebook2Id=bookId, CurrencyIsoCode='EUR', Order_Source__c='Integration'),
            new Order(AccountId=customer.Id, EffectiveDate=today, Status='Draft', Pricebook2Id=bookId, CurrencyIsoCode='EUR', Order_Source__c='Integration'),
            new Order(AccountId=other.Id, EffectiveDate=today, Status='Draft', Pricebook2Id=bookId, CurrencyIsoCode='EUR', Order_Source__c='Integration')
        };
        insert orders;
        List<OrderItem> lines = new List<OrderItem>();
        for (Order salesOrder : orders) lines.add(new OrderItem(OrderId=salesOrder.Id, PricebookEntryId=entry.Id, Quantity=2, UnitPrice=25));
        insert lines;
        orders[0].Status='Activated'; orders[2].Status='Activated';
        update new List<Order>{orders[0],orders[2]};
    }
    @IsTest
    static void currentYearNativeCurrencyAndScope() {
        Test.startTest();
        Map<String,Object> data = CabopolHomeController.getOverview('EUR','YEAR');
        Test.stopTest();
        Assert.areEqual(1,data.get('wonCount'));
        Assert.areEqual(Decimal.valueOf(100),data.get('wonValue'),'Must sum native EUR; not corporate USD');
        Assert.areEqual(Decimal.valueOf(250),data.get('pipelineValue'));
        Assert.areEqual(Decimal.valueOf(50),data.get('orderValue'),'Exclude draft and unrelated customer orders');
        Assert.areEqual(12,((List<Map<String,Object>>)data.get('monthly')).size());
        List<Map<String,Object>> customers=(List<Map<String,Object>>)data.get('customers');
        List<Map<String,Object>> products=(List<Map<String,Object>>)data.get('products');
        Assert.areEqual(1,customers.size());
        Assert.areEqual(1,products.size());
        Assert.areEqual(Decimal.valueOf(2),products[0].get('quantity'));
        Assert.areEqual(Decimal.valueOf(50),products[0].get('value'));
    }
    @IsTest
    static void historyAndCurrencyIsolation() {
        Test.startTest();
        Map<String,Object> history=CabopolHomeController.getOverview('EUR','ALL');
        Map<String,Object> dollars=CabopolHomeController.getOverview('USD','YEAR');
        Test.stopTest();
        Assert.areEqual(2,history.get('wonCount'));
        Assert.areEqual(Decimal.valueOf(140),history.get('wonValue'));
        Assert.areEqual(1,dollars.get('wonCount'));
        Assert.areEqual(Decimal.valueOf(300),dollars.get('wonValue'));
        Assert.areEqual(0,((List<Map<String,Object>>)dollars.get('customers')).size());
    }
    @IsTest
    static void newCustomerIsIncludedAutomatically() {
        Account customer=new Account(Name='New Cabopol customer',RecordTypeId=[SELECT Id FROM RecordType WHERE SObjectType='Account' AND DeveloperName='Cliente_Cabopol' LIMIT 1].Id,CurrencyIsoCode='EUR');
        insert customer;
        insert new Opportunity(Name='New customer won',AccountId=customer.Id,StageName='Closed Won',Amount=75,CloseDate=Date.today(),CurrencyIsoCode='EUR');
        Assert.areEqual(Decimal.valueOf(175),CabopolHomeController.getOverview('EUR','YEAR').get('wonValue'));
    }
    @IsTest
    static void invalidFiltersAreRejected() {
        try { CabopolHomeController.getOverview('BAD','YEAR'); Assert.fail('Invalid currency accepted'); } catch(AuraHandledException expected) { }
        try { CabopolHomeController.getOverview('EUR','BAD'); Assert.fail('Invalid period accepted'); } catch(AuraHandledException expected) { }
    }
}