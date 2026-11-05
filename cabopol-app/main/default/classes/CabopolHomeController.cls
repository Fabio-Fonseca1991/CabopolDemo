public with sharing class CabopolHomeController {
    private static final Integer MAX_ROWS = 45000;
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getOverview(String currencyCode, String period) {
        if (period != 'YEAR' && period != 'ALL') {
            throw new AuraHandledException('Selecione Ano atual ou Histórico.');
        }
        List<String> currencies = new List<String>();
        for (CurrencyType currencyRecord : [SELECT IsoCode FROM CurrencyType WHERE IsActive = true ORDER BY IsoCode]) {
            currencies.add(currencyRecord.IsoCode);
        }
        if (!currencies.contains(currencyCode)) {
            throw new AuraHandledException('Selecione uma moeda ativa.');
        }
        Date startDate = Date.newInstance(Date.today().year(), 1, 1);
        Date endDate = startDate.addYears(1);
        Map<String, Object> binds = new Map<String, Object>{'currencyCode' => currencyCode, 'startDate' => startDate, 'endDate' => endDate};
        String accountFilter = 'Account.RecordType.DeveloperName = \'Cliente_Cabopol\' AND CurrencyIsoCode = :currencyCode';
        String opportunityFilter = accountFilter + (period == 'YEAR' ? ' AND CloseDate >= :startDate AND CloseDate < :endDate' : '');
        String orderFilter = accountFilter + ' AND Status != \'Draft\'' + (period == 'YEAR' ? ' AND EffectiveDate >= :startDate AND EffectiveDate < :endDate' : '');
        String lineFilter = 'Order.Account.RecordType.DeveloperName = \'Cliente_Cabopol\' AND CurrencyIsoCode = :currencyCode AND Order.Status != \'Draft\'' + (period == 'YEAR' ? ' AND Order.EffectiveDate >= :startDate AND Order.EffectiveDate < :endDate' : '');
        Integer rows = Database.countQueryWithBinds('SELECT COUNT() FROM Opportunity WHERE ' + opportunityFilter, binds, AccessLevel.USER_MODE)
            + Database.countQueryWithBinds('SELECT COUNT() FROM Order WHERE ' + orderFilter, binds, AccessLevel.USER_MODE)
            + Database.countQueryWithBinds('SELECT COUNT() FROM OrderItem WHERE ' + lineFilter, binds, AccessLevel.USER_MODE);
        if (rows > MAX_ROWS) {
            throw new AuraHandledException('O período excede 45 000 registos. Selecione Ano atual; não foram apresentados totais parciais.');
        }
        Integer wonCount = 0;
        Decimal wonValue = 0, pipeline = 0, orderValue = 0;
        Map<String, Decimal> monthly = new Map<String, Decimal>();
        Map<Id, Map<String, Object>> customers = new Map<Id, Map<String, Object>>();
        Map<Id, Map<String, Object>> products = new Map<Id, Map<String, Object>>();
        // Sum raw record currency values in Apex. SOQL SUM(currency) converts to corporate currency.
        for (SObject record : Database.queryWithBinds('SELECT Amount, IsWon, IsClosed, CloseDate FROM Opportunity WHERE ' + opportunityFilter, binds, AccessLevel.USER_MODE)) {
            Opportunity opportunity = (Opportunity)record;
            Decimal amount = opportunity.Amount == null ? 0 : opportunity.Amount;
            if (opportunity.IsWon) {
                wonCount++;
                wonValue += amount;
                String month = String.valueOf(opportunity.CloseDate).substring(0, 7);
                monthly.put(month, (monthly.containsKey(month) ? monthly.get(month) : 0) + amount);
            } else if (!opportunity.IsClosed) {
                pipeline += amount;
            }
        }
        for (SObject record : Database.queryWithBinds('SELECT AccountId, Account.Name, TotalAmount FROM Order WHERE ' + orderFilter, binds, AccessLevel.USER_MODE)) {
            Order salesOrder = (Order)record;
            Decimal amount = salesOrder.TotalAmount == null ? 0 : salesOrder.TotalAmount;
            orderValue += amount;
            if (!customers.containsKey(salesOrder.AccountId)) {
                customers.put(salesOrder.AccountId, new Map<String, Object>{'id' => salesOrder.AccountId, 'name' => salesOrder.Account.Name, 'value' => Decimal.valueOf(0)});
            }
            customers.get(salesOrder.AccountId).put('value', (Decimal)customers.get(salesOrder.AccountId).get('value') + amount);
        }
        for (SObject record : Database.queryWithBinds('SELECT Product2Id, Product2.Name, Quantity, TotalPrice FROM OrderItem WHERE ' + lineFilter, binds, AccessLevel.USER_MODE)) {
            OrderItem line = (OrderItem)record;
            if (!products.containsKey(line.Product2Id)) {
                products.put(line.Product2Id, new Map<String, Object>{'id' => line.Product2Id, 'name' => line.Product2.Name, 'quantity' => Decimal.valueOf(0), 'value' => Decimal.valueOf(0)});
            }
            Map<String, Object> product = products.get(line.Product2Id);
            product.put('quantity', (Decimal)product.get('quantity') + line.Quantity);
            product.put('value', (Decimal)product.get('value') + line.TotalPrice);
        }
        List<Map<String, Object>> months = new List<Map<String, Object>>();
        if (period == 'YEAR') {
            for (Integer month = 1; month <= 12; month++) {
                String key = String.valueOf(startDate.year()) + '-' + (month < 10 ? '0' : '') + month;
                months.add(new Map<String, Object>{'name' => key, 'value' => monthly.containsKey(key) ? monthly.get(key) : 0});
            }
        } else {
            List<String> keys = new List<String>(monthly.keySet());
            keys.sort();
            for (String key : keys) months.add(new Map<String, Object>{'name' => key, 'value' => monthly.get(key)});
        }
        return new Map<String, Object>{'currencies' => currencies, 'year' => startDate.year(), 'wonCount' => wonCount,
            'wonValue' => wonValue, 'pipelineValue' => pipeline, 'orderValue' => orderValue,
            'monthly' => months, 'customers' => customers.values(), 'products' => products.values()};
    }
}