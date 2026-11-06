# Current state

As of 2026-11-06.

## The project

A Salesforce sales demo for Cabopol, a B2B maker of polymer compounds with plants in Portugal, Serbia and Morocco. Cabopol's ERP is PHC, it uses Power BI, and its quotes stay in Excel. The demo shows a 360° customer view, the sales cycle from lead to order, multi-currency, reports and AI assistance.

The org is an SDO: a large generic demo org, on Enterprise Edition, whose **trial ends on 2026-12-05**. Most of its 17,313 components have nothing to do with Cabopol, and they were all left in place. All new work is in `cabopol-app/`. New pages only appear in the Cabopol app.

The demo runs in English, and only administrators use it. API names of the older objects and fields, and their picklist values, stay in Portuguese, such as `Fatura__c`, because reports, scripts and data depend on them. Newer fields have English API names.

All customers, deals, orders, invoices and prices are fictitious. Product names come from Cabopol's public website, which publishes no prices, grades or data sheets.

## Repository

| Folder | Contents |
| --- | --- |
| `cabopol-app/` | The metadata that gets deployed |
| `scripts/cabopol/` | Demo data load and removal, verification, and an old metadata generator |
| `data/cabopol-demo/` | The list of loaded demo records (`manifest.json`, 1,436 records) and a demo Excel quote |
| `data/context/` | These files |
| `analysis/` | Read-only org inventory, dependencies and screenshots, from before the demo data |
| `force-app/` | Local reference copy of the whole org. Not in Git, not in `packageDirectories`, **never deploy it** |

## What the demo contains

| Area | What is there |
| --- | --- |
| App | Cabopol Lightning app with 18 tabs |
| Pages | Customer 360, Deal, Contact, Quote, Order, Case, Contract, Invoice, Account Statement and Home |
| Customer page | Tabs Details, Summary, Sales, Finance, Customer Service, Reports, Activity and Chatter, plus a highlight panel and side lists |
| Custom objects | `Fatura__c` (Invoice) and `Conta_Corrente__c` (Account Statement) |
| Indicators | `cabopolAccountInsights` LWC: won deals and sales by product for the open customer, never adding currencies together |
| Customer reports | 4 report charts on the Reports tab, filtered by the open customer |
| Home page | Report charts by currency and period, built by a teammate: 48 home reports and 90 country reports. All reports are in the `Cabopol_Demo` folder, 143 in total |
| Currencies | EUR is the corporate currency; RSD and MAD active; USD remains. Demo rates: 1 EUR = 1.17647 USD = 117.647 RSD = 10.588 MAD |
| Leads | 10 demo leads linked to 5 demo campaigns. None converted, so conversion can be shown live |
| AI email | Default agent `Copilot_for_Salesforce` with the standard draft email action, and prompt template `Cabopol_Sales_Email` |
| Login page | The right-hand panel shows an image from a small public GitHub Pages repository, `cabopol-login` |

## Deal stages

Cabopol deals use their own **Cabopol Sales Process** on record type `Negocio_Cabopol`. The SDO's other record types keep the original processes, and Discovery stays in the org for them.

Each stage has key fields and a description under Guidance for Success on the Path. Negotiation is not a stage here, because it happens on the quote.

| Stage | Probability | Guidance on the Path |
| --- | --- | --- |
| Qualification | 20% | Confirm the need is real: the application, the expected volume and who decides. Record what you learned in Commercial Assessment, whether it came from a visit, a call or an email. |
| Samples & Approval | 40% | Send samples of the compound and follow the customer's trials. Move on once the customer approves the material for its process. |
| Proposal/Quote | 75% | Build the proposal on a Quote, with New under Products & Quotes: products, quantities and whether the customer needs transportation. Negotiate price, payment terms and delivery on the quote, and press Start Sync so the deal takes its products and value. Move on once the customer accepts. |
| Awaiting Delivery | 90% | The customer accepted the quote. Create the order under Orders and follow its delivery there, including the In Transportation status. Close the deal once the order is delivered. |
| Closed Won | 100% | The order was delivered. Invoices and the payment status are followed on the customer. |
| Closed Lost | 0% | Record why the deal was lost in Description: price, material approval or delivery. It helps the next proposal to this customer. |

A deal stays open until its order is delivered, so Closed Won means delivered. Samples & Approval and Awaiting Delivery only say where a deal stands. There are no sample records behind the first, and the 3 demo deals in the second have their quotes Accepted but no orders yet, so an order can be created live. Negotiation stays in the org for the SDO's own process, as does Discovery.

