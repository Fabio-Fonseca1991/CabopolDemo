/**
 * Pure aggregation helpers for the Account insights card.
 * Amounts are grouped by currency and never added across currencies,
 * because no conversion rule has been approved yet.
 */

function addToCurrency(totals, currency, amount) {
    if (amount === null || amount === undefined) {
        return;
    }
    const key = currency || '';
    totals.set(key, (totals.get(key) || 0) + amount);
}

function toCurrencyList(totals) {
    return [...totals.entries()]
        .map(([currency, amount]) => ({ currency, amount }))
        .sort((a, b) => a.currency.localeCompare(b.currency));
}

/**
 * Counts won opportunities and totals their Amount by currency.
 * "history" covers every year, including the current one.
 */
export function summarizeWon(edges, currentYear) {
    const current = { count: 0, totals: new Map() };
    const history = { count: 0, totals: new Map() };

    edges.forEach(({ node }) => {
        const amount = node.Amount?.value;
        const currency = node.CurrencyIsoCode?.value;
        const closeDate = node.CloseDate?.value;

        history.count += 1;
        addToCurrency(history.totals, currency, amount);

        if (closeDate && Number(closeDate.slice(0, 4)) === currentYear) {
            current.count += 1;
            addToCurrency(current.totals, currency, amount);
        }
    });

    return {
        current: { count: current.count, totals: toCurrencyList(current.totals) },
        history: { count: history.count, totals: toCurrencyList(history.totals) }
    };
}

/**
 * Groups order lines by product. Returns the summed quantity per product,
 * and one value row per product and currency.
 */
export function summarizeProducts(edges) {
    const quantities = new Map();
    const values = new Map();

    edges.forEach(({ node }) => {
        const name = node.Product2?.Name?.value || 'Sem produto';
        const quantity = node.Quantity?.value || 0;
        const amount = node.TotalPrice?.value;
        const currency = node.CurrencyIsoCode?.value || '';

        quantities.set(name, (quantities.get(name) || 0) + quantity);

        if (amount !== null && amount !== undefined) {
            const key = `${name}\u0000${currency}`;
            const row = values.get(key) || { name, currency, amount: 0 };
            row.amount += amount;
            values.set(key, row);
        }
    });

    return {
        quantities: [...quantities.entries()]
            .map(([name, quantity]) => ({ name, quantity }))
            .sort((a, b) => b.quantity - a.quantity || a.name.localeCompare(b.name)),
        values: [...values.values()].sort(
            (a, b) =>
                a.currency.localeCompare(b.currency) ||
                b.amount - a.amount ||
                a.name.localeCompare(b.name)
        )
    };
}

/**
 * Width of each bar as a percentage of the largest value in its group.
 * Value rows are scaled within their own currency so currencies are never compared.
 */
export function barWidth(value, max) {
    if (!max || max <= 0 || value <= 0) {
        return 0;
    }
    return Math.max(2, Math.round((value / max) * 100));
}
