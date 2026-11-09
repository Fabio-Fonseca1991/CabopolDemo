/**
 * Builds the CRM Analytics datasets behind the Cabopol Insights dashboard straight from the Cabopol records, and
 * uploads them with the External Data API (InsightsExternalData), so the data never leaves the org and no object
 * sync or recipe is needed. Amounts are converted to EUR, the corporate currency, at the org's currency rates.
 * Run refresh() by hand, or schedule CabopolAnalyticsRefreshJob. Only Cabopol customers and deals are included.
 */
public with sharing class CabopolAnalyticsDatasets {
    @TestVisible
    private static final String APP_NAME = 'Cabopol';
    private static final String CABOPOL_CUSTOMER = 'Cliente_Cabopol';
    private static final String CABOPOL_DEAL = 'Negocio_Cabopol';
    private static final String TRANSPORT_CODE = 'DEMO-TRANSPORT';
    @TestVisible
    private static Boolean skipUpload = false;
    private static Map<String, Decimal> ratesByCurrency;

    /**
     * One dataset: its name, label, columns and rows.
     */
    public class Dataset {
        public final String name;
        public final String label;
        final List<Column> columns = new List<Column>();
        final List<List<Object>> rows = new List<List<Object>>();

        Dataset(String name, String label) {
            this.name = name;
            this.label = label;
        }

        Dataset text(String columnName, String columnLabel) {
            columns.add(new Column(columnName, columnLabel, 'Text'));
            return this;
        }

        Dataset numeric(String columnName, String columnLabel) {
            columns.add(new Column(columnName, columnLabel, 'Numeric'));
            return this;
        }

        Dataset day(String columnName, String columnLabel) {
            columns.add(new Column(columnName, columnLabel, 'Date'));
            return this;
        }

        void add(List<Object> row) {
            rows.add(row);
        }

        /**
         * @return The rows as CSV, with a header line.
         */
        public String toCsv() {
            List<String> lines = new List<String>();
            List<String> header = new List<String>();
            for (Column col : columns) {
                header.add(col.name);
            }
            lines.add(String.join(header, ','));
            for (List<Object> row : rows) {
                List<String> cells = new List<String>();
                for (Integer i = 0; i < columns.size(); i++) {
                    cells.add(columns[i].format(row[i]));
                }
                lines.add(String.join(cells, ','));
            }
            return String.join(lines, '\n') + '\n';
        }

        /**
         * @return The External Data API metadata describing the CSV.
         */
        public String toMetadataJson() {
            List<Object> fields = new List<Object>();
            for (Column col : columns) {
                fields.add(col.describe(name));
            }
            return JSON.serialize(new Map<String, Object>{
                'fileFormat' => new Map<String, Object>{ 'charsetName' => 'UTF-8', 'fieldsDelimitedBy' => ',', 'fieldsEnclosedBy' => '"', 'linesTerminatedBy' => '\n', 'numberOfLinesToIgnore' => 1 },
                'objects' => new List<Object>{ new Map<String, Object>{ 'connector' => 'CSV', 'fullyQualifiedName' => name, 'label' => label, 'name' => name, 'fields' => fields } }
            });
        }

        /**
         * @return How many rows the dataset has.
         */
        public Integer size() {
            return rows.size();
        }
    }

    private class Column {
        final String name;
        final String label;
        final String type;

        Column(String name, String label, String type) {
            this.name = name;
            this.label = label;
            this.type = type;
        }

        String format(Object value) {
            if (value == null) {
                return type == 'Numeric' ? '0' : '';
            }
            if (type == 'Numeric') {
                Decimal amount = value instanceof Integer ? Decimal.valueOf((Integer) value) : (Decimal) value;
                return String.valueOf(amount.setScale(2, System.RoundingMode.HALF_UP));
            }
            if (type == 'Date') {
                return value instanceof Datetime ? ((Datetime) value).formatGmt('yyyy-MM-dd') : Datetime.newInstanceGmt((Date) value, Time.newInstance(0, 0, 0, 0)).formatGmt('yyyy-MM-dd');
            }
            return '"' + String.valueOf(value).replace('"', '""').replace('\n', ' ').replace('\r', ' ') + '"';
        }

        Map<String, Object> describe(String datasetName) {
            Map<String, Object> field = new Map<String, Object>{ 'fullyQualifiedName' => datasetName + '.' + name, 'name' => name, 'label' => label, 'type' => type };
            if (type == 'Numeric') {
                field.put('precision', 18);
                field.put('scale', 2);
                field.put('defaultValue', '0');
            } else if (type == 'Date') {
                field.put('format', 'yyyy-MM-dd');
            }
            return field;
        }
    }

    /**
     * Rebuilds and uploads every Cabopol dataset.
     *
     * @return Rows per dataset, for whoever ran it.
     */
    public static Map<String, Integer> refresh() {
        Map<String, Integer> rowsByDataset = new Map<String, Integer>();
        List<Dataset> datasets = buildAll();
        for (Dataset data : datasets) {
            rowsByDataset.put(data.name, data.size());
        }
        if (!skipUpload) {
            upload(datasets);
        }
        return rowsByDataset;
    }

    /**
     * @return All Cabopol datasets, built from the records.
     */
    public static List<Dataset> buildAll() {
        return new List<Dataset>{ buildDeals(), buildSalesLines(), buildOrders(), buildContractLines(), buildInvoices(), buildStatement(), buildQuotes() };
    }

    private static Dataset buildDeals() {
        Dataset data = new Dataset('Cabopol_Deals', 'Cabopol Deals')
            .text('Deal', 'Opportunity').text('Customer', 'Customer').text('Country', 'Country').text('Currency', 'Currency')
            .text('Stage', 'Stage').text('Outcome', 'Outcome').day('CloseDate', 'Close Date').numeric('AmountEUR', 'Amount (EUR)')
            .numeric('Probability', 'Probability').text('HasContract', 'Supply Contract').text('Transportation', 'Transportation Needed')
            .numeric('WonCount', 'Won (1/0)').numeric('ClosedCount', 'Closed (1/0)').numeric('WeightedEUR', 'Weighted Amount (EUR)');
        for (Opportunity deal : [
            SELECT Name, Account.Name, Account.BillingCountry, CurrencyIsoCode, StageName, IsClosed, IsWon, CloseDate, Amount, Probability, ContractId, Quote_Transportation_Needed__c
            FROM Opportunity WHERE RecordType.DeveloperName = :CABOPOL_DEAL WITH SYSTEM_MODE
        ]) {
            data.add(new List<Object>{ deal.Name, deal.Account?.Name, deal.Account?.BillingCountry, deal.CurrencyIsoCode, deal.StageName,
                deal.IsWon ? 'Won' : (deal.IsClosed ? 'Lost' : 'Open'), deal.CloseDate, toEur(deal.Amount, deal.CurrencyIsoCode), deal.Probability,
                deal.ContractId == null ? 'No' : 'Yes', deal.Quote_Transportation_Needed__c ?? 'Not answered',
                deal.IsWon ? 1 : 0, deal.IsClosed ? 1 : 0, deal.IsClosed ? 0 : toEur(deal.Amount, deal.CurrencyIsoCode) * (deal.Probability ?? 0) / 100 });
        }
        return data;
    }

    private static Dataset buildSalesLines() {
        Dataset data = new Dataset('Cabopol_Sales_Lines', 'Cabopol Won Sales by Product')
            .text('Customer', 'Customer').text('Country', 'Country').text('Product', 'Product').text('Family', 'Product Family')
            .day('CloseDate', 'Close Date').numeric('Tons', 'Tons').numeric('AmountEUR', 'Amount (EUR)');
        for (OpportunityLineItem line : [
            SELECT Opportunity.Account.Name, Opportunity.Account.BillingCountry, Opportunity.CloseDate, Opportunity.CurrencyIsoCode, Product2.Name, Product2.Family, Product2.QuantityUnitOfMeasure, Quantity, TotalPrice
            FROM OpportunityLineItem
            WHERE Opportunity.RecordType.DeveloperName = :CABOPOL_DEAL AND Opportunity.IsWon = true AND Product2.ProductCode != :TRANSPORT_CODE
            WITH SYSTEM_MODE
        ]) {
            data.add(new List<Object>{ line.Opportunity.Account?.Name, line.Opportunity.Account?.BillingCountry, line.Product2.Name, line.Product2.Family ?? 'Other',
                line.Opportunity.CloseDate, tonsOf(line.Quantity, line.Product2.QuantityUnitOfMeasure), toEur(line.TotalPrice, line.Opportunity.CurrencyIsoCode) });
        }
        return data;
    }

    private static Dataset buildOrders() {
        Dataset data = new Dataset('Cabopol_Orders', 'Cabopol Orders')
            .text('OrderNumber', 'Order').text('Customer', 'Customer').text('Country', 'Country').text('Status', 'Status').text('Open', 'Open')
            .text('Source', 'Order Source').text('Contract', 'Against Contract').day('OrderDate', 'Order Date').day('ShippedDate', 'Shipped Date')
            .day('DeliveredDate', 'Delivered Date').numeric('Tons', 'Tons').numeric('AmountEUR', 'Amount (EUR)').numeric('OpenCount', 'Open (1/0)');
        for (Order placed : [
            SELECT OrderNumber, Account.Name, Account.BillingCountry, toLabel(Status), Order_Source__c, ContractId, OpportunityId, EffectiveDate, Shipped_Date__c, Delivered_Date__c, TotalAmount, CurrencyIsoCode,
                (SELECT Quantity, Product2.QuantityUnitOfMeasure, Product2.ProductCode FROM OrderItems)
            FROM Order WHERE Account.RecordType.DeveloperName = :CABOPOL_CUSTOMER WITH SYSTEM_MODE
        ]) {
            Decimal tons = 0;
            for (OrderItem item : placed.OrderItems) {
                if (item.Product2.ProductCode != TRANSPORT_CODE) {
                    tons += tonsOf(item.Quantity, item.Product2.QuantityUnitOfMeasure);
                }
            }
            data.add(new List<Object>{ placed.OrderNumber, placed.Account?.Name, placed.Account?.BillingCountry, placed.Status, placed.Status == 'Delivered' ? 'No' : 'Yes',
                placed.Order_Source__c ?? 'Not set', placed.ContractId != null ? 'Yes' : (placed.OpportunityId != null ? 'Outside the contract or no contract' : 'No deal'),
                placed.EffectiveDate, placed.Shipped_Date__c, placed.Delivered_Date__c, tons, toEur(placed.TotalAmount, placed.CurrencyIsoCode), placed.Status == 'Delivered' ? 0 : 1 });
        }
        return data;
    }

    private static Dataset buildContractLines() {
        Dataset data = new Dataset('Cabopol_Contract_Lines', 'Cabopol Contract Lines')
            .text('Contract', 'Contract').text('Customer', 'Customer').text('ContractStatus', 'Contract Status').text('Material', 'Material')
            .numeric('Contracted', 'Contracted (t)').numeric('Ordered', 'Ordered (t)').numeric('Shipped', 'Shipped (t)').numeric('Delivered', 'Delivered (t)')
            .numeric('ToShip', 'To Ship (t)').numeric('Over', 'Over Contract (t)');
        for (Contract_Line__c line : [
            SELECT Contract__r.ContractNumber, Contract__r.Account.Name, toLabel(Contract__r.Status), Product__r.Name, Contracted_Tons__c, Ordered_Tons__c, Shipped_Tons__c, Delivered_Tons__c
            FROM Contract_Line__c WHERE Contract__r.Account.RecordType.DeveloperName = :CABOPOL_CUSTOMER WITH SYSTEM_MODE
        ]) {
            Decimal contracted = line.Contracted_Tons__c ?? 0;
            Decimal ordered = line.Ordered_Tons__c ?? 0;
            Decimal shipped = line.Shipped_Tons__c ?? 0;
            data.add(new List<Object>{ line.Contract__r.ContractNumber, line.Contract__r.Account?.Name, line.Contract__r.Status, line.Product__r?.Name,
                contracted, ordered, shipped, line.Delivered_Tons__c ?? 0, Math.max(0, contracted - shipped), Math.max(0, ordered - contracted) });
        }
        return data;
    }

    private static Dataset buildInvoices() {
        Dataset data = new Dataset('Cabopol_Invoices', 'Cabopol Invoices')
            .text('Invoice', 'Invoice').text('Customer', 'Customer').text('Country', 'Country').text('Status', 'Status')
            .day('IssueDate', 'Issue Date').day('DueDate', 'Due Date').numeric('AmountEUR', 'Amount (EUR)');
        for (Fatura__c invoice : [
            SELECT Name, Cliente__r.Name, Cliente__r.BillingCountry, toLabel(Estado__c), Data_Emissao__c, Data_Vencimento__c, Valor__c, CurrencyIsoCode
            FROM Fatura__c WHERE Cliente__r.RecordType.DeveloperName = :CABOPOL_CUSTOMER WITH SYSTEM_MODE
        ]) {
            data.add(new List<Object>{ invoice.Name, invoice.Cliente__r?.Name, invoice.Cliente__r?.BillingCountry, invoice.Estado__c, invoice.Data_Emissao__c,
                invoice.Data_Vencimento__c, toEur(invoice.Valor__c, invoice.CurrencyIsoCode) });
        }
        return data;
    }

    private static Dataset buildStatement() {
        Dataset data = new Dataset('Cabopol_Statement', 'Cabopol Account Statement')
            .text('Customer', 'Customer').text('Country', 'Country').text('PaymentStatus', 'Payment Status').text('EntryType', 'Entry Type')
            .text('Status', 'Status').text('Overdue', 'Overdue').day('DueDate', 'Due Date').numeric('DaysOverdue', 'Days Overdue').numeric('AmountEUR', 'Amount (EUR)')
            .numeric('OpenEUR', 'Open Debit (EUR)').numeric('OverdueEUR', 'Overdue (EUR)');
        Date today = Date.today();
        for (Conta_Corrente__c entry : [
            SELECT Cliente__r.Name, Cliente__r.BillingCountry, Cliente__r.Payment_Status_Label__c, Tipo_Movimento__c, Estado__c, Data_Vencimento__c, Valor__c, CurrencyIsoCode
            FROM Conta_Corrente__c WHERE Cliente__r.RecordType.DeveloperName = :CABOPOL_CUSTOMER WITH SYSTEM_MODE
        ]) {
            // The picklist API values stay Portuguese; the dataset uses the English labels.
            Boolean open = entry.Estado__c == 'Em Aberto';
            Boolean overdue = open && entry.Tipo_Movimento__c == 'Debito' && entry.Data_Vencimento__c != null && entry.Data_Vencimento__c < today;
            data.add(new List<Object>{ entry.Cliente__r?.Name, entry.Cliente__r?.BillingCountry, entry.Cliente__r?.Payment_Status_Label__c,
                entry.Tipo_Movimento__c == 'Debito' ? 'Debit' : 'Credit', open ? 'Open' : 'Settled', overdue ? 'Yes' : 'No', entry.Data_Vencimento__c,
                overdue ? Decimal.valueOf(entry.Data_Vencimento__c.daysBetween(today)) : 0, toEur(entry.Valor__c, entry.CurrencyIsoCode),
                open && entry.Tipo_Movimento__c == 'Debito' ? toEur(entry.Valor__c, entry.CurrencyIsoCode) : 0, overdue ? toEur(entry.Valor__c, entry.CurrencyIsoCode) : 0 });
        }
        return data;
    }

    private static Dataset buildQuotes() {
        Dataset data = new Dataset('Cabopol_Quotes', 'Cabopol Quotes')
            .text('Quote', 'Quote').text('Customer', 'Customer').text('Country', 'Country').text('Status', 'Status').text('OrderType', 'Order Type')
            .text('Transportation', 'Transportation Needed').text('Approval', 'Approval').text('Converted', 'Converted').day('CreatedDate', 'Created Date')
            .numeric('TotalEUR', 'Total (EUR)').numeric('NeedsApprovalCount', 'Approval Required (1/0)').numeric('ConvertedCount', 'Converted (1/0)');
        for (Quote quoted : [
            SELECT Name, Opportunity.Account.Name, Opportunity.Account.BillingCountry, toLabel(Status), Order_Type__c, Transportation_Needed__c, Approval_Status__c, Converted__c, CreatedDate, Total_EUR__c
            FROM Quote WHERE Opportunity.RecordType.DeveloperName = :CABOPOL_DEAL WITH SYSTEM_MODE
        ]) {
            data.add(new List<Object>{ quoted.Name, quoted.Opportunity.Account?.Name, quoted.Opportunity.Account?.BillingCountry, quoted.Status, quoted.Order_Type__c ?? 'One-off order',
                quoted.Transportation_Needed__c ?? 'Not answered', quoted.Approval_Status__c, quoted.Converted__c ? 'Yes' : 'No', quoted.CreatedDate, quoted.Total_EUR__c,
                quoted.Approval_Status__c == 'Required' ? 1 : 0, quoted.Converted__c ? 1 : 0 });
        }
        return data;
    }

    // One InsightsExternalData job per dataset: the header with the metadata, one part with the CSV, then Process.
    private static void upload(List<Dataset> datasets) {
        List<InsightsExternalData> jobs = new List<InsightsExternalData>();
        for (Dataset data : datasets) {
            jobs.add(new InsightsExternalData(Format = 'Csv', EdgemartAlias = data.name, EdgemartLabel = data.label, EdgemartContainer = APP_NAME,
                Operation = 'Overwrite', Action = 'None', MetadataJson = Blob.valueOf(data.toMetadataJson())));
        }
        Database.insert(jobs, AccessLevel.SYSTEM_MODE);
        List<InsightsExternalDataPart> parts = new List<InsightsExternalDataPart>();
        for (Integer i = 0; i < datasets.size(); i++) {
            parts.add(new InsightsExternalDataPart(InsightsExternalDataId = jobs[i].Id, PartNumber = 1, DataFile = Blob.valueOf(datasets[i].toCsv())));
        }
        Database.insert(parts, AccessLevel.SYSTEM_MODE);
        for (InsightsExternalData job : jobs) {
            job.Action = 'Process';
        }
        Database.update(jobs, AccessLevel.SYSTEM_MODE);
    }

    private static Decimal tonsOf(Decimal quantity, String unit) {
        return unit == 'kg' ? (quantity ?? 0) / 1000 : 0;
    }

    @TestVisible
    private static Decimal toEur(Decimal amount, String currencyCode) {
        if (amount == null) {
            return 0;
        }
        if (ratesByCurrency == null) {
            ratesByCurrency = new Map<String, Decimal>();
            for (CurrencyType rate : [SELECT IsoCode, ConversionRate FROM CurrencyType WHERE IsActive = true WITH SYSTEM_MODE]) {
                ratesByCurrency.put(rate.IsoCode, rate.ConversionRate);
            }
        }
        return amount / (ratesByCurrency.get(currencyCode) ?? 1);
    }
}
