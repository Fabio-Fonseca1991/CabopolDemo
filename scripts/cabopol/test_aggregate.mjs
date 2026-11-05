// Unit checks for the insights aggregation. Usage: node test_aggregate.mjs <path to a .mjs copy of aggregate.js>
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';

const { summarizeWon, summarizeProducts, barWidth } = await import(pathToFileURL(process.argv[2]).href);

const opp = (amount, closeDate, currency) => ({
    node: { Amount: { value: amount }, CloseDate: { value: closeDate }, CurrencyIsoCode: { value: currency } }
});
const line = (name, quantity, total, currency) => ({
    node: { Product2: { Name: { value: name } }, Quantity: { value: quantity }, TotalPrice: { value: total }, CurrencyIsoCode: { value: currency } }
});

// Current year vs history, with currencies kept apart and a null Amount counted but not summed.
const won = summarizeWon(
    [opp(100, '2026-02-01', 'EUR'), opp(50, '2026-03-01', 'USD'), opp(200, '2024-01-01', 'EUR'), opp(null, '2026-05-01', 'EUR')],
    2026
);
assert.equal(won.current.count, 3);
assert.deepEqual(won.current.totals, [{ currency: 'EUR', amount: 100 }, { currency: 'USD', amount: 50 }]);
assert.equal(won.history.count, 4);
assert.deepEqual(won.history.totals, [{ currency: 'EUR', amount: 300 }, { currency: 'USD', amount: 50 }]);

// Empty state.
const none = summarizeWon([], 2026);
assert.equal(none.current.count, 0);
assert.deepEqual(none.history.totals, []);
assert.deepEqual(summarizeProducts([]), { quantities: [], values: [] });

// Products: quantity is per product, value rows are per product and currency.
const products = summarizeProducts([line('A', 2, 10, 'EUR'), line('A', 3, 20, 'EUR'), line('A', 1, 5, 'USD'), line('B', 10, 7, 'EUR')]);
assert.deepEqual(products.quantities, [{ name: 'B', quantity: 10 }, { name: 'A', quantity: 6 }]);
assert.deepEqual(products.values, [
    { name: 'A', currency: 'EUR', amount: 30 },
    { name: 'B', currency: 'EUR', amount: 7 },
    { name: 'A', currency: 'USD', amount: 5 }
]);

// Bars.
assert.equal(barWidth(50, 100), 50);
assert.equal(barWidth(0, 100), 0);
assert.equal(barWidth(1, 1000), 2);
assert.equal(barWidth(5, 0), 0);

console.log('aggregate tests passed');
