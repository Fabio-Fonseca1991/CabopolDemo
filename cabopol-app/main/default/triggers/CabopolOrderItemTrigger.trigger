trigger CabopolOrderItemTrigger on OrderItem (after insert, after update, after delete) {
    ContractDeliveryService.handleOrderItemChanges(Trigger.new, Trigger.old);
}