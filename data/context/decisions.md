# Decisions and why

As of 2026-11-07. Unless a line says otherwise, the project owner made or approved the decision. Items still awaiting confirmation are in [open-items.md](open-items.md).

## Foundations

| Decision | Why |
| --- | --- |
| Adapt the existing SDO org, and leave its components in place | It is what the project had. Dependencies across its packages make removals risky, and nothing proved they were safe to remove |
| New metadata only in `cabopol-app`, with `force-app` out of `packageDirectories` | `force-app` is a 123 MB copy of the whole org. Taking it out means it can't be deployed by mistake |
| Full adaptation to Cabopol instead of standard fields only | The demo has to speak Cabopol's language: sectors, applications, families |
| Keep Portuguese API names when moving the demo to English | Reports, scripts and data depend on them, and users only see labels |
| Run the demo in English, covering screens, data, AI emails and logins | The team's decision for the audience. It was first built in Portuguese. `pt_PT` translations remain, unused |
| Translate in place rather than delete and reload | A teammate's deal and tasks sit on demo customers and aren't in the removal list |
| The demo only uses administrators | So no sharing rules or limited-profile tests are needed. Opportunity and Task are private in the org, so a non-admin would need rules |
| EUR as corporate currency, with RSD and MAD active | Set by a teammate, to match Cabopol's markets. Rates keep the same proportions |
| Project owner's login stays in dark mode | Personal choice. Components must stay readable in it |

## Data

| Decision | Why |
| --- | --- |
| Custom objects for invoices and account statements | Standard Invoice doesn't allow creating records directly, and standard Payment brings payment gateway fields |
| 15 customers, 5 per currency, billing for 2025 and 2026 | Reports need a year-on-year comparison, and each currency needs a real set of customers |
| Illustrative prices, marked as unofficial | Cabopol publishes none |
| Orders are never Activated | So the `RC_` flows that create assets and billing never fire. Orders without a contract were checked on 2026-11-07: changing their status or clearing their contract creates no contract and no asset |
| 10 demo leads linked to campaigns | To show where a lead came from |

## Customer view and reports

| Decision | Why |
| --- | --- |
| LWC for the indicators, report charts for the Reports tab | Numeric indicators split by currency have no direct answer in a report chart. Standard dashboards can't filter by the open record, and report charts can |
| Report charts in tabs on the Home page rather than a dashboard | A teammate's build, by currency and period |

## Payment status

| Decision | Why |
| --- | --- |
| Status comes from the account statement, by trigger | The statement is linked by lookup, so a roll-up summary isn't available |
| Single dots with the labels Up to date, Payment pending and Overdue | The project owner asked for single dots and corporate wording rather than their first suggested labels |
| Oldest due date stored, status worked out by formula | The dot turns red when the date passes, with no scheduled job |
| Separate fields rather than one line of text | Proper currency format, and reports can sort and total them |
| Open Amount isn't split into overdue and not yet due | A stored split would go stale as soon as a date passes |
| Days Overdue off the panel | The project owner's team removed it deliberately. The field remains for the list views and report |

## Deals and stages

| Decision | Why |
| --- | --- |
| Opportunity is the centre piece of the demo | The project owner's framing |
| Visit Report renamed Commercial Assessment | The information may not come from a visit |
| Samples & Approval replaces Discovery | Discovery didn't fit the business, and no Cabopol deal used it. Compound customers usually test a material before buying. That is the industry's general practice, not something Cabopol confirmed |
| Samples & Approval sits before Proposal/Quote | As proposed, and the project owner accepted the stage. Whether Cabopol samples before quoting isn't confirmed |
| Awaiting Delivery replaces Negotiation | Negotiation happens on the quote, so it duplicated Proposal/Quote. The project owner proposed "Waiting Delivery", and this is the same idea in standard English. An earlier name, Order & Delivery, lasted one day and still shows in the Stage History of 3 demo deals |
| A deal stays open until the order is delivered | Confirmed by the project owner. Closed Won means delivered, so forecasts and win dates follow delivery. The existing won deals already have Delivered or Shipped orders |
| The 10 Negotiation deals: 7 to Proposal/Quote with quotes In Review, 3 to Awaiting Delivery with quotes Accepted, one per currency | A quote still under review is still being negotiated, and the new stage needs examples. Demo orders weren't added, so an order can be created live |
| A separate Cabopol Sales Process | So the SDO's own deals keep their stages |
| The stage is a status only, with no sample records | The Roadmap leaves sample, approval and production records out of scope |
| A description on each stage, through Path key fields and Guidance for Success | The pattern the project owner set on their LOBAUTO project |
| Probabilities stay at 20%, 40%, 75% and 90% | The project owner's decision, after a suggestion to lower Proposal/Quote to 60% |
| Transportation is not its own stage | Awaiting Delivery covers that period, and an In Transportation order status follows the detail |

