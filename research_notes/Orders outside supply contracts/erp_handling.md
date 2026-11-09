# How ERPs handle sales orders that go beyond a customer contract (over-quantity, items not in the contract)

Researched 2026-11-09. Sources are vendor documentation unless marked "secondary" (study guides, error-message sites, forums). Several SAP and Oracle support notes are behind a login; only their public previews were read.

## SAP S/4HANA / ECC sales outline agreements (quantity contracts, value contracts, scheduling agreements)

### Takeaway
In SAP SD, a release order is a normal sales order (standard type OR) created with reference to a contract, and the reference is held per item. Going over the target quantity or value normally gives a **warning, not a block**: the user can save, and the contract item then shows as fully referenced or completed. How strict the check is depends on the item category's completion rule and other Customizing. SAP says the quantity-contract warning V1501 cannot be switched to an error in standard Customizing, so a hard block needs custom code.

### Cited Findings
**Creating release orders**
- A release order "releases a partial quantity of the agreed total value of goods or services in a contract"; it is a sales order normally created with reference to the contract. Release orders use standard order type OR. — [SAP Learning: Working with Value Contracts (S/4HANA)](https://learning.sap.com/courses/defining-outline-agreements-in-sap-s-4hana-sales/working-with-value-contracts)
- When the release is created, the system checks the contract's requirements (release rule, validity period) and compares the release value with the open contract value. "You can define how the system responds when this value is exceeded." The page does not say whether that response is a warning or an error. — [SAP Learning: Working with Value Contracts](https://learning.sap.com/courses/defining-outline-agreements-in-sap-s-4hana-sales/working-with-value-contracts)
- An order that already exists can be assigned to a contract later, at header or item level. Pricing re-runs in both cases, but **the contract's values update only when the assignment is at item level.** — [SAP Learning: Working with Value Contracts](https://learning.sap.com/courses/defining-outline-agreements-in-sap-s-4hana-sales/working-with-value-contracts)
- On a value-contract release, any valid material can be entered directly or by exploding an assortment module. Releases can be in any currency, but the contract total is updated in the contract's currency. — [SAP Learning: Working with Value Contracts](https://learning.sap.com/courses/defining-outline-agreements-in-sap-s-4hana-sales/working-with-value-contracts)
- Who may release against a contract is set by the "Check partner" field on the sales document type (rule A = customer list, rule B = customer hierarchy). Copy control requirement 002 ("Header - Diff Customer") allows a releasing partner different from the contract's sold-to. The partner check is header-level only. — [SAP Learning: Working with Value Contracts](https://learning.sap.com/courses/defining-outline-agreements-in-sap-s-4hana-sales/working-with-value-contracts)
- (Secondary) Copy control decides which sales document types can be used as release orders for a contract. An explicit document-flow record (table VBFA) links each contract item to each release-order item. — [open-exam-prep S/4HANA SD study guide 3.5](https://open-exam-prep.com/study-guides/sap-s4hana-sd/sales-documents-orders/outline-agreements)

**Exceeding the target quantity or value**
- SAP KBA 1486547 (applies to SAP ERP SD, S/4HANA and S/4HANA Cloud Private Edition, all versions): "Warning message V1501 ... appears when creating or changing an order with reference to a Quantity Contract and increasing the order quantity." The message text is "Target quantity of reference: &1 &2 (total referenced: &3 &4)". The customer in the KBA expected saving to be blocked, but "no error message is generated". The resolution is behind login. — [SAP KBA 1486547 (preview)](https://userapps.support.sap.com/sap/support/knowledge/en/1486547)
- SAP KBA 2158525: V1 messages such as V1392, V1494 and V1118 cannot be switched between warning and error through SD Customizing. — [SAP KBA 2158525 (preview), via search snippet](https://userapps.support.sap.com/sap/support/knowledge/en/2158525)
- (Secondary, forum, 2008/2011) V1501 does not appear in OVAH, the transaction for changing the type of some V4 messages. A user exit or custom check is the usual way to get a hard block. — [SAP Community thread 1161832](https://archive.sap.com/discussions/thread/1161832); [SAP Community thread 2048542](https://archive.sap.com/discussions/thread/2048542)
- For value contracts, messages V1675/V1676/V1695 read "Target value from contract &1, item &2 has been exceeded". Secondary sources describe V1695 as the blocking variant, depending on Customizing. Unverified: the page failed to load. — [erplingo V1695](https://www.erplingo.com/sap-error-messages/en/v1/v1695); [erplingo V1675](https://www.erplingo.com/sap-error-messages/en/v1/v1675)
- SAP CRM contract help, the closest SAP statement of the intended behaviour: when a release order exceeds the target quantity or value, "the system displays a warning message and you can choose whether to proceed". If the user proceeds, the contract status is set to Completed, which blocks further releases. A release order placed against an already Completed contract is **not linked** to it. Each item category's completion rule decides whether the system stops at the target, allows the excess silently or with a warning, or **splits the quantity-contract item at the target**. Note that this page is SAP CRM 7.0, not S/4HANA SD. — [SAP Help, CRM 7.0 contract release](https://help.sap.com/saphelp_crm70/helpdata/en/49/916d5c4644200ce10000000a42189c/content.htm)
- (Secondary) A release over the remaining target quantity triggers a message, and "how strictly it reacts depends on Customizing". The contract's own target quantity is not overwritten. — [open-exam-prep study guide 3.5](https://open-exam-prep.com/study-guides/sap-s4hana-sd/sales-documents-orders/outline-agreements)
- SAP Purchasing (MM), for contrast: message 06078 "Target quantity exceeded by & &" and SE346 "Quantity entered $ exceeds target quantity $ in contract". KBA 2447752 describes the system allowing a PO release over a value contract's target value with "No error message". — [michaelmanagement 06078](https://www.michaelmanagement.com/sap-error-messages/en/06/06078?locale=de); [SAP KBA 2447752 (preview)](https://userapps.support.sap.com/sap/support/knowledge/en/2447752)

**Completion and release status**
- (Secondary) Quantity-contract items (item category KMN) use completion rule C: the item stays open until release orders consume the target quantity. The item status moves from "Not Referenced" to "Partially Referenced" to "Completely Referenced". Sources disagree on the rule letters (some cite B; value-contract items cite E). — [open-exam-prep 3.5](https://open-exam-prep.com/study-guides/sap-s4hana-sd/sales-documents-orders/outline-agreements); [SAP Community Q&A (S/4HANA public cloud order-quantity restriction, 2024)](https://blogs.sap.com/t5/enterprise-resource-planning-q-a/sales-contracts-in-sap-s-4hana-public-cloud-order-quantity-restriction/qaq-p/13654637)
- SAP KBA 2742648: the source contract's status is not updated after referencing sales orders when the item category has no completion rule in Customizing. — [SAP KBA 2742648 (preview), via search snippet](https://userapps.support.sap.com/sap/support/knowledge/en/2742648)

**Items not in the contract**
- Value contracts can hold "material group" items (MM item category W, a SAP 4.6C/ERP 2005 help page) or assortment modules. A release may then name any material in that group or module. — [SAP Help, Item Category in Contracts (ERP 2005)](https://help.sap.com/saphelp_erp2005/helpdata/EN/75/ee0f4055c811d189900000e8322d00/content.htm); [SAP Learning: Working with Value Contracts](https://learning.sap.com/courses/defining-outline-agreements-in-sap-s-4hana-sales/working-with-value-contracts)
- (Secondary, 2008) Practitioners restrict allowed materials with an assortment module (WS01) rather than a dummy material. — [SAP Community thread 1163665](https://archive.sap.com/discussions/thread/1163665)

**Scheduling agreements**
- (Secondary) SD scheduling agreements carry delivery schedules (forecast or JIT) and are tracked by **cumulative quantities**. SAP message V4148 reads "Current order cumul. qty is smaller than cumul. qty received by customer". — [michaelmanagement V4148](https://www.michaelmanagement.com/sap-error-messages/en/v4/v4148); [open-exam-prep 3.5](https://open-exam-prep.com/study-guides/sap-s4hana-sd/sales-documents-orders/outline-agreements)

### Inferences
- Because both the contract reference and the document flow are held per item (VBFA item to item, contract values updated only on item-level assignment), one SD order can technically hold items copied from the contract alongside items keyed in fresh with no reference. The fresh items get normal pricing and do not consume the contract. I found no SAP page that states this outright.
- The realistic "SAP-like" over-quantity behaviour for a demo is a **soft warning** ("Target quantity 100 t; total referenced 120 t"), then save allowed, then the contract item shows as fully referenced or completed. A hard block is a customer-specific customization.
- The CRM rule that "splits the item at the target" points to a third pattern a demo could show: the contract-priced line is capped at the open quantity, and the remainder becomes a separate line at list price.

### Gaps
- The full texts of KBAs 1486547, 2158525 and 2742648 need SAP login. I could not confirm SAP's official resolution or confirm that V1501 can never become an error.
- I found no current (S/4HANA 2023/2025) SAP Help page that lists the SD completion-rule values and their exact over-release effect. Rule letters come only from secondary sources, which conflict.
- No primary source on S/4HANA SD copy-control requirement routines for blocking non-contract materials on a release order.
- Scheduling-agreement over-delivery behaviour was covered only lightly.

## Oracle E-Business Suite and Fusion Cloud sales agreements (blanket sales agreements)

### Takeaway
Oracle EBS 12.1 has rich controls: header and line min/max amounts and quantities, per-release min/max, and Override flags that decide whether a user may exceed a maximum. Releases are tied to an agreement **line by line**, and invalid releases show a message such as "Total Release Quantity exceeds maximum quantity on sales agreement line". Oracle Fusion Cloud Order Management, by contrast, uses Enterprise Contracts mainly for **pricing**. Its documentation states that OM does not track or limit consumption against the agreed amount or committed quantity, and items not on the agreement can still be added to the order at normal price.

### Cited Findings
**EBS (Order Management R12.1 Implementation Manual)**
- The header has a minimum and maximum monetary value "across all items on the Sales Agreement". Each line has a max amount, a max amount per release line, a max quantity, and a max quantity per release line. Fields include Max/Min Quantity Agreed, Max/Min Release Quantity, Max/Min Release Amount and Max/Min Amount Agreed. — [Oracle EBS 12.1 OM Implementation Manual, Sales Agreements](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- "The min/max quantity for a Sales Agreement can be blank, which will allow the customer to buy an unlimited quantity against the Sales Agreement." Also: "you cannot purchase more than the max. quantity ... if both are set, the released lines must be within the range". — [same](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- Override flags: header "Allow Override Max Amount"; line "Allow Override Release" and "Allow Override Min/Max", which "Allows the user to override the min max sales agreement line amount and quantity controls." A header Control flag decides "whether the user can exceed the maximum (value)". — [same](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- "If the release is valid, the quantity is consumed from the sales agreement line, if not a message will be displayed." — [same](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- Enforce flags (Freight Terms, Ship To, Shipping Method, Bill To, Payment Terms, Price List, Accounting Rule, Invoicing Rule) "ensure the value on the release matches with the value on the Sales Agreement line". — [same](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- Release entry: the sales agreement number on the header defaults the agreement terms. Then, for each line, "Enter the Ordered Item, Quantity, and assign the line to appropriate Sales Agreement and Sales Agreement Line Number". Agreement lines are matched by Item, then Item Category, then "ALL Item". "Promotional goods are allowed, and the Sales Agreement information will not be copied onto the new line." — [same](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- Tracking: "When the release line is saved, the released quantity is updated at the header and line. When the release line is fulfilled, the fulfilled quantity on the Sales Agreement line is incremented." Cancellation reduces Released Quantity. Remaining Unfulfilled Quantity = agreement quantity − fulfilled + returned. — [same](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- Statuses include Draft, Pending Approval, Customer Accepted, Awaiting Start Date, Active, Expired, Terminated, Lost and Closed. Expiry is automatic at the end date. "You can not create Sales Agreement releases against an agreement that is on hold." — [same](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- (Forum) EBS users report the error "Total Release Quantity exceeds maximum quantity on sales agreement line". Others report maximums not enforced on releases, which suggests the result depends on the flags. — [MOSC thread 4202087](https://community.oracle.com/mosc/discussion/4202087/getting-error-message-total-release-quantity-exceeds-maximum-quantity-on-sales-agreement-line); [MOSC thread 4085828](https://community.oracle.com/mosc/discussion/4085828/sales-agreement-release-quantity)

**Fusion Cloud Order Management (24C–26B)**
- Sales agreements are Enterprise Contracts of Class "Agreement", Intent "Sell", with Pricing Integration "Oracle Order Management Pricing". OM needs the opt-in feature "Add Sales Agreements to Sales Orders". The example agreement line has "Minimum Quantity for Order: 10" and "Allow Price Override on Order". Oracle warns: "Don't use the same UOM on different lines with the same item", because OM "will randomly select the line". — [Oracle Fusion SCM 25D: Set Up Sales Agreements in Order Management](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/25d/faiom/set-up-sales-agreements-in-order-management.html)
- "If the contract doesn't include an item, you can still add it to the sales order, but the order won't apply an adjustment." The order shows the agreement only within its start and end dates. The order "calculates the remaining amount that's available for purchase in the agreement." — [Oracle Fusion SCM 26B: Sales Agreements (Using OM)](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/26b/fauom/sales-agreements.html)
- "Order Management doesn't track or limit the quantity or amount that it consumes according to the Agreed Amount attribute or the Committed Quantity attribute on the contract line." Seen only in a search snippet; the page redirected when fetched. — [Oracle Fusion SCM 24C: Overview of Setting Up Sales Agreements in OM](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/24c/faiom/overview-of-setting-up-sales-agreements-in-order-management.html)
- Fusion customers ask on Oracle's community for a cap: one order should not exceed the agreed quantity, and the total across orders linked to the agreement should not exceed it. This shows the cap is not built in. — [Oracle Customer Connect 955196 (title and snippet only)](https://community.oracle.com/customerconnect/discussion/955196/enforcing-sales-agreement-quantity-limit-across-orders-in-oracle-fusion-om)

### Inferences
- In both EBS and Fusion the agreement link lives on the order line. One order can carry agreement lines and non-agreement lines; Fusion's documentation effectively states this for items not in the contract.
- EBS is a model for "configurable per agreement": block, or allow an override by authorised users. Fusion is a model for "the agreement drives price only, and over-consumption is policed by extensions or constraints".

### Gaps
- I could not read the exact EBS error text or the override workflow in the official manual, only the forum titles.
- I could not fully verify the 24C "doesn't track or limit" sentence (snippet only), and I found no 25D/26B page confirming or reversing it.
- I found no Fusion documentation on how a line over the agreement's quantity is priced (whether the agreement adjustment applies to the whole quantity).

## Microsoft Dynamics 365 Supply Chain Management sales agreements, and PHC (Cegid PHC CS)

### Takeaway
Dynamics 365 SCM (page dated 2026) supports four commitment types, each per line. The "Max is enforced" policy means an over-quantity release does **not** simply error: the user is prompted, and saving the larger quantity **removes the link to the agreement line**, so the line no longer counts toward the agreement and leaves its terms. Microsoft states plainly that one sales order can contain both agreement-linked and non-agreement lines. In PHC, the brochure lists customer orders and a separate "Contratos e avenças" (recurring-billing contracts) area; I found no blanket or quantity-contract consumption feature.

### Cited Findings
**Dynamics 365 SCM** (all from [Microsoft Learn: Sales agreements overview, ms.date 2026-04-27](https://learn.microsoft.com/en-us/dynamics365/supply-chain/sales-marketing/sales-agreements))
- A sales agreement commits the customer "to buy products in a specific quantity or for a specific amount over time, in exchange for special prices, special discounts, and other special terms". Its prices and discounts override trade agreements. Earlier versions called these "blanket sales orders".
- Commitment types: Product quantity, Product value, Product category value, and Value (any product). "Lines in the same sales agreement can have different types of commitments."
- An order qualifies if its requested ship date falls within the Effective and Expiration dates. "All sales order lines that are linked to a sales agreement contribute to fulfillment of that sales agreement."
- Orders are created with the **Release order** action on the agreement, or by selecting an effective agreement during order entry. The header then takes the payment terms, delivery terms and address, and lines for products or categories on the agreement get its prices and discounts.
- **"The same sales order can include both lines that aren't related to a sales agreement and lines that have a commitment for a sales agreement."**
- Policies: **Max is enforced** – "The total quantity or amount for all order lines can't exceed the quantity or amount specified on the related commitment." **Price and discount is fixed** – changing the price breaks the link, and "the order line doesn't contribute to fulfillment of the commitment". **Minimum/Maximum release amount** – "a message is displayed if you make any change to an order line that causes the order line to differ from the related commitment."
- Over-quantity behaviour: "If you specify a quantity that exceeds the quantity that is specified on a sales agreement line where the Max is enforced check box is selected, a message box prompts you to save the changed quantity. Select Yes to remove the link to the sales agreement line and recalculate the price. Select No to remove the link to the sales agreement line without recalculating the price." The same applies to Net amount. Changing the ship date outside the validity dates also requires removing the link.
- Tracking: the Fulfillment tab shows totals for all linked order lines and "the remaining amount or quantity that is required to fulfill the commitment", next to the committed totals.
- Returns based on the original order update the commitment automatically. **Remove link** / **Create link** controls this.
- Confirming an agreement stores a version in a history table.

**PHC / Cegid PHC CS**
- The PHC CS Gestão brochure lists "ENCOMENDAS – Emissão e controlo completo de encomendas de clientes" (full issue and control of customer orders) and "CONTRATOS E AVENÇAS – Arquivo de todos os dados sobre avenças e contratos, para posterior emissão automática" (a store of retainer and contract data for later automatic invoicing). — [PHC CS Gestão brochure (PDF, undated)](https://www.phc.pt/enews/DescricaoCompletaGestao.pdf)
- Customer orders are configurable "Dossiers Internos" that can update the item's on-order field. Invoices can be made by copying orders, proposals or delivery notes. "Análise de encomendas" lists customer orders that can be satisfied and those still open. Automatic invoicing can issue "as avenças ou contratos que tenha registado" (the retainers or contracts you have registered). — [same](https://www.phc.pt/enews/DescricaoCompletaGestao.pdf)
- Technical-assistance contracts with automatic invoicing sit in the PHC CS Suporte module. — [PHC CS Suporte brochure](https://www.phc.pt/enews/DescricaoCompletaSuporte.pdf); [Cegid PHC Suporte module page](https://www.cegid.com/ib/pt/produtos/cegid-phc-software-gestao/modulo-suporte/)

### Inferences
- The Dynamics model is the cleanest to copy in a CRM demo. The contract link sits on each line. If the quantity goes over an enforced maximum, the line leaves the contract: it gets repriced at standard price, or keeps its price, and stops counting toward the contract. Lines with no contract are normal lines on the same order.
- PHC's "contratos" are recurring-billing (avença) contracts, not volume or blanket supply agreements. A Portuguese mid-market ERP would likely handle a supply contract through price tables and order dossiers rather than native consumption tracking. This is unconfirmed.

### Gaps
- No Microsoft documentation found on splitting a line automatically at the remaining commitment. The documented behaviour is "remove link", not "split".
- I did not research Dynamics 365 Business Central blanket sales orders or Dynamics 365 Sales (CRM), which has no native sales agreement as far as I found.
- PHC: the brochure is undated (marketing material). There is no public manual detail on partial satisfaction ("satisfação parcial") or contract quantity tracking, and no information on Cegid PHC Evolution (web) contracts.

## Can one sales order mix contract-referenced and non-contract lines, and how is that reported?

### Takeaway
Yes, in all three major ERPs the contract reference lives on the order line, not only the header. Lines with a reference consume the contract and take its prices. Lines without one are priced normally and do not consume it. Reporting comes from consumption figures on the agreement line (released, fulfilled, remaining) or, in SAP, from the document flow between contract items and order items, not from a separate "off-contract" order.

### Cited Findings
- Dynamics 365: "The same sales order can include both lines that aren't related to a sales agreement and lines that have a commitment for a sales agreement." Only linked lines "contribute to fulfillment". The Fulfillment tab shows linked totals and the remaining quantity. — [Microsoft Learn: Sales agreements overview](https://learn.microsoft.com/en-us/dynamics365/supply-chain/sales-marketing/sales-agreements)
- Oracle Fusion: "If the contract doesn't include an item, you can still add it to the sales order, but the order won't apply an adjustment." — [Oracle Fusion 26B Sales Agreements](https://docs.oracle.com/en/cloud/saas/supply-chain-and-manufacturing/26b/fauom/sales-agreements.html)
- Oracle EBS: each order line is assigned to an agreement and agreement line. Released and fulfilled quantities update on the agreement line. Promotional lines added to a release do not carry the agreement information. — [Oracle EBS 12.1 OM Implementation Manual](https://docs.oracle.com/cd/E18727-01/doc.121/e13408/T335476T459403.htm)
- SAP: contract values update only on item-level assignment. The document flow links contract items to release-order items. — [SAP Learning](https://learning.sap.com/courses/defining-outline-agreements-in-sap-s-4hana-sales/working-with-value-contracts); [open-exam-prep (secondary)](https://open-exam-prep.com/study-guides/sap-s4hana-sd/sales-documents-orders/outline-agreements)
- Over-quantity under a contract can become an off-contract line. In Dynamics, saving a quantity above an enforced maximum removes the contract link from that line. — [Microsoft Learn](https://learn.microsoft.com/en-us/dynamics365/supply-chain/sales-marketing/sales-agreements)
- In SAP CRM, a release placed against an already completed contract is not linked to it, and a completion rule can split a quantity-contract item at the target. — [SAP Help CRM 7.0](https://help.sap.com/saphelp_crm70/helpdata/en/49/916d5c4644200ce10000000a42189c/content.htm)

### Inferences
- A realistic CRM model has a contract-line lookup on each order line, with consumption counted only from linked lines. That gives three options for the over-quantity case:
  1. warn and allow, so the contract shows overconsumption (SAP default);
  2. block, or allow only with an authorised override (EBS flags);
  3. break the link, or split the line, so the excess is priced and reported as off-contract (Dynamics "remove link", SAP CRM "split at target").
- Items not in the contract are best shown as normal unlinked lines on the same order. No major ERP found here requires a separate order for them.
- "Off-contract" reporting is generally derived as order lines with no agreement reference, or contract consumption compared with the order total. I found no vendor that ships a named standard "off-contract lines" report.

### Gaps
- I found no vendor documentation for a standard report that splits one order's lines into on-contract and off-contract. That reporting appears to be built per implementation (unverified).
- I did not research Infor, Epicor, NetSuite or Business Central blanket orders, which could add further patterns.
