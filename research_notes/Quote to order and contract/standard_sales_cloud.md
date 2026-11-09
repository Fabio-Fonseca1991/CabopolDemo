# Standard Sales Cloud (no CPQ): Quote to Order, and the Quote / Order / Opportunity / Contract links

Research date: 2026-11-09. Method: web search plus fetch attempts.

Retrieval caveats:
- `developer.salesforce.com` returned HTTP 403 to WebFetch, and `help.salesforce.com` returned only page chrome ("Loading", "Sorry to interrupt", "CSS Error"). The Playwright extractor in the `platform-docs-get` skill could not run because Playwright is not installed.
- Facts from Salesforce docs below therefore come from **search-engine excerpts of the official pages, not from reading the full pages**. Statements marked "background knowledge, not verified" are not sourced and should be tested in the org before the demo relies on them.

## 1. Is there a standard "Create Order" action on Quote? Which release, what it needs, what it copies, limits

### Takeaway
I found no evidence of a "Create Orders from Quotes" checkbox in core Sales Cloud Quote Settings, and no release note that adds one. The documented Quote Settings options are only "enable quotes" and "Create Quotes Without a Related Opportunity". The one-click "Create Order" from a quote that does exist in Salesforce docs belongs to other products: Salesforce CPQ (managed package), Revenue Cloud / Revenue Management ("Quote and Order Capture", GA in Spring '24 / release 248), and Industries / Communications. With plain Sales Cloud quotes, order creation has to be built, usually with a Flow or Apex that copies QuoteLineItem records to OrderItem records.

### Cited Findings
- Quote Settings in Setup: turn on quotes, and optionally select "Create Quotes Without a Related Opportunity". The search excerpt of the setup article shows no order-creation option — [Set Up Quotes (Help)](https://help.salesforce.com/s/articleView?id=quotes_enable.htm&language=en_US&type=5) (excerpt only)
- The "Create Quotes Without a Related Opportunity" release note (release 244 = Winter '23) says such quotes must be related to an account when they are converted to orders — [Create Quotes Without a Related Opportunity (Release Notes 244)](https://help.salesforce.com/s/articleView?id=release-notes.rn_sales_quotes_without_opportunities.htm&language=en_US&release=244&type=5) (excerpt only)
- "Quote and Order Capture (Generally Available)" is a release-248 (Spring '24) release note. It is a Revenue Cloud feature, not core Sales Cloud quotes — [Release Notes 248](https://help.salesforce.com/s/articleView?id=release-notes.rn_salesforce_qoc.htm&language=en_US&release=248&type=5) (title only; the body did not load)
- "Create an Order from a Quote" sits under Revenue Management > Transaction Management > Quotes and Orders. Search excerpts name a **user permission "Create Orders from Quotes"** and describe a one-click conversion that carries over product, quantity, pricing and tax data — [Create an Order from a Quote (Revenue Management Help)](https://help.salesforce.com/s/articleView?id=ind.qocal_create_orders_from_a_quote.htm&language=en_US&type=5) (navigation and excerpt only)
- Revenue Cloud flow: in the quote header action menu, click Create Order, choose a single order, and click Finish. The order fills with quote details and the Cart opens — [Trailhead: Create and Fulfill Orders (Efficient Sales with Revenue Cloud)](https://trailhead.salesforce.com/content/learn/modules/efficient-sales-with-revenue-cloud/create-and-fulfill-orders)
- Salesforce CPQ (managed package) creates orders through the quote's "Ordered" checkbox, only on the Primary quote. Its package settings include "Require Approved Quote", "Create Orders Without Opportunities" and "Allow Multiple Orders" (the last one splits one quote into several orders using "Edit Order Products") — [Trailhead: Generate Your First Order (CPQ)](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-your-first-order); [Trailhead: Generate Multiple Orders from a Single Quote](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-multiple-orders-from-a-single-quote)
- A CPQ release note (release 230) says creating orders from quotes or opportunities needs Read on quotes and opportunities, Create and Edit on Orders, and Delete on order products. This applies to CPQ only — [New Permissions for Creating Orders (Release Notes 230)](https://help.salesforce.com/s/articleView?id=release-notes.rn_revenue_cpq_new_order_perms.htm&language=en_US&release=230&type=5)
- Salesforce Billing "standalone orders" (orders without a CPQ quote) are created through API or composite REST. They still require the CPQ package to be installed — [Billing Dev Guide: Standalone Orders Setup](https://developer.salesforce.com/docs/atlas.en-us.264.0.blng_dev.meta/blng_dev/blng_dev_standalone_orders_setup.htm) (excerpt)

### Inferences
- In a plain SDO / Sales Cloud org, the "Create Order" button seen in demos is most likely CPQ, Revenue Cloud, or a custom quick action or flow. Check which packages and permission sets the SDO actually has before assuming a native button. In Setup, look for the "Create Orders from Quotes" permission and for a Create Order action in the Quote action list.
- Without CPQ or Revenue Cloud there is no standard rule for "one order per quote" or for partial quantities. Whatever the custom flow or Apex enforces is the rule.
- The usual DIY copy, with standard fields (background knowledge, not verified):
  - Order: AccountId (from Quote.AccountId or Opportunity.AccountId), OpportunityId, QuoteId, Pricebook2Id (must match the quote's price book so the PricebookEntry IDs can be reused), EffectiveDate (required), Status = Draft, and ContractId if wanted.
  - Order address fields: Bill-to / Ship-to address fields from the quote's BillingAddress and ShippingAddress.
  - Each OrderItem: OrderId, PricebookEntryId, Product2Id, Quantity, UnitPrice, QuoteLineItemId (and ServiceDate / Description if wanted).

### Gaps
- I could not open any help.salesforce.com body, so I could not confirm the exact licence or permission-set requirements of the Revenue Cloud "Create Order" action, or whether it requires a synced or Accepted quote.
- I found no official statement either way on whether core Sales Cloud ever gained a native "Create Order" quick action on Quote in 2023-2026. The absence is inferred from the Quote Settings excerpt and from the lack of any release note in searches. Verify in the org: Setup > Quote Settings, and Object Manager > Quote > Buttons, Links and Actions.

## 2. Quote.ContractId, Opportunity.ContractId, Order.ContractId: what they are and whether anything fills them

### Takeaway
Quote has a standard, optional `ContractId` lookup to Contract, which can be set on create and edited later. Order has a standard `ContractId` that can only be changed while the order is Draft. Order also has a standard `QuoteId`, and OrderItem has `QuoteLineItemId`. I found no source saying that any of these is filled automatically in core Sales Cloud. Linking orders to a contract is up to the user or the automation.

### Cited Findings
- Quote.ContractId: reference (lookup) to Contract, label "Contract ID", 18 characters. It is nillable (optional), can be set on create and updated, and can be used to filter, group and sort — [Object Reference: Quote (API v262)](https://developer.salesforce.com/docs/atlas.en-us.262.0.object_reference.meta/object_reference/sforce_api_objects_quote.htm); [Field Reference: Quote (v240)](https://developer.salesforce.com/docs/atlas.en-us.240.0.sfFieldRef.meta/sfFieldRef/salesforce_field_reference_Quote.htm) (search excerpts)
- Order.ContractId: the contract associated with the order. It can only be updated while the order's StatusCode is Draft — [Object Reference: Order (v250)](https://developer.salesforce.com/docs/atlas.en-us.250.0.api.meta/api/sforce_api_objects_order.htm) (excerpt)
- Order.QuoteId: reference to the quote associated with the order. It can be set on create and updated, and the docs do not give it the Draft-only restriction. Setting Order.QuoteId to null also clears QuoteLineItemId on the order's child order products — [Object Reference: Order (v238)](https://developer.salesforce.com/docs/atlas.en-us.238.0.object_reference.meta/api/sforce_api_objects_order.htm); [Object Reference: Order (v224)](https://developer.salesforce.com/docs/atlas.en-us.224.0.api.meta/api/sforce_api_objects_order.htm) (excerpts)
- Order status categories are Draft and Activated — [Object Reference: Order (v214)](https://developer.salesforce.com/docs/atlas.en-us.214.0.api.meta/object_ref/sforce_api_objects_order.htm) (excerpt)
- A known issue: inserting an Order without ContractId or AccountId gives a generic error, "REQUIRED_FIELD_MISSING, missing required field: [null]". Either ContractId or AccountId must be set — [Known Issue (Help)](https://help.salesforce.com/s/issue?language=en_US&id=a028c00000qQ5BiAAK) (excerpt; the issue is old)
- In CPQ, users without "Edit Activated Orders" cannot edit an activated order. Even with that permission, Contract Number, Contract Name, Contract End Date, Activated Date and Original Order stay locked. The example error is "You can't edit Contract Number on activated orders.: Contract ID [ContractId]" — [Help Article 004637095](https://help.salesforce.com/s/articleView?id=004637095&language=en_US&type=1) (excerpt; CPQ context, but the lock applies to the standard Order.ContractId field)

### Inferences
- Opportunity.ContractId (background knowledge, not verified in this session): Opportunity has a standard `ContractId` lookup. In CPQ it holds the contract an amendment or renewal opportunity comes from. Core Sales Cloud does not fill it automatically.
- None of the sources describe a standard rule that copies Quote.ContractId or Opportunity.ContractId to Order.ContractId. A custom quote-to-order flow should set `Order.ContractId = Quote.ContractId` explicitly, and it must do so while the order is still Draft.
- For the demo, Quote.ContractId is a natural standard field for "this quote is a call-off under contract X". A custom field is not needed.

### Gaps
- I could not read the current (API v62-66) full Order and Quote field tables, because of the 403. I could not confirm the exact description text of Quote.ContractId or the API version that introduced it, nor the API version that introduced Order.QuoteId.
- Opportunity.ContractId: no source fetched.

## 3. Order rules with contracts, and Order Settings

### Takeaway
The Order Settings that exist in Metadata API are enableOrders, enableReductionOrders (API 42.0+), enableNegativeQuantity, enableZeroQuantity, enableOptionalPricebook ("Enable Orders Without Price Books") and enableOrderWithMultiplePriceBooks (API 60.0+). I found no "Require contract on orders" setting. Order.ContractId is editable only while the order is Draft (sourced). I could not confirm from a source the exact error text for contract activation or contract dates.

### Cited Findings
- OrderSettings metadata fields:
  - `enableOrders`
  - `enableReductionOrders`: requires orders; since API 42.0
  - `enableNegativeQuantity`: requires orders
  - `enableZeroQuantity`: default false; requires orders
  - `enableOptionalPricebook`: lets users create orders without a price book; points to the Help topic "Enable Orders Without Price Books"
  - `enableOrderWithMultiplePriceBooks`: API 60.0 (Spring '24); requires orders and enhanced commerce orders

  Source: [Metadata API: OrderSettings (v264)](https://developer.salesforce.com/docs/atlas.en-us.264.0.api_meta.meta/api_meta/meta_ordersettings.htm) (search excerpt)
- Order.ContractId can only be updated while StatusCode is Draft — [Object Reference: Order (v250)](https://developer.salesforce.com/docs/atlas.en-us.250.0.api.meta/api/sforce_api_objects_order.htm) (excerpt)
- Known issue W-5598909: moving an Order Start Date later can trigger "An order product's End Date can't be later than Order End Date". No workaround is listed — [Known Issue (Help)](https://help.salesforce.com/s/issue?id=a028c00000qQ5ZOAA0&language=en_US) (excerpt)
- Contracts cannot be inserted with Status = Activated through Data Loader, workflow, Process Builder or Flow. You create the contract, then update it to Activated — [Automation Champion: Auto Create and Activate a Contract (2022)](https://automationchampion.com/2022/02/07/auto-create-and-activate-a-contract/) (partner blog)

### Inferences
- Background knowledge, not verified in this session. Test each point in the org before scripting the demo:
  - (a) when Order.ContractId is set, Order.AccountId must match Contract.AccountId;
  - (b) Order.EffectiveDate (Order Start Date) must fall within the contract's StartDate and EndDate;
  - (c) the contract usually must be Activated before an order linked to it can be activated.

  A quick anonymous-Apex test (insert an order with a start date before Contract.StartDate, on a Draft contract) will show the exact error text to quote in the demo notes.
- There is no "require contract" switch, so "orders under a contract must have a contract" has to be enforced with a validation rule or flow.

### Gaps
- Exact platform error text for an order start date outside the contract dates: not found. Searches returned only other ERP systems.
- Whether activating an order requires an Activated contract: not confirmed by any source found.
- Current Setup UI labels on the Order Settings page: not seen. Only the metadata field names were confirmed.

## 4. Can an order be created automatically when Quote.Status becomes Accepted, using only standard features?

### Takeaway
Not without automation. Core Sales Cloud has no declarative "on Accepted, create order" setting. A record-triggered Flow (or Apex) on Quote is needed. In CPQ, the documented pattern is a flow that ticks the "Ordered" box when Status changes to Approved, after which CPQ creates the order itself. I found no official Salesforce sample flow that copies standard QuoteLineItems to OrderItems.

### Cited Findings
- Trailhead (CPQ) suggests using Flow Builder to check the quote's Ordered box when Status changes to Approved, and notes that admins often automate this step — [Trailhead: Generate Your First Order (CPQ)](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-your-first-order)
- With CPQ, ticking Ordered creates order products for every quote line and carries over quantity, price and start date. The Order start date can be Today, the Quote Start Date, or a manual date until the order is activated — [Trailhead: Generate Your First Order (CPQ)](https://trailhead.salesforce.com/content/learn/modules/salesforce-cpq-order-generation/generate-your-first-order); [sf9to5: Quote Dates and Order Dates Relationship (2020)](https://sf9to5.com/2020/06/02/quote-dates-order-dates/)
- I found no Trailhead or Salesforce sample showing a non-CPQ Flow that loops QuoteLineItem and creates OrderItem. A Trailblazer Community question on copying quote lines to another object had no answer in the results — [Trailblazer Community thread](https://trailhead.salesforce.com/es/trailblazer-community/feed/0D54V00007T3zrtSAB)

### Inferences
- Standard-only build for the demo: a record-triggered Flow on Quote, after save, when Status changes to "Accepted" and no order exists for the quote yet:
  1. Create the Order: AccountId, OpportunityId, QuoteId, Pricebook2Id, ContractId, EffectiveDate, Status = Draft, and addresses.
  2. Get the QuoteLineItems.
  3. Loop over them, building a collection of OrderItems with PricebookEntryId, Quantity, UnitPrice and QuoteLineItemId.
  4. Create the records from the collection.

  Use Order.QuoteId to prevent duplicate orders, by checking that no Order with QuoteId = this quote exists.
- "Accepted" is a standard Quote Status picklist value (with Draft, Needs Review, In Review, Approved, Rejected, Presented, Denied). This list is background knowledge, not verified in this session.

### Gaps
- No official Salesforce sample flow found for the standard (non-CPQ) quote-to-order copy.
- Whether Revenue Cloud's Create Order can be triggered automatically on Accepted: not researched (out of scope, and the help body did not load).
