# Current state

As of 2026-11-09.

## The project

A Salesforce sales demo for Cabopol, a B2B maker of polymer compounds with plants in Portugal, Serbia and Morocco. Cabopol's ERP is PHC, it uses Power BI, and its quotes stay in Excel. The demo shows a 360° customer view, the sales cycle from lead to order, multi-currency, reports and AI assistance.

The org is an SDO: a large generic demo org, on Enterprise Edition, whose **trial ends on 2026-12-05**. Most of its 17,313 components have nothing to do with Cabopol, and they were all left in place. All new work is in `cabopol-app/`. New pages only appear in the Cabopol app.

The demo runs in English. Everyone uses an administrator login except the demo sales rep (see Demo users). API names of the older objects and fields, and their picklist values, stay in Portuguese, such as `Fatura__c`, because reports, scripts and data depend on them. Newer fields have English API names.

All customers, deals, orders, invoices and prices are fictitious. Product names come from Cabopol's public website, which publishes no prices, grades or data sheets.

## Repository

| Folder | Contents |
| --- | --- |
| `cabopol-app/` | The metadata that gets deployed |
| `scripts/cabopol/` | Demo data load and removal, the contract deals (`build_contract_demo.py`), verification, and an old metadata generator |
| `data/cabopol-demo/` | The list of loaded demo records (`manifest.json`, 1,738 records) and a demo Excel quote |
| `data/context/` | These files |
| `analysis/` | Read-only org inventory, dependencies and screenshots, from before the demo data |
| `force-app/` | Local reference copy of the whole org. Not in Git, not in `packageDirectories`, **never deploy it** |

## What the demo contains

| Area | What is there |
| --- | --- |
| App | Cabopol Lightning app with 18 tabs |
| Pages | Customer 360, Deal, Contact, Quote, Order, Case, Contract, Invoice, Account Statement and Home |
| Customer page | Tabs Details, Summary, Sales, Finance, Customer Service, Reports, Activity and Chatter, plus a highlight panel and side lists |
| Deal page | Tabs Summary, Products & Quotes (which also holds Files), Activity, Chatter and Details. The right column has the **Contract and Orders** panel, then Stage History |
| Custom objects | `Fatura__c` (Invoice), `Conta_Corrente__c` (Account Statement) and `Contract_Line__c` (Contract Line) |
| Indicators | `cabopolAccountInsights` LWC: won deals and sales by product for the open customer, never adding currencies together |
| Customer reports | 4 report charts on the Reports tab, filtered by the open customer |
| Home page | Report charts by currency and period, built by a teammate: 48 home reports and 90 country reports. All reports are in the `Cabopol_Demo` folder, 143 in total |
| Currencies | EUR is the corporate currency; RSD and MAD active; USD remains. Demo rates: 1 EUR = 1.17647 USD = 117.647 RSD = 10.588 MAD |
| Leads | 10 demo leads linked to 5 demo campaigns. None converted, so conversion can be shown live |
| Quote PDF | **Generate PDF** on the quote (flow `Cabopol_Generate_Quote_PDF`, class `GenerateQuotePdfAction`) renders the Visualforce page `CabopolQuotePdf` and saves it under the quote's Quote PDFs, where Email Quote can attach it. A4, with the Cabopol logo (static resource `Cabopol_Logo`, the light-mode header logo), customer and tax ID, the sales rep from the deal owner, lines in kg with prices, totals, payment terms, transportation and validity. The footer says the prices are illustrative. The Vigo and 200 t quotes have one PDF each |
| AI email | Default agent `Copilot_for_Salesforce` with the standard draft email action, and two prompt templates: `Cabopol_Sales_Email` (English) and `Cabopol_Sales_Email_PT` (Portuguese) |
| Login page | The right-hand panel shows an image from a small public GitHub Pages repository, `cabopol-login` |

## Deal stages

Cabopol deals use their own **Cabopol Sales Process** on record type `Negocio_Cabopol`. The SDO's other record types keep the original processes, and Discovery stays in the org for them.

Each stage has key fields and a description under Guidance for Success on the Path. Negotiation is not a stage here, because it happens on the quote.

