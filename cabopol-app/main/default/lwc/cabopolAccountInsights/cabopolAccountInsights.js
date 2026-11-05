import { LightningElement, api, wire } from 'lwc';
import { gql, graphql } from 'lightning/uiGraphQLApi';
import { summarizeWon, summarizeProducts, barWidth } from './aggregate';

const MAX_ROWS = 2000;
const MAX_BARS = 8;

const INSIGHTS_QUERY = gql`
    query cabopolAccountInsights($accountId: ID, $first: Int) {
        uiapi {
            query {
                Opportunity(first: $first, where: { AccountId: { eq: $accountId }, IsWon: { eq: true } }) {
                    edges {
                        node {
                            Id
                            Amount {
                                value
                            }
                            CloseDate {
                                value
                            }
                            CurrencyIsoCode {
                                value
                            }
                        }
                    }
                    pageInfo {
                        hasNextPage
                    }
                }
                OrderItem(
                    first: $first
                    where: { Order: { AccountId: { eq: $accountId }, Status: { ne: "Draft" } } }
                ) {
                    edges {
                        node {
                            Id
                            Quantity {
                                value
                            }
                            TotalPrice {
                                value
                            }
                            CurrencyIsoCode {
                                value
                            }
                            Product2 {
                                Name {
                                    value
                                }
                            }
                        }
                    }
                    pageInfo {
                        hasNextPage
                    }
                }
            }
        }
    }
`;

function formatMoney(amount, currency) {
    if (!currency) {
        return new Intl.NumberFormat('pt-PT', { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(amount);
    }
    return new Intl.NumberFormat('pt-PT', { style: 'currency', currency }).format(amount);
}

function formatQuantity(value) {
    return new Intl.NumberFormat('pt-PT', { maximumFractionDigits: 2 }).format(value);
}

function moneyLines(totals) {
    return totals.map((total) => ({ key: total.currency, text: formatMoney(total.amount, total.currency) }));
}

export default class CabopolAccountInsights extends LightningElement {
    @api recordId;

    won;
    quantityBars = [];
    valueBars = [];
    hiddenQuantityCount = 0;
    hiddenValueCount = 0;
    isPartial = false;
    errorMessage;
    isLoading = true;
    currentYear = new Date().getFullYear();

    get variables() {
        return { accountId: this.recordId, first: MAX_ROWS };
    }

    @wire(graphql, { query: INSIGHTS_QUERY, variables: '$variables' })
    handleResult({ data, errors }) {
        if (errors) {
            this.isLoading = false;
            this.errorMessage = 'Não foi possível carregar os indicadores deste cliente.';
            return;
        }
        if (data) {
            this.isLoading = false;
            this.errorMessage = undefined;
            this.applyData(data.uiapi.query);
        }
    }

    applyData(query) {
        const opportunities = query.Opportunity;
        const orderItems = query.OrderItem;
        const summary = summarizeWon(opportunities.edges, this.currentYear);
        const products = summarizeProducts(orderItems.edges);

        this.won = {
            current: { count: summary.current.count, lines: moneyLines(summary.current.totals) },
            history: { count: summary.history.count, lines: moneyLines(summary.history.totals) }
        };

        const maxQuantity = products.quantities.length ? products.quantities[0].quantity : 0;
        this.quantityBars = products.quantities.slice(0, MAX_BARS).map((row) => ({
            key: row.name,
            name: row.name,
            display: formatQuantity(row.quantity),
            style: `width: ${barWidth(row.quantity, maxQuantity)}%`
        }));
        this.hiddenQuantityCount = Math.max(0, products.quantities.length - MAX_BARS);

        const maxByCurrency = new Map();
        products.values.forEach((row) => {
            maxByCurrency.set(row.currency, Math.max(maxByCurrency.get(row.currency) || 0, row.amount));
        });
        this.valueBars = products.values.slice(0, MAX_BARS).map((row) => ({
            key: `${row.name}-${row.currency}`,
            name: row.name,
            display: formatMoney(row.amount, row.currency),
            style: `width: ${barWidth(row.amount, maxByCurrency.get(row.currency))}%`
        }));
        this.hiddenValueCount = Math.max(0, products.values.length - MAX_BARS);

        this.isPartial = opportunities.pageInfo.hasNextPage || orderItems.pageInfo.hasNextPage;
    }

    get hasWonCurrent() {
        return this.won && this.won.current.lines.length > 0;
    }

    get hasWonHistory() {
        return this.won && this.won.history.lines.length > 0;
    }

    get hasSales() {
        return this.quantityBars.length > 0;
    }

    get hasValues() {
        return this.valueBars.length > 0;
    }

    get showHiddenQuantity() {
        return this.hiddenQuantityCount > 0;
    }

    get showHiddenValue() {
        return this.hiddenValueCount > 0;
    }

    get currentYearLabel() {
        return `Ano atual (${this.currentYear})`;
    }
}
