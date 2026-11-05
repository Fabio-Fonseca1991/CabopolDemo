import { LightningElement, wire } from 'lwc';
import getOverview from '@salesforce/apex/CabopolHomeController.getOverview';
import { refreshApex } from '@salesforce/apex';

export default class CabopolHomeOverview extends LightningElement {
    currencyCode = 'EUR';
    period = 'YEAR';
    currencyOptions = [{ label: 'EUR', value: 'EUR' }];
    periodOptions = [{ label: 'Ano atual', value: 'YEAR' }, { label: 'Histórico (todos os anos)', value: 'ALL' }];
    isLoading = true;
    errorMessage;
    summary;
    monthly = [];
    customers = [];
    productValues = [];
    productQuantities = [];
    wiredResult;
    updatedAt;

    @wire(getOverview, { currencyCode: '$currencyCode', period: '$period' })
    handleOverview(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            this.isLoading = false;
            this.errorMessage = undefined;
            this.currencyOptions = data.currencies.map((value) => ({ label: value, value }));
            this.summary = [
                { label: 'Oportunidades ganhas', value: String(data.wonCount) },
                { label: 'Valor ganho', value: this.money(data.wonValue) },
                { label: 'Pipeline aberto', value: this.money(data.pipelineValue) },
                { label: 'Valor de encomendas', value: this.money(data.orderValue) }
            ];
            this.monthly = this.bars(data.monthly, 'value', false, true);
            this.customers = this.bars(data.customers, 'value', true);
            this.productValues = this.bars(data.products, 'value', true);
            this.productQuantities = this.bars(data.products, 'quantity', true);
            this.updatedAt = new Intl.DateTimeFormat('pt-PT', { dateStyle: 'short', timeStyle: 'short' }).format(new Date());
        } else if (error) {
            this.isLoading = false;
            this.summary = undefined;
            this.errorMessage = error.body?.message || 'Não foi possível carregar os indicadores. Verifique as permissões ou tente novamente.';
        }
    }
    money(value) {
        return new Intl.NumberFormat('pt-PT', { style: 'currency', currency: this.currencyCode }).format(value || 0);
    }
    bars(rows, field, ranked = false, months = false) {
        let ordered = [...rows];
        if (ranked) ordered.sort((a, b) => b[field] - a[field] || a.name.localeCompare(b.name));
        if (ranked) ordered = ordered.slice(0, 8);
        const max = Math.max(0, ...ordered.map((row) => Number(row[field])));
        return ordered.map((row) => ({
            key: row.id || row.name,
            name: months ? new Intl.DateTimeFormat('pt-PT', { month: 'short', year: 'numeric' }).format(new Date(`${row.name}-15T12:00:00`)) : row.name,
            display: field === 'quantity' ? new Intl.NumberFormat('pt-PT', { maximumFractionDigits: 2 }).format(row[field]) : this.money(row[field]),
            style: `width: ${max > 0 ? Math.max(0, Number(row[field]) / max * 100) : 0}%`,
            href: row.id ? `/lightning/r/${row.id}/view` : undefined
        }));
    }
    handleCurrency(event) { this.isLoading = true; this.summary = undefined; this.currencyCode = event.detail.value; }
    handlePeriod(event) { this.isLoading = true; this.summary = undefined; this.period = event.detail.value; }
    async handleRefresh() {
        this.isLoading = true;
        try {
            await refreshApex(this.wiredResult);
        } catch (error) {
            this.summary = undefined;
            this.errorMessage = error.body?.message || 'Não foi possível atualizar os indicadores. Tente novamente.';
        } finally {
            this.isLoading = false;
        }
    }
    get hasCustomers() { return this.customers.length > 0; }
    get hasProducts() { return this.productValues.length > 0; }
    get hasMonthly() { return this.monthly.length > 0; }
}