| Stage | Probability | Guidance on the Path |
| --- | --- | --- |
| Qualification | 20% | Confirm the need is real: the application, the expected volume and who decides. Record what you learned in Commercial Assessment, whether it came from a visit, a call or an email. |
| Samples & Approval | 40% | Send samples of the compound and follow the customer's trials. Move on once the customer approves the material for its process. |
| Proposal/Quote | 75% | Build the proposal on a Quote, with New under Products & Quotes: products, quantities and whether the customer needs transportation. Negotiate price, payment terms and delivery on the quote, and press Start Sync so the deal takes its products and value. Move on once the customer accepts. |
| Awaiting Delivery | 90% | The customer accepted the quote. For a supply agreement, press Create Contract, then create one order per shipment from the contract's Orders list: the contract shows how much is ordered, shipped and delivered. For a single delivery, create the order from Orders. The deal closes as Won by itself once everything is delivered. |
| Closed Won | 100% | Everything on the deal was delivered. Invoices and the payment status are followed on the customer. |
| Closed Lost | 0% | Record why the deal was lost in Description: price, material approval or delivery. It helps the next proposal to this customer. |

A deal stays open until everything it sold is delivered, so Closed Won means delivered, and the deal closes by itself (see Contracts and delivery). Samples & Approval only says where a deal stands: there are no sample records behind it. Negotiation stays in the org for the SDO's own process, as does Discovery.

The Deal page's Summary tab has a **Commercial Assessment** section, formerly Visit Report: Decision Maker Present?, Sales Potential, Families Discussed, Recommended Follow-up, and the two transportation fields below.

## Contracts and delivery

Some deals become a supply contract and others don't. A contract says how many tons of each material the customer will take, and the orders placed against it show how much has been ordered, shipped and delivered.

- **Deal to contract:** the standard Contract field on the deal. The **Create Contract** button on the deal (flow `Cabopol_Create_Contract`, class `CreateContractFromDealAction`) creates a Draft contract with one **Contract Line** per material sold in kg, at the deal's tons, links it to the deal, and moves the deal's earlier orders onto it. Activate the contract once signed.
- **Order to contract:** the standard Contract field on the order. An order created from the contract's Orders list, or from a contract deal, gets its deal, contract, price book and currency filled in (`DealDeliveryService.fillOrdersFromDeals`). One order is one shipment.
- **The figures:** `ContractDeliveryService` recalculates a contract whenever one of its orders, or an order product, changes. Per line it stores Ordered (all orders, drafts included), Shipped (Shipped, In Transportation or Delivered) and Delivered (Delivered). Formulas give Remaining to Ship, Over Contract, Not Yet Delivered, % Shipped and a Status. The contract adds the lines up with roll-up summaries and counts its Open Orders (not Delivered). Tons are shown with 1 decimal; orders are in kg. Transportation and products not sold in kg don't count.
- **Over the contract:** a material ordered beyond its contracted tons, sets a warning on the contract and on the order that goes over. A material not in the contract at all gets no contract line and counts in no contract figure; it only warns on its order. Every order warning ends with "Price to agree: outside the contract terms.", because real contracts price extra volume and unlisted materials separately. A contract line with 0 contracted means the material is not in the contract, so a recalculation removes it (`Order.Contract_Warning__c`). Orders are counted in date order, so only the order whose running total passes the contracted tons gets the warning, and earlier orders that fit stay clean. The order page then shows a card with the question **"Do you want to update the products on this Opportunity?"** (flow `Cabopol_Order_Contract_Review`, class `ReviewOrderContractAction`). Yes raises the deal's products and the contract lines by the extra tons, adding a contract line for a material that wasn't in it, and the deal's synced quote follows. No keeps them, and the warning stays. Either answer hides the card, after a page reload, until a new difference appears.
- **No closing with open orders:** the validation rule `Close_Only_Without_Open_Orders` stops a Cabopol deal from being closed, as Won or Lost, while any of its orders is not Delivered (Draft, Shipped or In Transportation), including orders outside its contract. It reads `Opportunity.Open_Orders__c`, which `DealDeliveryService.saveOpenOrders` keeps current from the order trigger. Orders have no Cancelled status, so a lost deal's open orders are delivered or deleted first. Three demo deals have open orders today: the three live contract deals (1, 2 and 3). Three standalone draft orders sit on customers with no deal.
- **Closing the deal:** a Cabopol deal closes as Won by itself, dated that day, once its delivery is complete. With a contract, that means every contracted ton delivered and no open order (`Contract.Delivery_Complete__c`). Without one, its orders must have delivered at least the kg on the deal, with none open. Closing as Won by hand before that is blocked with a message (`CabopolOpportunityTrigger`); for a contract deal, setting the contract to Contract Expired, Contract Terminated or Canceled allows it. Closing as Lost is always allowed.
- **Mark as Delivered:** a button on the order (flow `Cabopol_Mark_Order_Delivered`), and on each open order in the deal's panel, that sets it to Delivered. In real use the order system sends deliveries through an integration; the buttons simulate that in the demo.
- **Shipped and Delivered dates:** `Order.Shipped_Date__c` and `Order.Delivered_Date__c`, filled with today's date by `OrderDatesService` when the status moves to Shipped, In Transportation or Delivered (Shipped Date) or to Delivered (Delivered Date). A date already filled in is kept, so an integration can send its own. Moving the status back clears them. They show on the order page, the contract's Orders list and the deal's panel.