## Contracts and delivery

| Decision | Why |
| --- | --- |
| Some deals have a supply contract and others don't, linked by the standard Contract field on the deal | The project owner's requirement. The standard field already exists, and blank simply means no contract |
| One Contract Line per material, with the tons typed in | A single total can't tell which material the shipped tons were when a contract covers two. Standard contract line items only work on Service Contracts |
| Ordered, Shipped and Delivered calculated by Apex from the orders, summed on the contract by roll-ups | Orders link to the contract by lookup and are matched by material, so a standard roll-up can't do it. Storing the figures lets reports and lists use them |
| Shipped means Shipped, In Transportation or Delivered; drafts only count as ordered | The project owner's answer |
| One order is one shipment | It keeps the figures simple. A partial shipment is entered as its own order |
| A deal stays open until all of it is delivered, then closes as Won by itself, dated that day | The project owner's rule. Closing as Won by hand earlier is blocked; an ended contract (expired, terminated or canceled) allows it, so a contract the customer stops early can still be closed |
| A validation rule stops a Cabopol deal closing, Won or Lost, while any order is not Delivered | The project owner's request and choice (Won and Lost, every order counts, including orders outside the contract). Orders don't roll up to the opportunity, so an Open Orders count kept by the order trigger feeds the rule, the standard pattern. The Apex win check stays for undelivered tons and skips deals with open orders, so only one message shows |
| The automatic close as Won waits for orders outside the contract too | Follows from the rule above. It reverses the earlier choice that orders outside the contract don't hold the deal open |
| Deals without a contract follow the same rule: they close once their orders have delivered the kg on the deal | The project owner chose "same rule" |
| Going over the contract shows a warning and a question, rather than blocking the order | The project owner's choice: real deliveries often run slightly over |
| The question is a screen flow card on the order page, shown only while there is an unanswered difference | A record page flow with a visibility rule is a standard Salesforce pattern, and the card appears without anyone having to look for a button |
| Yes updates both the deal and the contract, and the synced quote follows | The project owner's choice. Updating only the deal would leave the contract warning on |
| The demo has 6 contract deals: per currency one finished 2025 contract and one live one | The project owner's choice. The live ones reuse the 3 Awaiting Delivery deals, raised to contract volumes (200 t in EUR, matching the project owner's example); the finished ones reuse a large 2025 won deal and its delivered order, so no invoices had to change |
| The 16 generic demo contracts were deleted and every demo order unlinked | The project owner wanted all records built on the new structure, and the generic contracts held no quantities |
| Shipped demo orders on won deals were set to Delivered | A won deal must now be fully delivered. Moving those deals back to Awaiting Delivery would have changed won counts in the home page reports |
| Tons shown with 1 decimal | 3 decimals read like thousands in the Portuguese number format ("200,000") |
| A Mark as Delivered button on orders | Orders really come from Cabopol's order system through an integration; the button simulates that system closing an order in the demo |
| A Contract and Orders panel (LWC) in the deal's right column, in place of Files | The project owner's request, so the demo runs from the deal without opening each order |
| Files moved to the Products & Quotes tab, and the deal's Orders related list removed | The project owner's choice. The panel lists the same orders with more detail, so the list was a duplicate |
| Mark as Delivered is the only button on an order card | The project owner chose it over a button that moves the order to its next status. It matches what the integration does: report a delivery |
| A New Shipment button on the panel, only while the deal is at Awaiting Delivery | The project owner asked for it. Earlier stages have no accepted quote to ship, and a closed deal has nothing left to ship |
| New Shipment creates a Draft order for one material, at the deal's unit price | One order is one shipment. Draft keeps it out of Shipped until it really leaves, and the deal's price keeps the amount in step with what was sold |
| Shipped and Delivered dates on the order, filled when the status changes | The project owner asked for shipping dates in the panel. Stamping them from the status needs no extra step in the demo, and a date that is already filled is kept so a real integration can send its own |
| Orders outside the contract get their own section in the panel, and count in no contract figure | The project owner's choice. Real supply contracts exclude unlisted materials, which are sold separately at their own price, and order systems keep the contract link per line. See `reports/Orders outside supply contracts.md` |
| A material not in the contract gets no contract line, and is listed under Outside the contract until Yes adds it | Suggested by the research report and approved by the project owner. A 0 t contract line made an unlisted material look part of the contract |
| Warnings and the Outside the contract section say the price is to agree, outside the contract terms; prices themselves are not changed | Suggested by the research report and approved by the project owner. Real contracts price extra volume and unlisted grades separately. The demo has no real price to use, so it labels the price instead of inventing one |
| Draft tons show as pending, apart from shipped | Suggested by the research report and approved by the project owner. Manufacturing Cloud counts only activated orders as actuals |
| The MAD demo order was split: R-Sofiprime 12 t stays on the contract (8 t over), Sofiprime TEC 4 t became its own order outside it | The project owner's choice. Mixing a material not in the contract into a contract order made the contract list it and report "over by 12 t" |
| Contract warnings go only on the order that goes over, counting orders in date order | With every order of the material warned, delivered orders that fitted the contract showed a warning, which is wrong and confusing in the panel |

