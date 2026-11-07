/**
 * Prepares a quote for the Cabopol quote PDF: header details, customer, lines and totals,
 * with numbers already formatted, so the Visualforce page only lays them out.
 * Numbers use a space between thousands and a comma for decimals, as in Portugal, Serbia and Morocco.
 */
public with sharing class CabopolQuotePdfController {

    /** The quote, with its account, contact and opportunity owner. */
    public Quote record { get; private set; }
    /** One row per quote line, in line order. */
    public List<Line> lines { get; private set; }
    /** The customer's address, one line per element. */
    public List<String> customerAddress { get; private set; }
    /** Today's date, as printed on the document. */
    public String issueDate { get; private set; }
    /** The expiry date, or blank. */
    public String validUntil { get; private set; }
    /** The sum of the lines. */
    public String subtotal { get; private set; }
    /** The quote discount as a percentage, or blank when there is none. */
    public String discountPercent { get; private set; }
    /** The quote discount as an amount, or blank when there is none. */
    public String discountAmount { get; private set; }
    /** The tax, or blank when there is none. */
    public String tax { get; private set; }
    /** The amount due. */
    public String total { get; private set; }
    /** The customer's payment terms, or blank. */
    public String paymentTerms { get; private set; }
    /** Whether transportation is included, in words. */
    public String transportation { get; private set; }

    /**
     * @param controller The standard controller of the quote being printed.
     */
    public CabopolQuotePdfController(ApexPages.StandardController controller) {
        Id quoteId = controller.getId();
        record = [
            SELECT Id, Name, QuoteNumber, CurrencyIsoCode, ExpirationDate, Description, Subtotal, Discount, TotalPrice, Tax, GrandTotal,
                Transportation_Needed__c, BillingName, BillingStreet, BillingPostalCode, BillingCity, BillingCountry,
                Account.Name, Account.NIF__c, toLabel(Account.Condicoes_Pagamento__c), Account.BillingStreet, Account.BillingPostalCode, Account.BillingCity, Account.BillingCountry,
                Contact.Name, Contact.Title, Contact.Email, Contact.Phone, Opportunity.Name, Opportunity.Owner.Name, Opportunity.Owner.Email, Opportunity.Owner.Phone,
                (SELECT Product2.Name, Product2.Family, Product2.QuantityUnitOfMeasure, Quantity, UnitPrice, Discount, TotalPrice, Description FROM QuoteLineItems ORDER BY SortOrder, LineNumber)
            FROM Quote
            WHERE Id = :quoteId
            WITH USER_MODE
        ];
        buildLines();
        buildTotals();
        customerAddress = buildAddress();
        issueDate = formatDate(Date.today());
        validUntil = formatDate(record.ExpirationDate);
        paymentTerms = record.Account?.Condicoes_Pagamento__c;
        transportation = record.Transportation_Needed__c == 'Yes' ? 'Included, as the Transportation line' : 'Not included';
    }

    /**
     * @param value A number.
     * @param scale Decimal places.
     * @return The number with a space between thousands and a comma for decimals, or blank when null.
     */
    public static String formatNumber(Decimal value, Integer scale) {
        if (value == null) {
            return '';
        }
        Decimal rounded = value.setScale(scale, System.RoundingMode.HALF_UP);
        String digits = rounded.abs().toPlainString();
        String whole = digits.substringBefore('.');
        String grouped = '';
        while (whole.length() > 3) {
            grouped = ' ' + whole.right(3) + grouped;
            whole = whole.left(whole.length() - 3);
        }
        String sign = rounded < 0 ? '-' : '';
        return sign + whole + grouped + (scale > 0 ? ',' + digits.substringAfter('.') : '');
    }

    private void buildLines() {
        lines = new List<Line>();
        Integer position = 1;
        for (QuoteLineItem item : record.QuoteLineItems) {
            Line row = new Line();
            row.position = position++;
            row.name = item.Product2.Name;
            row.note = String.isNotBlank(item.Description) ? item.Description : (String.isNotBlank(item.Product2.Family) ? item.Product2.Family + ' family' : null);
            row.quantity = formatNumber(item.Quantity, 0);
            row.unit = String.isNotBlank(item.Product2.QuantityUnitOfMeasure) ? item.Product2.QuantityUnitOfMeasure : 'unit';
            row.unitPrice = formatNumber(item.UnitPrice, 2);
            row.discount = item.Discount == null || item.Discount == 0 ? null : formatNumber(item.Discount, 1) + '%';
            row.amount = formatNumber(item.TotalPrice, 2);
            lines.add(row);
        }
    }

    private void buildTotals() {
        // Blanks are null, not '': Visualforce treats an empty string as filled in when deciding what to show.
        subtotal = formatNumber(record.Subtotal, 2);
        Boolean hasDiscount = record.Discount != null && record.Discount > 0;
        discountPercent = hasDiscount ? formatNumber(record.Discount, 1) + '%' : null;
        discountAmount = hasDiscount ? formatNumber((record.Subtotal ?? 0) - (record.TotalPrice ?? 0), 2) : null;
        tax = record.Tax == null || record.Tax == 0 ? null : formatNumber(record.Tax, 2);
        total = formatNumber(record.Tax == null || record.Tax == 0 ? record.TotalPrice : record.GrandTotal, 2);
    }

    private List<String> buildAddress() {
        Boolean quoteHasAddress = String.isNotBlank(record.BillingStreet) || String.isNotBlank(record.BillingCity);
        String street = quoteHasAddress ? record.BillingStreet : record.Account?.BillingStreet;
        String postal = quoteHasAddress ? record.BillingPostalCode : record.Account?.BillingPostalCode;
        String city = quoteHasAddress ? record.BillingCity : record.Account?.BillingCity;
        String country = quoteHasAddress ? record.BillingCountry : record.Account?.BillingCountry;
        List<String> address = new List<String>();
        for (String part : new List<String>{ street, String.join(new List<String>{ postal ?? '', city ?? '' }, ' ').trim(), country }) {
            if (String.isNotBlank(part)) {
                address.add(part);
            }
        }
        return address;
    }

    private static String formatDate(Date value) {
        return value == null ? null : String.valueOf(value.day()).leftPad(2, '0') + '/' + String.valueOf(value.month()).leftPad(2, '0') + '/' + value.year();
    }

    /**
     * One printed quote line.
     */
    public class Line {
        /** Line number. */
        public Integer position { get; set; }
        /** Product name. */
        public String name { get; set; }
        /** Small text under the name: the line description, or the product family. */
        public String note { get; set; }
        /** Formatted quantity. */
        public String quantity { get; set; }
        /** Unit of measure. */
        public String unit { get; set; }
        /** Formatted unit price. */
        public String unitPrice { get; set; }
        /** Formatted line discount, or blank. */
        public String discount { get; set; }
        /** Formatted line amount. */
        public String amount { get; set; }
    }
}