### Contract and Orders panel on the deal

The LWC `cabopolDealDelivery` with its controller `DealDeliveryPanelController` sits in the deal's right column, where Files used to be. Files moved to the end of the Products & Quotes tab, and the deal's Orders related list was removed because the panel replaces it. The panel shows:

- **The contract:** number (opens it), status and dates. A deal without a contract says so, and its orders count against the deal.
- **Delivery progress:** one bar with delivered, shipped-but-on-the-way and striped pending segments, and the tons shipped, delivered, still to ship and pending. Pending means ordered in draft orders but not shipped, following Manufacturing Cloud, which counts only activated orders as actuals. It is hidden while there is nothing to measure.
- **The contract warning**, when an order goes over.
- **By material:** shipped against contracted tons per contract line, with the pending tons under it.
- **Orders:** one card per order, newest first, with its status, amount, materials, the Ordered, Shipped and Delivered dates, its warning, and a **Mark as Delivered** button while it is open. Delivering the last open contract order closes the deal as Won, and the panel says so.
- **Contract orders and Outside the contract:** on a contract deal, orders are split into two sections. An order on the deal without that contract goes under **Outside the contract**, marked "Not counted in the contract. Priced outside the contract terms, so the price is still to agree.": a one-off order for a material the contract doesn't cover. A material not in the contract that sits on a contract order is listed there too, with a link to its order, until Yes adds it to the contract. New Shipment still creates orders at the deal's price; when one goes over the contract, its message says the price of the extra tons is still to agree. It counts in no contract figure and raises no contract warning, but while it is open the deal can't close. An order created on a contract deal takes the contract automatically, so an order outside it is created without the deal and linked afterwards, or has its Contract cleared while it is Draft.
- **New Shipment** (header button): only while the deal is open at Awaiting Delivery. It asks for a material from the deal's kg products, the tons and a shipping date, and creates a Draft order at the deal's unit price, against the contract when there is one. A shipping date before the contract starts is refused.

The demo has 6 contract deals, built by `scripts/cabopol/build_contract_demo.py` through the same code as the button:

| Contract | Customer | Contracted | Shipped | Delivered | State |
| --- | --- | --- | --- | --- | --- |
| Finished 2025, Contract Expired | Cabos Atlântico Demo (EUR) | 35 t | 35 t | 35 t | Complete; deal Closed Won |
| Finished 2025, Contract Expired | AutoDelovi Demo (RSD) | 41 t | 41 t | 41 t | Complete; deal Closed Won |
| Finished 2025, Contract Expired | Composants Rif Demo (MAD) | 34 t | 34 t | 34 t | Complete; deal Closed Won |
| Live, Activated | Fios do Vouga Demo (EUR) | 200 t | 50 t | 35 t | 150 t to ship; one order in transportation, one draft |
| Live, Activated | Obuća Zlatibor Demo (RSD) | 60 t | 30 t | 20 t | 30 t to ship; one order shipped |
| Live, Activated | Plastiques Souss Demo (MAD) | 48 t | 44 t | 24 t | A draft order goes 8 t over on R-Sofiprime: only that order shows the warning and the question. A separate draft order for Sofiprime TEC, which is not in the contract, sits on the deal outside the contract. |

The live deals sit at Awaiting Delivery with their quotes Accepted and synced; their quantities were raised to contract volumes, so their amounts grew (EUR 424,000, RSD 14,470,800 and MAD 813,120); on 2026-11-09 the EUR and MAD ones gained their transportation line, to EUR 426,537.50 and MAD 830,048. The finished contracts reuse a 2025 won deal and its single delivered order. Every other deal has its own order and no contract.