## Cabopol Insights

| Decision | Why |
| --- | --- |
| CRM Analytics, not Tableau Cloud or Tableau Next | The SDO's Tableau page had no site or connection behind it, and Tableau Next needs Data Cloud, which is off and can't be switched off again. The project owner chose CRM Analytics |
| Datasets built by Apex and uploaded with the External Data API | Legacy dataflows are off, recipes need object sync set up in the browser, and Apex converts to EUR at the org's rates. The research found its limits far from binding |
| Refresh every 3 hours | Each run uses one of 50 External Data jobs per dataset per day on a shared org |
| Customer and Country selectors through selection bindings | They filter every dataset reliably; whether SAQL steps take filters from connected datasets was unconfirmed |
| No row-level security on the datasets | The demo rep already has edit access to every Cabopol deal, so restricting the analytics would show less than the CRM |
| One fixed light theme | CRM Analytics has no official dark mode; the dashboard is light inside a dark Lightning screen |
| App page with the dashboard component by developer name | No record id in the repository, and it survives a deploy to another org |

## AI sales email

| Decision | Why |
| --- | --- |
| Two templates, English and Portuguese, chosen by the rep | The project owner's choice, over automatic language by country or both languages in one email |

## Quote approval

| Decision | Why |
| --- | --- |
| Approval at EUR 500,000 or more, or a discount above 5% | The project owner's rule |
| The total is converted to EUR before comparing | Quotes are also in RSD and MAD; the limit is in EUR |
| The submitter's manager approves, and the sales rep's manager is the approving teammate | The project owner named the approver and the rep. Naming the approver in the approval process would put a username in the repository, which the project rules forbid; the manager field keeps it in the org. No queue, as the project owner said |
| Classic approval process, not Flow approvals | Suggested by the research and approved: it deploys as one file, can be tested in Apex, and matches the SDO's existing quote approval |
| Validation rules and page visibility do the blocking, not the record lock | Administrators can edit locked records, and almost every demo user is one |
| An approval counts only for the total and discount it approved | So a quote can't be approved small and then grown |
| The new approval runs before the SDO's Quote Discount Approval | Only the first matching process runs. Moving the SDO process to second place was approved with the research recommendations |
| A Path on quote Status, with guidance per status | The project owner asked for a stage bar on quotes, in the same style as the deal's Path |

## Orders from quotes

