/**
 * Flow action behind Generate PDF on a quote: renders the Cabopol quote PDF and saves it under the
 * quote's Quote PDFs, where Email Quote can attach it.
 */
public with sharing class GenerateQuotePdfAction {
    @TestVisible
    private static final String TEST_PDF = 'PDF rendering is not available in tests';

    /**
     * Saves one PDF per quote.
     *
     * @param requests One request per quote.
     * @return One response per request, with the outcome as a message.
     */
    @InvocableMethod(label='Generate Cabopol Quote PDF' description='Renders the Cabopol quote PDF and saves it under the quote PDFs.' category='Cabopol')
    public static List<Response> generate(List<Request> requests) {
        List<Response> responses = new List<Response>();
        for (Request request : requests) {
            Response response = new Response();
            try {
                response.quoteDocumentId = savePdf(request.quoteId);
                response.isSuccess = true;
                response.message = 'The PDF was saved under Quote PDFs. Open it there, or use Email Quote to send it.';
            } catch (Exception problem) {
                response.isSuccess = false;
                response.errorType = problem.getTypeName();
                response.message = 'The PDF could not be created: ' + problem.getMessage();
            }
            responses.add(response);
        }
        return responses;
    }

    private static Id savePdf(Id quoteId) {
        PageReference page = Page.CabopolQuotePdf;
        page.getParameters().put('id', quoteId);
        // Salesforce does not render pages inside tests, so tests save a placeholder instead.
        Blob body = Test.isRunningTest() ? Blob.valueOf(TEST_PDF) : page.getContentAsPDF();
        QuoteDocument document = new QuoteDocument(QuoteId = quoteId, Document = body);
        Database.insert(document, AccessLevel.USER_MODE);
        return document.Id;
    }

    /**
     * What the flow sends.
     */
    public class Request {
        @InvocableVariable(label='Quote ID' required=true)
        public Id quoteId;
    }

    /**
     * What the flow gets back.
     */
    public class Response {
        @InvocableVariable(label='Success')
        public Boolean isSuccess;
        @InvocableVariable(label='Quote PDF ID')
        public Id quoteDocumentId;
        @InvocableVariable(label='Message')
        public String message;
        @InvocableVariable(label='Error Type')
        public String errorType;
    }
}