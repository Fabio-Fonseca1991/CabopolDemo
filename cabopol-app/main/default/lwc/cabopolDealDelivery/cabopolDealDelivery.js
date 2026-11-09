import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import getPanel from '@salesforce/apex/DealDeliveryPanelController.getPanel';
import markDelivered from '@salesforce/apex/DealDeliveryPanelController.markDelivered';
import createShipment from '@salesforce/apex/DealDeliveryPanelController.createShipment';

const MOVING_STATUSES = ['Shipped', 'in transportation'];

function todayIso() {
    const now = new Date();
    const pad = (value) => String(value).padStart(2, '0');
    return `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`;
}

function errorText(error) {
    if (!error) {
        return 'Something went wrong.';
    }
    if (Array.isArray(error.body)) {
        return error.body.map((item) => item.message).join(', ');
    }
    return error.body?.message || error.message || 'Something went wrong.';
}

function percentWidth(value) {
    const clamped = Math.max(0, Math.min(100, Number(value) || 0));
    return `width: ${clamped}%`;
}

/**
 * Contract and orders of the open deal, with Mark as Delivered on each open order and a New Shipment form.
 */
export default class CabopolDealDelivery extends NavigationMixin(LightningElement) {
    @api recordId;

    panel;
    errorMessage;
    wiredPanel;
    busyOrderId;
    showForm = false;
    saving = false;
    materialId;
    tons;
    shipDate = todayIso();

    @wire(getPanel, { dealId: '$recordId' })
    receivePanel(result) {
        this.wiredPanel = result;
        if (result.data) {
            this.panel = result.data;
            this.errorMessage = undefined;
        } else if (result.error) {
            this.panel = undefined;
            this.errorMessage = errorText(result.error);
        }
    }

    get isLoading() {
        return !this.panel && !this.errorMessage;
    }

    get title() {
        return this.panel?.hasContract ? 'Contract and Orders' : 'Orders';
    }

    get hasOrders() {
        return this.panel?.orders?.length > 0;
    }

    get hasNoOrders() {
        return Boolean(this.panel) && !this.hasOrders;
    }

    /**
     * Orders in sections. On a contract deal, orders outside the contract get their own section, since they don't count in it.
     */
    get orderGroups() {
        const rows = this.orders;
        if (!rows.length) {
            return [];
        }
        if (!this.panel.hasContract) {
            return [{ key: 'all', title: `Orders (${rows.length})`, rows }];
        }
        const inside = rows.filter((row) => !row.outsideContract);
        const outside = rows.filter((row) => row.outsideContract);
        // Materials not in the contract that sit on a contract order also belong outside it, until the contract is updated.
        const extras = inside
            .filter((row) => row.outsideMaterials)
            .map((row) => ({ key: `extra-${row.id}`, id: row.id, url: row.url, orderNumber: row.orderNumber, materials: row.outsideMaterials }));
        const groups = [];
        if (inside.length) {
            groups.push({ key: 'contract', title: `Contract orders (${inside.length})`, rows: inside });
        }
        if (outside.length || extras.length) {
            groups.push({
                key: 'outside',
                title: `Outside the contract (${outside.length + extras.length})`,
                note: 'Not counted in the contract. Priced outside the contract terms, so the price is still to agree.',
                extras: extras.length ? extras : undefined,
                rows: outside
            });
        }
        return groups;
    }

    get hasLines() {
        return this.panel?.lines?.length > 0;
    }

    get hasProgress() {
        return this.panel?.totalTons > 0 && (this.panel?.hasContract || this.hasOrders);
    }

    get progressLabel() {
        return this.panel?.hasContract ? 'Contract delivery' : 'Opportunity delivery';
    }

    get deliveredStyle() {
        return percentWidth(this.panel?.percentDelivered);
    }

    get inTransitStyle() {
        return percentWidth((this.panel?.percentShipped || 0) - (this.panel?.percentDelivered || 0));
    }

    get pendingStyle() {
        return percentWidth(this.panel?.percentPending);
    }

    get contractUrl() {
        return this.panel?.contractId ? `/lightning/r/Contract/${this.panel.contractId}/view` : undefined;
    }

    get statusBadgeClass() {
        return this.panel?.deliveryComplete ? 'badge badge_done' : 'badge';
    }

    get showNewShipmentButton() {
        return this.panel?.canAddShipment && this.panel?.materials?.length > 0 && !this.showForm;
    }

    get emptyText() {
        if (this.panel?.canAddShipment) {
            return 'No orders yet. Use New Shipment to create the first one.';
        }
        return this.panel?.dealClosed ? 'This opportunity has no orders.' : 'Orders start once the opportunity reaches Awaiting Delivery.';
    }

    get lines() {
        return (this.panel?.lines || []).map((line, index) => ({
            ...line,
            key: `${line.name}-${index}`,
            barStyle: percentWidth(line.percentShipped),
            hasPending: line.pendingTons > 0,
            isExtra: line.contractedTons === 0
        }));
    }

    get orders() {
        return (this.panel?.orders || []).map((row) => ({
            ...row,
            url: `/lightning/r/Order/${row.id}/view`,
            badgeClass: row.status === 'Delivered' ? 'badge badge_done' : MOVING_STATUSES.includes(row.status) ? 'badge badge_moving' : 'badge',
            isBusy: this.busyOrderId === row.id,
            buttonTitle: `Mark order ${row.orderNumber} as Delivered`,
            cardClass: row.warning ? 'order order_warning' : 'order'
        }));
    }

    get materialOptions() {
        return (this.panel?.materials || []).map((option) => ({ label: option.label, value: option.value }));
    }

    get isDeliverDisabled() {
        return Boolean(this.busyOrderId);
    }

    openRecord(event) {
        event.preventDefault();
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: event.currentTarget.dataset.id, actionName: 'view' }
        });
    }

    async handleDeliver(event) {
        const orderId = event.currentTarget.dataset.id;
        this.busyOrderId = orderId;
        try {
            const result = await markDelivered({ orderId, dealId: this.recordId });
            this.toast(result.dealClosed ? 'Opportunity won' : 'Order delivered', result.message, 'success');
            await this.refreshAll();
        } catch (error) {
            this.toast('Not delivered', errorText(error), 'error');
        } finally {
            this.busyOrderId = undefined;
        }
    }

    openForm() {
        this.materialId = this.panel?.materials?.[0]?.value;
        this.tons = undefined;
        this.shipDate = todayIso();
        this.showForm = true;
    }

    closeForm() {
        this.showForm = false;
    }

    handleMaterial(event) {
        this.materialId = event.detail.value;
    }

    handleTons(event) {
        this.tons = event.detail.value;
    }

    handleDate(event) {
        this.shipDate = event.detail.value;
    }

    async saveShipment() {
        const inputs = [...this.template.querySelectorAll('.shipment-field')];
        const valid = inputs.reduce((allValid, input) => input.reportValidity() && allValid, true);
        if (!valid) {
            return;
        }
        this.saving = true;
        try {
            const result = await createShipment({ dealId: this.recordId, productId: this.materialId, tons: Number(this.tons), shipDate: this.shipDate });
            this.toast('Shipment created', result.message, 'success');
            this.showForm = false;
            await this.refreshAll();
        } catch (error) {
            this.toast('Shipment not created', errorText(error), 'error');
        } finally {
            this.saving = false;
        }
    }

    async refreshAll() {
        await refreshApex(this.wiredPanel);
        await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
    }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}