| Decision | Why |
| --- | --- |
| Every order traces back to an accepted quote, but a supply contract's shipments are call-offs, not new quotes | The project owner wants every order to come through quotes. The research found no supplier or ERP that issues a quote per call-off, so a supply quote creates the contract and its call-offs carry that quote |
| Accepting the synced quote creates the order or contract, and only the synced quote can be accepted | The deal mirrors the synced quote, so they can't disagree |
| Orders are created as Draft, never Activated | Activation fires the SDO's RC_ asset and billing flows |
| An order created on a contract takes the contract deal's synced quote by itself | The project owner asked for the standard New on a contract's Orders list to work: the contract already holds the agreed volumes and prices, so a call-off needs no new quote |
| A validation rule requires a quote on new Cabopol orders, with an Integration exemption | The project owner's rule, while orders from the real order system still have a way in |
| The deal moves to Awaiting Delivery when its quote is accepted | The Path already says to move on once the customer accepts |

## Demo users

| Decision | Why |
| --- | --- |
| Bill South, an SDO-Sales user, is the demo sales rep | The project owner's choice |
| A permission set, a public group and a criteria sharing rule give him the demo | Opportunities are Private in this org; the group keeps membership out of the metadata |

## Quote PDF

| Decision | Why |
| --- | --- |
| A Visualforce page rendered as PDF, saved as a Quote PDF by a button | Quote templates can't be deployed as metadata, and a Visualforce page gives full control of the layout. Saving it as a Quote PDF lets the standard Email Quote button send it |
| The light-mode Cabopol logo already in the org | The project owner's choice. It is the logo the header shows in light mode |
| Only Cabopol's name and website, no address | The project owner didn't ask for the address; it is easy to add |
| A discreet footer: "Demonstration document: prices are illustrative and are not an offer from Cabopol" | Approved by the project owner. The project rules say demo prices must never look official |
| Numbers as 1 234,56 and dates as dd/mm/yyyy | Matches Portugal, Serbia and Morocco, whatever the user's own locale |

## Transportation

| Decision | Why |
| --- | --- |
| Transportation happens on the Quote, then syncs to the deal | The project owner's decision. The quote is where the proposal is built. A first version on the deal was built and replaced the same day |
| Salesforce's standard Start Sync, not a custom button or automatic sync | It works in a real browser, and it leaves the rep to decide which quote the deal follows. On LOBAUTO, sync was dropped because it deleted deal lines tied to reserved vehicles. Cabopol's lines aren't tied to anything, so that risk doesn't apply |
| Yes adds the product automatically, priced from weight and location | The project owner's request |
| "Order" taken to mean the kg of products on the quote, not the Order object | The quote exists before any order |
| Formula fields on the deal for the answer and calculation | Truly read-only and always in step, with no copying code. An editable copy looked like it did something and didn't |
| Rates in custom metadata | They can be changed in Setup without a deploy, and they deploy with the project |
| Rates by city, falling back to a country average | The project owner asked for location, and most demo customers are in cities with a rate |
| At first only one demo quote used it; since 2026-11-09 every deal with an order has an answer | The project owner first asked for one demo, then for every deal with an order to show the field |
| Won deals got an accepted, synced quote with the answer No, rather than an answer field on the deal | The project owner's choice. The deal keeps mirroring its synced quote, every historic order now traces back to a quote, and No leaves past amounts, reports and invoices as they were |
| The live contract deals got a real answer per customer, two Yes and one No | The project owner's choice. Fictitious: delivered to Águeda and Agadir, collected in Čačak |
| A quote can't be accepted without a transportation answer | Keeps every future deal with an order answered |
| Public benchmarks as rates | The project owner asked for the most realistic figures available. Sources and limits are in [transportation-rates.md](transportation-rates.md) |

## Other

| Decision | Why |
| --- | --- |
| Login panel served from a public GitHub Pages page | Cabopol's website refuses to be framed (X-Frame-Options), and Trusted URLs can't change that. Delete the repository after the demo |
| Standard features for AI email drafting, with no Apex | Enough for the need |
| Agent activated in Setup despite Salesforce's warnings | The CLI can't activate the default agent. The warnings were not resolved, and the test send worked |
| `data/context/` and `AGENTS.md` hold the project context | So anyone can pick up the work without old conversations. The tutor document is on hold |
