# Quote to order to contract in Salesforce CPQ, Revenue Cloud Advanced and Manufacturing Cloud

Research date: 2026-11-09. Sources are mostly Trailhead, Salesforce product pages, Salesforce Help search snippets (help.salesforce.com and developer.salesforce.com pages returned 403 or a blank loading page when fetched, so some help-page facts come from search result snippets and are flagged as such), Salesforce Ben and partner blogs.

## Salesforce CPQ: Ordered checkbox, order generation, Contracted checkbox, amendments and renewals, one-off goods

### Takeaway
In CPQ, ticking **Ordered** on the primary quote (or on its opportunity) creates one order with one order product per quote line. Optional settings split it into several orders, by quote line group or by any quote line field, or let reps create orders by hand for some of the lines or some of the quantity. Ticking **Contracted** on the order (or opportunity) creates a standard Contract with Subscription records, plus Assets for non-subscription lines. Amendments and renewals start from that Contract and create new quotes and orders against it. The contract half of CPQ is built around subscriptions. One-off goods can be quoted and ordered, but they are left out of contracts by default and become assets only if Asset Conversion is set.

### Cited Findings
**Ordered checkbox and the primary quote**
- "Checking the Ordered checkbox is the easiest way to generate an order with Salesforce CPQ." The opportunity has its own Ordered checkbox that does the same thing, with the same prerequisites. — [Trailhead: Generate Your First Order](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-your-first-order)
- Only a quote with **Primary** checked can generate an order, and only one quote per opportunity can be Primary. — [Trailhead: Generate Your First Order](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-your-first-order)
- Optional package setting **Require Approved Quote** (Installed Packages > Salesforce CPQ > Configure > Order tab): when it is on, order generation fails with an error unless the primary quote's status is Approved. — [Trailhead: Generate Your First Order](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-your-first-order)
- The order gets the Account, Start Date and Shipping Address filled in. CPQ creates **one order product per quote line** and copies quantity, pricing and start date. Usage-based products also get Order Product Consumption Schedules. — [Trailhead: Generate Your First Order](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-your-first-order)
- A package setting, **Create Orders Without Opportunities** (Orders tab), lets orders be created when there is no opportunity. — Trailhead order-generation module, as summarised in a search result; not confirmed on a fetched page.

