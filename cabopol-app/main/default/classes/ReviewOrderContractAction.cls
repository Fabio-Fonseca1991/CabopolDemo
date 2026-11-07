/**
 * Flow action behind the contract difference question on an order. Yes brings the deal and contract up
 * to the order; No keeps them. Either way the question stops showing for this difference.
 */
public with sharing class ReviewOrderContractAction {
    /**
     * @param requests One request per order.
     * @return One response per request, with the outcome as a message.
     */
    @InvocableMethod(label='Review Order Contract Difference' description='Updates the deal and contract to match the order, or keeps them, and marks the difference as reviewed.' category='Cabopol')
    public static List<Response> review(List<Request> requests) {
        List<Response> responses = new List<Response>();
        for (Request request : requests) {
            Response response = new Response();
            Savepoint beforeChanges = Database.setSavepoint();
            try {
                response.message = request.updateDeal == true
                    ? ContractSetupService.applyOrderDifference(request.orderId)
                    : 'Nothing was changed. The warning stays on the order and the contract.';
                ContractSetupService.markReviewed(request.orderId);
                response.isSuccess = true;
            } catch (Exception problem) {
                Database.rollback(beforeChanges);
                response.isSuccess = false;
                response.errorType = problem.getTypeName();
                response.message = problem instanceof ContractSetupService.ContractSetupException ? problem.getMessage() : 'Nothing was changed: ' + problem.getMessage();
            }
            responses.add(response);
        }
        return responses;
    }

    /**
     * What the flow sends.
     */
    public class Request {
        @InvocableVariable(label='Order ID' required=true)
        public Id orderId;
        @InvocableVariable(label='Update the Opportunity and Contract' required=true)
        public Boolean updateDeal;
    }

    /**
     * What the flow gets back.
     */
    public class Response {
        @InvocableVariable(label='Success')
        public Boolean isSuccess;
        @InvocableVariable(label='Message')
        public String message;
        @InvocableVariable(label='Error Type')
        public String errorType;
    }
}