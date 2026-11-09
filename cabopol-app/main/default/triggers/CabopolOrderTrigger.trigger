trigger CabopolOrderTrigger on Order (before insert, before update, after insert, after update, after delete) {
    if (Trigger.isBefore) {
        if (Trigger.isInsert) {
            DealDeliveryService.fillOrdersFromDeals(Trigger.new);
        }
        OrderDatesService.stampDates(Trigger.new, Trigger.oldMap);
    } else {
        ContractDeliveryService.handleOrderChanges(Trigger.new, Trigger.oldMap);
    }
}