**One order or many (split by group, field, quantity or date)**
- Prerequisite for multiple orders: the package setting **Allow Multiple Orders** (Order tab). — [Trailhead: Generate Multiple Orders from a Single Quote](https://trailhead.salesforce.com/de/content/learn/modules/salesforce-cpq-order-generation/generate-multiple-orders-from-a-single-quote)
- Manual split: the **Create Order** button lets the user set the order start date and pick which quote lines become order products. The **Edit Order Products** button adds or removes lines on an order that is not yet activated. — [Trailhead: Generate Multiple Orders from a Single Quote](https://trailhead.salesforce.com/de/content/learn/modules/salesforce-cpq-order-generation/generate-multiple-orders-from-a-single-quote)
- Partial quantities: a user can order part of a line, for example 20 of 100 boxes. CPQ then shows the rest as **Available Quantity** for later orders and gives a validation error if more is entered than is available. — [Trailhead: Generate Multiple Orders from a Single Quote](https://trailhead.salesforce.com/de/content/learn/modules/salesforce-cpq-order-generation/generate-multiple-orders-from-a-single-quote)
- Ticking Ordered on a quote that is already partly ordered creates one order with only the lines not yet ordered. Trailhead says to use it once, for the final batch. — [Trailhead: Generate Multiple Orders from a Single Quote](https://trailhead.salesforce.com/de/content/learn/modules/salesforce-cpq-order-generation/generate-multiple-orders-from-a-single-quote)
- Bundle components must go on the same order as their parent, and a Percent of Total line stays with the lines it is calculated from. — [Trailhead: Generate Multiple Orders from a Single Quote](https://trailhead.salesforce.com/de/content/learn/modules/salesforce-cpq-order-generation/generate-multiple-orders-from-a-single-quote)
- Dates: the **Default Order Start Date** setting (Quote Start Date, Today, or None to use the Order Management Plugin) sets the order start date when Ordered is used. Order product start dates are worked out from the quote line dates, so the original gaps between lines are kept, and no order product can start before the Order Start Date. — [Trailhead: Generate Multiple Orders from a Single Quote](https://trailhead.salesforce.com/de/content/learn/modules/salesforce-cpq-order-generation/generate-multiple-orders-from-a-single-quote)
- Automatic split, triggered by Ordered: (1) **Order By Quote Line Group** on the quote creates one order per group. (2) The quote's **Order By** picklist takes a quote line field's API name (for example `SBQQ__ProductFamily__c`) and creates one order per value of that field. Used together, they create one order per group and value combination. Lines with a blank value go into one catch-all order. The unit does not cover splitting by date. — [Trailhead: Automatically Split a Quote into Multiple Orders](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/automatically-split-a-quote-into-multiple-orders)

**Contracted checkbox and Contract creation**
- A Contract is created from an Order by ticking **Contracted** on the Order, or straight from the Opportunity by ticking Contracted there. Which one to use depends on whether Orders are in use at all. Orders are optional, and a typical reason to use them is a planned ERP integration. CPQ uses the **standard Contract object**. — [Nebula Consulting: CPQ Contracts & Renewals](https://nebulaconsulting.co.uk/insights/salesforce-cpq-contracts-renewals-automating-your-sales-process/)
- Record-triggered flows are commonly used to tick Contracted automatically. — [Nebula Consulting](https://nebulaconsulting.co.uk/insights/salesforce-cpq-contracts-renewals-automating-your-sales-process/)
- Subscription products create **Subscription** records (SBQQ__Subscription__c) linked to the Contract. Products with subscription pricing but a one-time price dimension create **Asset** records linked to the Contract. — [Nebula Consulting](https://nebulaconsulting.co.uk/insights/salesforce-cpq-contracts-renewals-automating-your-sales-process/)

**Amendments and renewals**
- An amendment quote is created from the existing Contract. CPQ does not change the contract or its subscriptions when only the quote exists. It does so when an order is created from the amendment quote and that order is contracted. Existing subscriptions are left as they are, and **new subscription records** record the change (deltas). — Trailhead contract-amendments module, as summarised in search results: [Change an Existing Contract](https://trailhead.salesforce.com/content/learn/modules/contract-amendments-with-salesforce-cpq/change-an-existing-contract); [Amend a Contract](https://trailhead.salesforce.com/content/learn/projects/simplify-home-security-subscription-renewals/amend-a-contract)
- Renewals: ticking **Renewal Forecast** on the Contract creates a renewal Opportunity with products but no Quote. Ticking **Renewal Quoted** creates the renewal Quote and Quote Lines, on the forecast opportunity if one exists. Amendments made after Renewal Quoted is ticked do not reach the renewal quote, so consultants advise ticking it close to the renewal date. — [Nebula Consulting](https://nebulaconsulting.co.uk/insights/salesforce-cpq-contracts-renewals-automating-your-sales-process/)

**One-off goods (non-subscription)**
- Non-subscription lines become assets at contracting according to the product's **Asset Conversion** field: *One Per Unit* (one asset per unit), *One Per Quote Line* (one asset for the whole quantity) or *None* (no asset, suggested for one-time products that need no tracking). — [Salesforce CPQ Asset Amendment Tip Sheet (PDF, release 242)](https://resources.docs.salesforce.com/242/latest/en-us/sfdc/pdf/salesforce_cpq_asset_amendment_tip_sheet.pdf); [Trailhead: Generate Orders, Assets, Contracts, Subscriptions](https://trailhead.salesforce.com/content/learn/projects/simplify-home-security-subscription-renewals/generate-orders-assets-contracts-subscriptions)
- "By default, contracts don't include one-time products." — tip-sheet and Trailhead material, as summarised in a search result for the sources above.

**Product status**
- Salesforce: "Salesforce CPQ is end of sale, not end of life." Existing customers can "continue using Salesforce CPQ, buy additional users, renew licenses, and receive support". CPQ is in a maintenance phase with "support and critical fixes" and "will not receive new features or innovations". "There is no forced migration." No end-of-life date has been announced. Revenue Cloud Advanced is named "the successor to Salesforce CPQ." — [Salesforce: CPQ End of Sale (Not End of Life)](https://www.salesforce.com/sales/cpq/end-of-life/)
- End of sale was announced in March 2025. — [Salesforce Ben: Salesforce Confirms the Future of CPQ](https://www.salesforceben.com/salesforce-confirms-the-future-of-cpq/)
- Third-party estimates of eventual end of life vary (about 2029-2030), and Salesforce has not confirmed any. — [Folio3](https://crm.folio3.com/blog/the-end-of-sale-eos-salesforce-cpq/); [Everstage](https://www.everstage.com/cpq/salesforce-cpq-end-of-life). Conga, a competitor, argues end of sale works like end of life in practice. Treat that as a vendor view. — [Conga](https://conga.com/node/11416)

### Inferences
- CPQ's chain is **Primary Quote -> (Ordered) -> Order(s) -> (Contracted) -> Contract with Subscriptions/Assets -> amendment and renewal quotes from the Contract**. Each step is a checkbox that kicks off a background job, which is why flows that tick the checkboxes are common.
- For a polymer compound business that sells one-off physical goods in tons, CPQ's ordering half fits well: partial quantities and Available Quantity are close to "call-off against a quote". The contract half does not fit well, because contracts are built around subscriptions, one-time products are left out by default, and amendments are prorated and co-termed by subscription term. A custom build that links Orders to a standard Contract and tracks ordered against contracted per line is closer to the Manufacturing Cloud model than to CPQ.
- The CPQ checkbox names (Ordered on Quote and Opportunity, Contracted on Order and Opportunity) are well-known terms that a custom build could copy for familiarity, but the CPQ fields themselves are namespaced (SBQQ__) and need the managed package.

### Gaps
- I could not open the CPQ help pages for **Contracting Method** (by subscription end date or single contract), **Combine Subscription Quantities**, or the exact behaviour of Contracted on the Opportunity when there are several orders. These come from training knowledge only, not from a source I opened.
- No official source opened says whether CPQ can split orders **by date** automatically (for example, delivery schedules). Trailhead covers only groups and fields. A custom date field on the quote line used with Order By would probably work, but that is not documented.
- The exact Trailhead wording on "Create Orders Without Opportunities" and "contracts don't include one-time products" came from search summaries, not pages I fetched.

## Revenue Cloud Advanced (formerly Revenue Lifecycle Management): quote to order, order to asset, contracts, create-order automation

### Takeaway
Revenue Cloud Advanced (RCA) is built into the core platform, not a managed package. It turns a quote into an order with a **Create Order** action on the quote. Activating the order breaks it down for fulfilment through Dynamic Revenue Orchestrator, and flows create **Assets** for each order line. Assets, not Subscription records, are what later amendments, renewals and cancellations work from. Contracts use Salesforce Contracts / CLM, and a **New Contract** button or a **Create Contract** action makes a Contract from a Quote or a draft Order.

### Cited Findings
**Naming and platform**
- Revenue Lifecycle Management (RLM) launched in Spring '24 as the core offering and was renamed Revenue Cloud Advanced at Dreamforce '24. It is "fully built on the core Salesforce platform, unlike the Salesforce CPQ managed package", and API-first. — [Salesforce Ben: Your Guide to Salesforce Revenue Cloud (May 2025, updated 30 Apr 2026)](https://www.salesforceben.com/your-guide-to-salesforce-revenue-cloud/)
- A current Trailhead module title uses "Agentforce Revenue Management", which suggests another rebrand in 2025-2026. — [Trailhead: Understand Agentforce Revenue Management Components and Benefits](https://trailhead.salesforce.com/content/learn/modules/revenue-lifecycle-management-foundations/explore-revenue-lifecycle-management) (title from search result). Salesforce's CPQ end-of-sale page still says "Revenue Cloud Advanced". — [Salesforce](https://www.salesforce.com/sales/cpq/end-of-life/)
- Two SKUs: Revenue Cloud Advanced and Revenue Cloud Billing. Advanced Approvals and contract management are included with RCA, while under CPQ they cost extra or needed another product. — [Salesforce Ben](https://www.salesforceben.com/your-guide-to-salesforce-revenue-cloud/)

**Quote to order**
- The B2B cycle runs account, opportunity, quote, order, then ordered items converted into assets. The user moves the quote to **Accepted**, then chooses **Create Order** from the quote header's action menu, **Create Single Order**, Finish. Orders can also be created from an account or from the Orders workspace. — [Trailhead: Create and Fulfill Orders (Efficient Sales with Revenue Cloud)](https://trailhead.salesforce.com/content/learn/modules/efficient-sales-with-revenue-cloud/create-and-fulfill-orders)
- Activating the order changes its status from Draft to Activated, after which its lines cannot be edited directly. — [Trailhead: Create and Fulfill Orders](https://trailhead.salesforce.com/content/learn/modules/efficient-sales-with-revenue-cloud/create-and-fulfill-orders)
- Amendment quotes also use Show more actions > Create Order. — [Trailhead: Manage Customer Asset Amendments](https://trailhead.salesforce.com/content/learn/modules/asset-lifecycle-management-with-revenue-cloud/manage-customer-asset-amendments) (from search snippet)

**Order to fulfilment and asset**
- On activation, order products break down into fulfilment order products according to rules set by the admin. **Dynamic Revenue Orchestrator (DRO)** builds a fulfilment plan of manual and automated steps. Change orders are possible while fulfilment is in progress. — [Salesforce Ben](https://www.salesforceben.com/your-guide-to-salesforce-revenue-cloud/)
- "Salesforce Flow automatically creates an asset on the customer's account for each order line item". The assets appear on the account's Assets tab. — [Trailhead: Create and Fulfill Orders](https://trailhead.salesforce.com/content/learn/modules/efficient-sales-with-revenue-cloud/create-and-fulfill-orders)
- With billing, order activation runs flows that create assets, billing schedules and billing schedule groups. — [Trailhead: Generate Billing Schedules](https://trailhead.salesforce.com/content/learn/modules/billing-management-with-revenue-cloud/generate-billing-schedules) (from search snippet)
- All subscription records are stored as assets, which can be amended, renewed or cancelled one by one. An Asset Lifecycle tab shows each asset's change history. — [Salesforce Ben](https://www.salesforceben.com/your-guide-to-salesforce-revenue-cloud/)

**Contracts (Salesforce Contracts / CLM)**
- RCA includes integrated contract lifecycle management (templates, clause libraries, redlining in the CRM, and obligation tracking after activation). Salesforce Ben states that "on order activation, a contract is generated". — [Salesforce Ben](https://www.salesforceben.com/your-guide-to-salesforce-revenue-cloud/)
- Salesforce Help, "Create a Contract from a Quote or Order", is a release note for release 248, which is Winter '24. — [Help release note](https://help.salesforce.com/s/articleView?id=release-notes.rn_revenue_lifecycle_management_create_contract.htm&language=en_US&release=248&type=5) (the page would not render, so the title and release come from the search result)
- Search-result snippets from Salesforce Help:
  - A **New Contract** button is added to the Quote page layout and creates a contract that inherits details from the source record. The standard **Create Contract** button makes a basic contract without the transaction details.
  - Revenue Settings sets the quote-to-contract flow. The predefined one is `rev_contracts__CreateCntrFromQuote`, and a custom flow can replace it.
  - Contracts can be linked only to **draft** orders, not activated ones.
  - Only Draft contracts made with the Create Contract action can be updated.

  Sources: [Add a New Contract Button](https://help.salesforce.com/s/articleView?id=sf.qocal_create_contracts_from_a_quote_or_order.htm&language=en_US&type=5); [Contracts in Revenue Management](https://help.salesforce.com/s/articleView?id=sf.qocal_manage_contracts_in_revenue_lifecycle_management.htm&language=en_US&type=5); [Enabling Revenue Settings](https://help.salesforce.com/s/articleView?id=qocal_turn_on_quote_and_order_capture.htm&language=en_US&type=5)
- Release 250 (Summer '24) added a flow that copies quote line prices and discounts into the contract as contract prices and discounts. — [Help release note: Create Contract Prices and Discounts Using a Flow](https://help.salesforce.com/s/articleView?id=release-notes.rn_revenue_lifecycle_management_quote_to_contract_flow.htm&language=en_US&release=250&type=5) (title from search result)
- In Salesforce Contracts, the Create Contract action takes a start date and a term, which together set the end date. Field mappings come from Context Service. — [Salesforce Contracts: Contract Creation from an Opportunity, Order, or Quote](https://help.salesforce.com/s/articleView?id=ind.sf_contracts_contract_creation_from_an_opportunity_order_or_quote.htm&language=en_US&type=5) (from search snippet)
- A developer-guide entry, "Create Contract Action" (`actions_obj_create_contract_from_quote`), exists in the Revenue Lifecycle Management Developer Guide. — [Developer Guide](https://developer.salesforce.com/docs/atlas.en-us.revenue_lifecycle_management_dev_guide.meta/revenue_lifecycle_management_dev_guide/actions_obj_create_contract_from_quote.htm) (403 when fetched)
- A partner describes an RCA flow of quote, approval, contract, then contract activation triggering order creation and the handoff to billing. — [Atrium: Contract Execution with Revenue Cloud Advanced + Agentforce](https://atrium.ai/resources/contract-execution-revenue-cloud-advanced/). This is a partner pattern, not a documented standard.
- A Trailblazer Community user reported an error from the Create Contract button on a Revenue Cloud quote, and the post shows no answer. This suggests the action needs setup. — [Trailblazer Community](https://trailhead.salesforce.com/trailblazer-community/feed/0D5KX00000pOkA60AK)

### Inferences
- RCA reverses CPQ's order of steps. In CPQ the contract comes after the order (Contracted). In RCA the contract can be created from the quote or from a **draft** order, before activation. The asset, not the contract, is what amendments and renewals work from.
- Sources disagree on when the contract is created. Salesforce Ben says on order activation, the help snippets say from a quote or draft order with a button or flow, and the Atrium partner says contract activation creates the order. The likely reading is that the order of steps is configurable (flows), with the Help pattern (quote or draft order, then New Contract or Create Contract) as the documented default.
- RCA's Create Order is a one-click "Create Single Order" from an Accepted quote. A custom "Create Order from Quote" action on standard Sales Cloud objects is close to this out-of-the-box step.

### Gaps
- I found no official RCA documentation for creating **multiple orders** from one quote (splitting by date, group or product). Trailhead shows only "Create Single Order", and the menu wording suggests other options may exist.
- Whether RCA writes `Order.ContractId` (the standard field) or uses a separate link to the Salesforce Contracts record is unconfirmed.
- How RCA handles one-off physical goods (assetize or not) is unconfirmed. Trailhead says flows create an asset for each order line, with no exception noted for one-time products.
- Help.salesforce.com and developer.salesforce.com pages could not be fetched, so the RCA contract facts come from search snippets. Check them in Help directly.

## Manufacturing Cloud: Sales Agreements from opportunities or quotes, orders linked to agreements and contracts, ERP orders

### Takeaway
Manufacturing Cloud (now also branded Agentforce Manufacturing) uses **Sales Agreements**, not Contracts, as its long-running commitment. A Sales Agreement can be created from an opportunity, quote or custom object through a mapping (`ConvertToSalesAgreement`) and an API or action. It tracks planned against actual quantity and revenue per product per period. Actuals come from **activated orders**, either direct or through contracts, or are uploaded by API. Salesforce expects many manufacturers to bring those orders in from the ERP.

### Cited Findings
- The Manufacturing Business API has a **Sales Agreement (POST)** resource (`/connect/manufacturing/sales-agreements`, from API v51.0). It creates a sales agreement from a source record such as a quote, opportunity or custom object. A mapping must be set up first with the **ConvertToSalesAgreement** usage type in ObjectHierarchyRelationship. The request takes the source object ID. — [Manufacturing Cloud Developer Guide: Sales Agreement (POST)](https://developer.salesforce.com/docs/atlas.en-us.mfg_api_devguide.meta/mfg_api_devguide/connect_resources_sales_agreement.htm) (from search snippet; the page returned 403 when fetched)
- In a Trailhead walkthrough, an opportunity becomes a sales agreement in **Draft** status. Its start date defaults to the opportunity close date, and the opportunity and sales agreement must use the same pricebook. — Trailhead, as summarised in a search result ([Set Up Targets for Account Managers](https://trailhead.salesforce.com/content/learn/modules/manufacturing-cloud-admin-essentials/set-up-targets-for-account-managers) and related units). This is a search summary and was not checked on the page.
- Setup > Sales Agreements has an **Actuals Calculation Mode** with three options: "Automatically from direct orders", "Automatically from orders through contracts", "Manually through API upload". — [Trailhead: Set Up Sales Agreements](https://trailhead.salesforce.com/content/learn/modules/manufacturing-cloud-admin-essentials/configure-sales-agreements-to-negotiate-better)
- "Manufacturing Cloud derives the actual quantity and actual amount for products from active orders associated with a sales agreement." To keep actuals accurate, add to orders only products that are already on the agreement. — [Trailhead: Approve and Activate a Sales Agreement](https://trailhead.salesforce.com/content/learn/modules/sales-agreements-forecasting-manufacturing-cloud/approve-activate-sales-agreement)
- A nightly job recalculates actuals, and the **Refresh Actuals Calculation** action refreshes them on demand for the current and future periods. — [Manufacturing Cloud Developer Guide: Refresh Actuals Calculation](https://developer.salesforce.com/docs/atlas.en-us.240.0.mfg_api_devguide.meta/mfg_api_devguide/mfg_actions_refresh_actuals_calculation.htm) (from search snippet)
- Sales agreements start as Draft and are submitted for approval or set to Approved. Renewal Days controls when renewal opens (240 days in the example). Metrics include Planned and Actual Quantity and Amount, Forecasted Quantity, Sales Price, Discount % and Inventory Level, stored on Sales Agreement Product Schedule. — [Trailhead: Set Up Sales Agreements](https://trailhead.salesforce.com/content/learn/modules/manufacturing-cloud-admin-essentials/configure-sales-agreements-to-negotiate-better)
- ERP: Salesforce says Manufacturing Cloud can connect to ERP and order management systems through prebuilt MuleSoft templates, other middleware or APIs, to capture order information. — [Salesforce Manufacturing Cloud FAQ](https://salesforce.com/products/manufacturing-cloud/faq/) (from search summary). Trailhead says an existing ERP can be connected to give real-time production, pricing and order data. — [Trailhead: Set Up Sales Agreements](https://trailhead.salesforce.com/content/learn/modules/manufacturing-cloud-admin-essentials/configure-sales-agreements-to-negotiate-better)
- Practitioners say "generally manufacturers will enter and process orders in ERP" and that without ERP actuals, tracking agreement performance becomes manual. — [Simplus](https://www.simplus.com/manufacturing-cloud-offers-key-reasons-to-re-think-your-crm-and-erp-integration/); [FastSlowMotion](https://www.fastslowmotion.com/manufacturing-cloud-sales-agreements-forecasting/) (partner blogs)
- A Salesforce partner guide places Manufacturing Cloud as tracking sales outcomes over time, while CPQ handles the quote and contract at one point in time. It says the two can work together. — [Manufacturing Cloud Partner Pocket Guide (Quip)](https://quip.com/7FvdANrb3HIC) (from search summary)

### Inferences
- The "Automatically from orders through contracts" mode shows that Manufacturing Cloud expects **Order -> Contract -> Sales Agreement** as one supported path. A custom build that links Orders to a standard Contract is therefore in line with a supported Manufacturing Cloud pattern, not against it.
- Counting only **activated** orders as actuals backs up the existing demo decision to show draft tons as "pending" (see `data/context/decisions.md`).
- The Sales Agreement is the industry object closest to a Cabopol volume supply contract (planned tons per product per period). A Contract with Contract Lines plus Orders is the standard Sales Cloud stand-in for it.

### Gaps
- I could not confirm from an official page the exact field that links Order or OrderItem to a Sales Agreement (commonly thought to be `Order.SalesAgreementId`) or to a Sales Agreement Product. The developer guide object pages returned 403. The earlier research note `research_notes/Orders outside supply contracts/salesforce_patterns.md` has the same gap.
- Whether there is a point-and-click "Convert to Sales Agreement" action on the Opportunity or Quote page, as opposed to only the API and mapping, was not confirmed on a fetched page.
- How "orders through contracts" decides which contract belongs to which agreement is not documented in the sources I found.

## Licensing: availability in an SDO or demo org, and the standard Sales Cloud fallback

### Takeaway
The Cabopol SDO **does not have the CPQ managed package** (no SBQQ namespace among its 51 installed packages). It does have **permission set licenses** for Manufacturing Sales Agreements, Revenue Lifecycle Management, Dynamic Revenue Orchestrator and Contract Management, most of them unassigned. So RCA and Manufacturing Cloud features may be switchable in this org, but they are not in use. The fallback that needs no extra licences is the one the project already uses: standard Opportunity, Quote, Order, Contract and Contract Line objects, linked by custom automation.

### Cited Findings
- The org inventory (2026-11-05) lists 51 installed packages, and none of them is Salesforce CPQ (SBQQ) or Salesforce Billing (blng). The only CPQ-related entry is a permission set license, `DocuSign_DocuSignQuoteGenerationSalesforceCPQ` (10 total, 0 used). — repository file `analysis/CabopolOrg-inventory-2026-11-05.md` (Installed Packages and PSL tables)
- The same inventory lists these permission set licenses:

  | Licence | Total | Used |
  |---|---|---|
  | `ManufacturingSalesAgreementsPsl` | 11 | 0 |
  | `RevenueMgmtFeatrForSalesAgreementsPsl` | 10 | 0 |
  | `RevenueLifecycleManagementUserPsl` | 5 | 1 |
  | `DynamicRevenueOrchestratorUserPsl` | 15 | 1 |
  | `ContractManagementUser` | 35 | 1 |
  | `ContractsAIUserPsl` | 10 | 1 |
  | `OrderCaptureForManufacturingPSL` | 10 | 0 |
  | `ManufacturingAccountForecastPsl` | 11 | 0 |

  Source: `analysis/CabopolOrg-inventory-2026-11-05.md`
- RCA practice on Trailhead uses a special Developer Edition org "preloaded with Revenue Cloud and sample data". — [Trailhead: Efficient Sales with Revenue Cloud](https://trailhead.salesforce.com/content/learn/modules/efficient-sales-with-revenue-cloud/discover-and-configure-products) (from search snippet). Partners are pointed to Training Orgs for RCA demo access. — [Revenue Cloud Advanced Partner Pocket Guide](https://cloud.mail.salesforce.com/advancedrevenuecloudpartnerpocketguide) (from search snippet)
- CPQ demo orgs come from a separate CPQ trial sign-up. — [Greytrix](https://www.greytrix.com/blogs/salesforce/?p=7478) (from search snippet)
- CPQ is end of sale, so new customers are steered to RCA. — [Salesforce](https://www.salesforce.com/sales/cpq/end-of-life/)

### Inferences
- Installing CPQ in a shared SDO just for this demo would mean adding a product that is no longer sold to new customers, and it would clash with how the org already works. That is a poor fit for a 2026 demo.
- RCA or Manufacturing Sales Agreements may be possible in this org because the licences are there, but turning them on changes org-wide settings in a shared org (see `data/context/org-change-rules.md`) and adds setup work (context definitions, flows, DRO). This is something to try only with explicit approval.
- The standard Sales Cloud fallback, in packaged terms:

  | Packaged step | Standard Sales Cloud stand-in |
  |---|---|
  | Ordered (CPQ) or Create Order (RCA) | A custom "Create Order from Quote" action that copies QuoteLineItems to OrderItems and sets `Order.OpportunityId`, `Order.QuoteId` and `Order.ContractId` |
  | Contracted (CPQ) or New Contract (RCA) | A custom action that creates a Contract, plus Contract Lines where they are available, from the quote or opportunity |
  | Sales Agreement planned vs actual (Manufacturing Cloud) | Per-line contracted, ordered and remaining tons, counting only activated orders as actuals |

  Note that `Order.QuoteId` exists on standard Order only when Quotes are enabled. This is from training knowledge and was not checked in this session.

### Gaps
- I did not check whether the RCA or Manufacturing features are actually switched on in Setup (Revenue Settings, Sales Agreement settings), only that the licences exist. That needs a read-only query against the org.
- I found no public source that describes what a standard Salesforce SDO includes for CPQ, RCA or Manufacturing. "SDO" and "Q Branch" appear to be internal or partner terms with no public documentation.
- RCA and Manufacturing Cloud list prices were not researched.
