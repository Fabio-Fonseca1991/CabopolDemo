trigger CabopolOrderTrigger on Order (before insert, after insert, after update, after delete) {
    if (Trigger.isBefore) {
        DealDeliveryService.fillOrdersFromDeals(Trigger.new);
    } else {
        ContractDeliveryService.handleOrderChanges(Trigger.new, Trigger.oldMap);
    }
}