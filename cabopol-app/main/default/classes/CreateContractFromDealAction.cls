/**
 * Flow action behind Create Contract on a deal. See ContractSetupService.createFromDeal.
 */
public with sharing class CreateContractFromDealAction {
    /**
     * @param requests One request per deal.
     * @return One response per request, with the outcome as a message.
     */
    @InvocableMethod(label='Create Contract from Deal' description='Creates a Draft contract with one line per material on the deal, and links it to the deal.' category='Cabopol')
    public static List<Response> createContracts(List<Request> requests) {
        List<Response> responses = new List<Response>();
        for (Request request : requests) {
            Response response = new Response();
            try {
                response.contractId = ContractSetupService.createFromDeal(request.dealId, request.startDate, request.termMonths?.intValue());
                response.isSuccess = true;
                response.message = 'The contract was created as Draft, with one line per material on this deal. Activate it once it is signed, then create one order per shipment from it.';
            } catch (Exception problem) {
                response.isSuccess = false;
                response.errorType = problem.getTypeName();
                response.message = problem instanceof ContractSetupService.ContractSetupException ? problem.getMessage() : 'The contract could not be created: ' + problem.getMessage();
            }
            responses.add(response);
        }
        return responses;
    }

    /**
     * What the flow sends.
     */
    public class Request {
        @InvocableVariable(label='Deal ID' required=true)
        public Id dealId;
        @InvocableVariable(label='Start Date' required=true)
        public Date startDate;
        @InvocableVariable(label='Term in Months' required=true)
        public Decimal termMonths;
    }

    /**
     * What the flow gets back.
     */
    public class Response {
        @InvocableVariable(label='Success')
        public Boolean isSuccess;
        @InvocableVariable(label='Contract ID')
        public Id contractId;
        @InvocableVariable(label='Message')
        public String message;
        @InvocableVariable(label='Error Type')
        public String errorType;
    }
}