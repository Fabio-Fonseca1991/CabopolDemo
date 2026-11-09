/**
 * Fills an order's Shipped Date and Delivered Date when its status moves on, and clears them when it
 * moves back. Dates already given are kept, so loaded history and integrations can set their own.
 */
public with sharing class OrderDatesService {
    private static final Set<String> SHIPPED_STATUSES = new Set<String>{ 'Shipped', 'in transportation', 'Delivered' };
    private static final String DELIVERED = 'Delivered';

    /**
     * @param orders Orders about to be saved.
     * @param oldOrdersById The orders before the change, or null on insert.
     */
    public static void stampDates(List<Order> orders, Map<Id, Order> oldOrdersById) {
        for (Order placed : orders) {
            Order previous = oldOrdersById?.get(placed.Id);
            if (previous != null && previous.Status == placed.Status) {
                continue;
            }
            Boolean shipped = SHIPPED_STATUSES.contains(placed.Status);
            Boolean delivered = placed.Status == DELIVERED;
            if (shipped && placed.Shipped_Date__c == null) {
                placed.Shipped_Date__c = Date.today();
            }
            if (delivered && placed.Delivered_Date__c == null) {
                placed.Delivered_Date__c = Date.today();
            }
            if (previous != null && !shipped) {
                placed.Shipped_Date__c = null;
            }
            if (previous != null && !delivered) {
                placed.Delivered_Date__c = null;
            }
        }
    }
}