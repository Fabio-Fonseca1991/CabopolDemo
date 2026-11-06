# Decisions and why

As of 2026-11-06. Unless a line says otherwise, the project owner made or approved the decision. Items still awaiting confirmation are in [open-items.md](open-items.md).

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
| Orders stay Delivered, Shipped or Draft, each with a contract | So the `RC_` flows never fire |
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
| Only one demo quote uses it | The project owner asked for one, so the demo's totals barely move |
| Public benchmarks as rates | The project owner asked for the most realistic figures available. Sources and limits are in [transportation-rates.md](transportation-rates.md) |

## Other

| Decision | Why |
| --- | --- |
| Login panel served from a public GitHub Pages page | Cabopol's website refuses to be framed (X-Frame-Options), and Trusted URLs can't change that. Delete the repository after the demo |
| Standard features for AI email drafting, with no Apex | Enough for the need |
| Agent activated in Setup despite Salesforce's warnings | The CLI can't activate the default agent. The warnings were not resolved, and the test send worked |
| `data/context/` and `AGENTS.md` hold the project context | So anyone can pick up the work without old conversations. The tutor document is on hold |