## Transportation

Transportation happens on the **Quote**, and reaches the deal through Salesforce's standard quote sync.

1. On a quote, the rep sets **Transportation Needed?** to Yes.
2. `QuoteTransportationService` adds one line of the **Transportation** product (`DEMO-TRANSPORT`, family Service, unit Order), priced from the weight of the quote's kg products and the delivery location. It writes the working in **Transportation Calculation**.
3. The rep presses **Start Sync** on the quote. This replaces the deal's products with the quote's.
4. From then on, changes follow on both sides. Two formula fields on the deal, `Quote_Transportation_Needed__c` and `Quote_Transportation_Calculation__c`, read the synced quote, so they are read-only by nature.

Choosing No removes the line. Changing the weight or the quote's delivery address recalculates it. A price typed by hand on the line stays until one of those changes. If the delivery country has no rate, the save is blocked with a message. A new quote inherits the answer shown on the deal.

The triggers are `CabopolQuoteTrigger` and `CabopolQuoteLineItemTrigger`. Rates are in [transportation-rates.md](transportation-rates.md).

**Every deal with an order has an answer** (since 2026-11-09, at the project owner's request). A quote can't be accepted without one (`Transportation_Before_Accepting`), so new deals with orders always get it.

| Deals | Answer | Effect |
| --- | --- | --- |
| The 120 won deals with orders | No | Each got an accepted, synced quote with its products (`scripts/cabopol/add_quote_history.py`), so no past amount, report or invoice changed |
| Live contract deal, Fios do Vouga Demo (Águeda) | Yes | EUR 2,537.50 for 200 t, 8 full trucks and a part load from Porto de Mós |
| Live contract deal, Plastiques Souss Demo (Agadir) | Yes | MAD 16,928 for 48 t, 2 full trucks from Tangier |
| Live contract deal, Obuća Zlatibor Demo (Čačak) | No | The customer collects |
| `Quote R-Sofiprime - Demo`, Componentes Rías Demo in Vigo | Yes | EUR 549.14 of EUR 24,549.14. Its deal is at Proposal/Quote, with no order yet |

Deals without an order and without an answered synced quote still show the two formula fields blank.

## Quotes: approval, and the orders they create

Research behind these choices: `reports/Quote to order and contract.md`.

### Approval

A Cabopol quote needs approval when its total in EUR is **500,000 or more**, or its **discount is above 5%**.

- **The figures:** `Total_EUR__c` converts the total at the org's currency rates, so RSD and MAD quotes meet the same limit (about RSD 58.8 million or MAD 5.3 million). `Requires_Approval__c` holds the rule, and `Approval_Status__c` shows Not needed, Required or Approved. The limits are in the `Default` record of `Cabopol_Quote_Approval__mdt`, which the Apex reads; the formula has the same two numbers written in (see [org-change-rules.md](org-change-rules.md)).
- **Needs Review by itself:** `QuoteApprovalService` moves a Draft, Approved or Presented quote to **Needs Review** when it crosses a limit without a valid approval, and back to Draft when it no longer needs one.
- **The approval:** the classic approval process `Cabopol_Quote_Approval` (Submit for Approval on the quote) sends the request to the **submitter's manager**. The demo sales rep's manager is the approving teammate, set on the user in the org, so no username sits in the metadata. Submitting sets In Review; approving sets Approved, ticks `Approval_Granted__c` and stores the approved total and discount; rejecting sets Rejected. An approval only counts while the total and discount stay as approved (`Approval_Valid__c`); any change needs a new one. It runs before the SDO's `Quote Discount Approval`, which was moved to second place.
- **What waits for approval:** validation rules stop a quote that needs approval from being set to Approved, Presented or Accepted, and stop Approval Granted being ticked by hand. On the page, Generate PDF and Start Sync only show once approval is not needed or granted. Every demo user is an administrator except the sales rep, so the rules, not the record lock, do the blocking; the process doesn't lock the record after approval.
- **The stage bar:** a Path on quote Status (`Cabopol_Quote`), with key fields and guidance for each status, and Approval History on the right of the page.

### Orders come from quotes

- **Accepting the synced quote** creates what it sold (`QuoteOrderService`, from `CabopolQuoteTrigger`). Only the synced quote can be accepted (`Accept_Only_Synced_Quote`).
  - **One-off order** (`Order_Type__c`, the default): a Draft order with the quote's products at their net prices, linked to the quote (`Order.Quote__c`) and to the quote's or the deal's contract, starting on the Requested Delivery Date (today if blank). A date outside the contract is refused with a message.
  - **Supply contract:** a Draft contract from the quote's Contract Start Date and Term, through the same code as Create Contract. Its shipments are then call-offs created with New Shipment, which carry the synced quote.
  - The quote is ticked `Converted__c` and stays Accepted (`Keep_Accepted_Once_Converted`); the deal moves to Awaiting Delivery. Orders are never Activated.
- **No order without a quote:** the validation rule `Order_From_Quote` refuses a new order on a Cabopol customer or deal without a quote, unless `Order_Source__c` is Integration, which stands for the order system. Order Source is Quote, Shipment or Integration. A call-off needs no quote of its own: an order created on a contract (New Shipment, or the standard New on the contract's Orders list) takes the contract deal's synced quote and Shipment by itself (`DealDeliveryService.fillOrdersFromDeals`). It is refused only if that deal has no synced quote. On the demo data every order on a deal carries that deal's synced quote: 12 call-offs on contracts are Shipment and 118 orders are Quote. The 3 orders with no deal are Integration.

## Demo users

Every login is a System Administrator except **Bill South**, an SDO user on the SDO-Sales profile who plays the sales rep. He has the `Cabopol Demo` permission set (objects, fields, Run Flows and the Cabopol classes), is in the public group **Cabopol Demo Team**, which the sharing rule `Cabopol_Deals_To_Demo_Team` gives edit access to every Cabopol deal (opportunities are Private here; quotes follow their deal), and his manager is the approving teammate. His display currency is EUR.

## Cabopol Insights (CRM Analytics)

The **Insights** tab in the Cabopol app (app page `Cabopol_Insights`) shows the CRM Analytics dashboard **Cabopol_Insights** full width, in the same one-region layout as the SDO's Tableau Insights page. That SDO page was never connected to a Tableau site, and Tableau Next would need Data Cloud, which is off, so CRM Analytics was used. Research behind it: `reports/CRM Analytics dashboard practices.md`.

- **Pages:** Sales and pipeline, Contracts and delivery, Finance, Quotes. Each has page links, a title, Customer and Country selectors that filter every widget on every page, 4 KPIs (EUR shown as €, tons as t, win rate as %) and 4 charts. Fictitious data, amounts converted to EUR.
- **Data:** `CabopolAnalyticsDatasets` builds 7 datasets from the Cabopol records (deals, won sales lines, orders, contract lines, invoices, account statement, quotes), converts amounts to EUR at the org's rates, and uploads them with the External Data API into the CRM Analytics app **Cabopol**. `CabopolAnalyticsRefreshJob` refreshes them every 3 hours (scheduled job "Cabopol Insights refresh"); run `CabopolAnalyticsDatasets.refresh()` for an immediate refresh.
- **Who sees it:** the app is shared as Viewer with all internal users. CRM Analytics Plus: Admin for the project owner, User for Bill South and the two teammates. The datasets have no row-level security: every viewer sees all Cabopol rows, which matches the rep's edit access to every Cabopol deal.
- **In the repository:** `cabopol-app/main/default/wave/` holds the app, the dashboard and the 7 dataset definitions (data never deploys). The dashboard was built through the Analytics REST API and retrieved; Salesforce says hand-editing `.wdash` files is unsupported.

## AI sales email

Draft with AI offers two prompt templates: **Cabopol Sales Email (English)** (`Cabopol_Sales_Email`) and **Cabopol Sales Email (Português)** (`Cabopol_Sales_Email_PT`), with the same rules written natively in each language. The rep picks one per email. Both were tested on a demo contact: the Portuguese one opens "Bom dia," with the first name and keeps gender-neutral wording.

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

## AI account summary: built by a teammate

A teammate built this. It was deployed to the org on 2026-11-06 and is **switched on**, through the `Default` record of `Cabopol_AI_Summary_Config__mdt`. Until 2026-11-09 every run ended in Error, because the job called the prompt template with an application name Salesforce doesn't register. That one line now uses `PromptTemplateGenerationsInvocable`, at the project owner's request, and all 15 demo customers have a summary (status Updated) on the Summary tab.

It consists of the `CabopolAISummary*` classes, 13 `CabopolAI_*` triggers on the related objects, 4 `AI_*` fields on Account, a prompt template `Cabopol_Account_AI_Summary`, and an AI Summary section on Customer 360. When a related record changes, it queues a new summary for that customer. The repository holds a snapshot of this work. Leave it to its owner, and see the data-change warning in [org-change-rules.md](org-change-rules.md).

## Demo data

| Record | Count |
| --- | --- |
| Customers | 15: 5 in EUR (4 Portugal, 1 Spain), 5 in RSD (Serbia), 5 in MAD (Morocco) |
| Products | 20 compounds, plus Transportation |
| Deals | 192 demo deals, plus 1 made by a teammate that is not in the manifest |
| Orders | 133: 124 Delivered, 1 Shipped, 2 In Transportation and 6 Draft. 9 belong to the live contracts, and 1 sits on the MAD contract deal outside its contract. Every shipped order has a Shipped Date and every delivered one a Delivered Date: on the demo data, shipped is the order date plus 1 day and delivered is shipped plus 2 |
| Invoices | 120: 60 in 2025 and 60 in 2026 through October |
| Quotes | 142: the 20 first ones, 120 accepted quotes behind the won deals (one per deal, synced, Transportation Needed = No, marked Converted), plus two 2027 volume quotes around the approval limit: MAD 5,446,560 (about EUR 514,400, Needs Review) and EUR 471,705 (no approval needed) |
| Contracts | 6, with 9 contract lines |

Cabopol deals by stage: Qualification 8, Samples & Approval 3, Proposal/Quote 17, Awaiting Delivery 3, Closed Won 120, Closed Lost 42.

Each customer also has 2 contacts, account statement entries, 1 case and tasks. The 9 orders on the live contracts, and the order outside the MAD contract, have no invoices yet. A teammate's 5 tasks on demo customers are also not in the manifest.

## Tests

On 2026-11-09 the full run of the nine Cabopol test classes (adding `QuoteOrderServiceTest` and `QuoteApprovalServiceTest` to the seven below) gave 157 of 157, 158 of 158 after the transportation acceptance rule, and 160 of 160 after orders on a contract took the contract quote by themselves. Before that, after the quote approval and orders from quotes, the five affected classes (`QuoteOrderServiceTest`, `QuoteApprovalServiceTest`, `DealDeliveryPanelControllerTest`, `ContractDeliveryServiceTest`, `QuoteTransportationServiceTest`) gave 113 of 113, with 92-100% coverage on the new quote classes and trigger. The approval test submits as a rep and approves as the rep's manager through the real approval process. Earlier, the last run of the seven Cabopol test classes (`ContractDeliveryServiceTest`, `DealDeliveryPanelControllerTest`, `CabopolQuotePdfTest`, `QuoteTransportationServiceTest`, `AccountPaymentStatusServiceTest`, `CabopolHomeControllerTest` and `CabopolAISummaryTest`), on 2026-11-09, gave 129 of 129 passing. Tests for orders outside the contract, pending tons and the price note were added afterwards; the panel and contract classes then gave 56 of 56, with 95-99% coverage on the panel, contract and contract setup classes. Coverage is 98-100% on the contract, delivery, order date, transportation and PDF classes and the order trigger, and 94% on `DealDeliveryPanelController`. The earlier 10 acceptance criteria (A01 to A10) passed on the rebuilt data.

The panel was used on the real demo data in a headless browser: New Shipment created a 1 t draft order on the EUR contract, and Mark as Delivered on it moved the contract from 70 to 71 t ordered, 50 to 51 t shipped and 35 to 36 t delivered, and filled both dates. That order was then deleted, and the contract went back to 70, 50 and 35 t with the deal still at Awaiting Delivery.

Contract behaviour was also checked on the real demo data in rolled-back transactions: answering Yes on the MAD order raised the deal, its synced quote and the contract and cleared the warning; a manual win was blocked; delivering the last 30 t on the RSD contract closed its deal as Won; deleting a contract works. The start of the sync was confirmed by the project owner in a real browser. Recalculation on a synced quote was checked in a rolled-back transaction: changing the weight updates both sides, and No removes the line from both.