The Deal page's Summary tab has a **Commercial Assessment** section, formerly Visit Report: Decision Maker Present?, Sales Potential, Families Discussed, Recommended Follow-up, and the two transportation fields below.

## Transportation

Transportation happens on the **Quote**, and reaches the deal through Salesforce's standard quote sync.

1. On a quote, the rep sets **Transportation Needed?** to Yes.
2. `QuoteTransportationService` adds one line of the **Transportation** product (`DEMO-TRANSPORT`, family Service, unit Order), priced from the weight of the quote's kg products and the delivery location. It writes the working in **Transportation Calculation**.
3. The rep presses **Start Sync** on the quote. This replaces the deal's products with the quote's.
4. From then on, changes follow on both sides. Two formula fields on the deal, `Quote_Transportation_Needed__c` and `Quote_Transportation_Calculation__c`, read the synced quote, so they are read-only by nature.

Choosing No removes the line. Changing the weight or the quote's delivery address recalculates it. A price typed by hand on the line stays until one of those changes. If the delivery country has no rate, the save is blocked with a message. A new quote inherits the answer shown on the deal.

The triggers are `CabopolQuoteTrigger` and `CabopolQuoteLineItemTrigger`. Rates are in [transportation-rates.md](transportation-rates.md).

**Only one demo uses this:** `Quote R-Sofiprime - Demo`, synced to its deal for Componentes Rías Demo in Vigo. Both show EUR 24,549.14, of which EUR 549.14 is transportation. No other quote or deal has an answer. On any other deal the two formula fields are blank.

## Payment status

The Customer 360 highlight panel shows **Payment Status** (a coloured dot and a label) and **Open Amount**, read from the account statement. `Conta_CorrenteTrigger` and `AccountPaymentStatusService` keep the underlying fields current.

| Dot | Label | Rule | Demo customers |
| --- | --- | --- | --- |
| Green | Up to date | No open debit entries | 1 |
| Yellow | Payment pending | Open debit entries, none past due | 5 |
| Red | Overdue | At least one open debit past its due date | 9 |

The dot turns red by itself when a due date passes, because the formula compares the stored oldest due date with today. Open Amount is in the customer's currency and matches the balance on all 15 customers.

There are also the list views **Customers by Payment Status** and **Overdue Customers**, and the report **Cabopol - Customers by Payment Status**. In EUR at demo rates it shows about 736,010 overdue and 254,503 pending.

The `Days_Overdue__c` field still exists and feeds those list views and that report, but the team took it off the panel on purpose.

## AI account summary: in progress, by a teammate

A teammate is building this. It was deployed to the org on 2026-11-06 and is **switched on**, through the `Default` record of `Cabopol_AI_Summary_Config__mdt`.

It consists of the `CabopolAISummary*` classes, 13 `CabopolAI_*` triggers on the related objects, 4 `AI_*` fields on Account, a prompt template `Cabopol_Account_AI_Summary`, and an AI Summary section on Customer 360. When a related record changes, it queues a new summary for that customer. The repository holds a snapshot of this work. Leave it to its owner, and see the data-change warning in [org-change-rules.md](org-change-rules.md).

## Demo data

| Record | Count |
| --- | --- |
| Customers | 15: 5 in EUR (4 Portugal, 1 Spain), 5 in RSD (Serbia), 5 in MAD (Morocco) |
| Products | 20 compounds, plus Transportation |
| Deals | 192 demo deals, plus 1 made by a teammate that is not in the manifest |
| Orders | 123, of which 3 are drafts |
| Invoices | 120: 60 in 2025 and 60 in 2026 through October |
| Quotes | 20 |

Cabopol deals by stage: Qualification 8, Samples & Approval 3, Proposal/Quote 17, Awaiting Delivery 3, Closed Won 120, Closed Lost 42.

Each customer also has 2 contacts, a contract, account statement entries, 1 case and tasks. A teammate's 5 tasks on demo customers are also not in the manifest.

## Tests

The last run of `QuoteTransportationServiceTest` and `AccountPaymentStatusServiceTest` gave 56 of 56 passing, with 100% coverage of the transportation and payment services and their triggers. The earlier 10 acceptance criteria (A01 to A10) passed on the rebuilt data.

The start of the sync was confirmed by the project owner in a real browser. Recalculation on a synced quote was checked in a rolled-back transaction: changing the weight updates both sides, and No removes the line from both.
