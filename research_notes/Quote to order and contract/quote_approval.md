# Approval on Salesforce Quotes for EUR 500,000 and above (multi-currency, EUR corporate, RSD/MAD quotes)

Research date: 2026-11-09. Note on sources: help.salesforce.com, developer.salesforce.com object reference and admin.salesforce.com returned JS shells or HTTP 403 to the fetch tool, so several official facts come via search-result extracts of those pages or via secondary write-ups that link to them. Each item says which.

## 1. Classic Approval Processes vs Flow Approval Processes: recommendation, retirement, metadata, licensing

### Takeaway
Flow Approval Processes (approval orchestrations, introduced Spring '25) are where Salesforce is putting all new approval work. Help docs now label the old engine "Classic", but no end-of-life date has been published, and Classic still works and is fully supported. For one threshold and one approver step on Quote, either works. Classic is quicker to build, has a standard Submit button and an Approval History list, and is easy to test in Apex. Flow is the strategic choice but has known gaps.

### Cited Findings
- Flow Approval Orchestration came out in Spring '25 in two flow types: Autolaunched Approval Orchestration (no trigger) and Record-triggered Approval Orchestration. — [Salesforce Ben, A. Doroftei, Sept 2025 (Winter '26 update)](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Building blocks: stages and steps. An Approval Step is an interactive step that uses a screen flow for the approver's decision. A Background Step is an autolaunched flow, similar to workflow actions. An Evaluation Flow can handle complex criteria. A Decision element routes between stages. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Releases: Summer '25 added recall paths and fault paths on orchestration stages. Winter '26 added Debug mode for orchestrations and approval flows, plus the "Approval Designer" permission. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- The same independent 2026 write-up gives this timeline: Spring '25 introduced orchestrations and the Approvals Lightning app. Summer '25 added recall through "Manage My Approval Submissions". Winter '26 added work item reassignment to a user, queue or group, plus debugging. Summer '26 made Orchestration a standard feature. Winter '27 added history milestones and a `$Orchestration.Instance` variable. — [Salesforce Dictionary, Aug 20, 2026 (independent editorial)](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)
- Retirement status: "Salesforce has not published an end-of-life date for classic approval processes." There is no enforced update and no migration tool. The "Classic" label in help docs signals direction, not a deadline. — [Salesforce Dictionary, Aug 2026](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)
- Earlier signal: Salesforce "has stopped active development" on legacy approval processes (as with Workflow Rules). "There are no plans to end-of-life Legacy Approval Processes, but don't expect any more new features." — [UnofficialSF, A. Edelstein, Aug 2022](https://unofficialsf.com/understanding-your-approvals-choices-with-flow-orchestration/)
- One Summer '25 review reports a Setup banner suggesting Flow Approval Processes instead of Classic. — [Sikich, Summer '25 review (search snippet)](https://www.sikich.com/insight/salesforce-summer-25-key-updates-and-what-you-need-to-know/)
- Salesforce Ben does not say Classic is retiring. It recommends considering migration after reviewing Salesforce's migration considerations. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Licensing: approval orchestrations run "at no extra cost" and consume no automation credits. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Licensing: Flow Orchestration became a standard Flow type on Feb 18, 2026, "included in core Flow" with no add-on, subject to edition-based Flow limits. The old free tier of 600 orchestration runs a year applied "except for flow approvals". — [Salesforce Ben, M. Domingo, Feb 20 2026 (updated Apr 27 2026)](https://www.salesforceben.com/salesforce-removes-paywall-and-makes-flow-orchestration-free/); official post (403 to fetcher, seen only as a search extract): [Salesforce Admins blog, 2026](https://admin.salesforce.com/blog/2026/flow-orchestration-is-now-a-standard-flow-type)
- Classic licensing: "Unlimited usage without additional license costs". — [UnofficialSF 2022](https://unofficialsf.com/understanding-your-approvals-choices-with-flow-orchestration/)
- Gaps in Flow approvals compared with Classic:
  - There is no standard "Submit for Approval" button, so you need a custom button or action. — [Apex Hours, Aug 2025 (mod. Mar 2026)](https://www.apexhours.com/salesforce-flow-approval-processes/); [Salesforce Dictionary](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)
  - There is no "Approval History" related list. The Approval Trace component replaces it and can't be customized. — [Apex Hours](https://www.apexhours.com/salesforce-flow-approval-processes/); [Salesforce Dictionary](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)
  - Approvers can't manually pick the next approver; all approvers are set inside the Approval Step. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
  - Delegated approvers are not supported. — [UnofficialSF 2022](https://unofficialsf.com/understanding-your-approvals-choices-with-flow-orchestration/)
  - Classic and Flow approval requests don't appear together in one unified inbox or view. — search snippets citing [Salesforce Break, Aug 2025](https://salesforcebreak.com/2025/08/12/why-is-everyone-talking-about-salesforce-flow-approvals/)
- An orchestration can have at most 50 versions. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Deployment: an orchestration depends on its evaluation, screen and background flows, so a change set missing a child flow fails in the target org. Evaluation flows should start from the "Approvals Workflow: Evaluate Approval Requests" template, which requires the `approvalDecision` and `approvalComments` variables. — [Salesforce Dictionary](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)

### Inferences
- Metadata: a Classic process deploys as the `ApprovalProcess` metadata type (file `Quote.<Name>.approvalProcess-meta.xml`). A Flow approval deploys as one or more `Flow` files: the orchestration plus each child screen, evaluation or background flow. All of them can live in `cabopol-app/` and deploy with `sf project deploy`. The `ApprovalProcess` type name and file pattern come from general platform knowledge, not a page fetched here; the `platform-metadata-api-context-get` skill can confirm the schema.
- Edition: Enterprise Edition supports Classic approval processes. Since February 2026 it also supports Flow Orchestration and approval orchestrations without an add-on. Per-edition run limits were not found (see Gaps).
- Recommendation for a demo: if the demo should look "current" (Approvals app, Approval Trace, Orchestration Work Guide), use a Record-triggered Approval Orchestration. If speed, Apex testability and a standard Approval History list matter more, Classic is lower risk and still supported. Don't run both on the same object.

### Gaps
- The official help article on migrating from legacy approval processes, and the official "Flow Approval Processes Limits and Considerations" page, could not be fetched (help.salesforce.com renders through JS). Exact per-edition orchestration limits are unverified.
- I found no official Salesforce statement freezing Classic approval processes. Evidence that it is frozen comes from UnofficialSF (2022, written by a Salesforce PM) and from community commentary.
- The exact Flow metadata `processType` values for approval orchestrations were not confirmed from a primary source.

## 2. Multi-currency threshold: comparing the quote amount with EUR 500,000

### Takeaway
Quote amounts are in the quote's own currency (RSD or MAD). The common pattern is a formula field that converts to EUR with `CURRENCYRATE()` and an approval entry criterion on that field. `CURRENCYRATE` uses the static rates under Manage Currencies, not dated exchange rates. If Advanced Currency Management with dated rates must drive the threshold, look the rate up in `DatedConversionRate` with a Flow or Apex step and store it.

### Cited Findings
- A community report shows a formula using `CURRENCYRATE(TEXT(CurrencyIsoCode))` returning the corporate or Manage Currencies rate, not the latest dated rate. The answer given: CURRENCYRATE "does not take the latest dated currency rate"; it uses the rates on the Manage Currencies tab. — [Trailblazer Community thread](https://trailhead.salesforce.com/trailblazer-community/feed/0D54V00007T41QgSAJ)
- Dated rates live in the `DatedConversionRate` object, available only when Advanced Currency Management is enabled. Its `ConversionRate` field holds each currency's rate against the corporate currency, and the object can be queried with SOQL. — [Salesforce API reference, DatedConversionRate (older version page)](https://developer.salesforce.com/docs/atlas.en-us.192.0.api.meta/api/sforce_api_objects_datedconversionrate.htm); [Salesforce Field Reference, DatedConversionRate](https://developer.salesforce.com/docs/atlas.en-us.196.0.sfFieldRef.meta/sfFieldRef/salesforce_field_reference_DatedConversionRate.htm)
- Dated exchange rates explained: rates hold for date ranges, and they apply to opportunities and related items. — [Osher Digital](https://osher.com.au/blog/what-are-dated-exchange-rates-in-salesforce/)

### Inferences
- Suggested formula field: `Quote.Amount_EUR__c`, type Currency, returning EUR in a single-corporate-currency org. With corporate currency EUR, `CURRENCYRATE('RSD')` gives RSD per 1 EUR. So `GrandTotal / CURRENCYRATE(TEXT(CurrencyIsoCode))` (or `TotalPrice / ...`) is the EUR value. A Number type avoids the field being shown in the record's currency. Caution: a Currency-type formula on a multi-currency record is labelled in the record's currency (RSD), so a Number field named "Amount (EUR)" is clearer.
- Which total to use: decide between `TotalPrice` (after line discounts, before tax and shipping) and `GrandTotal` (adds tax and shipping) on business grounds. For a commercial-value threshold, `TotalPrice` is usual. These definitions come from general knowledge; the Quote object reference returned 403.
- Entry criteria: Classic entry criteria and Flow entry or start conditions can both use a formula field, so `Amount_EUR__c >= 500000` works in either. A record-triggered orchestration can also use a formula condition directly.
- Static vs dated: for a demo, static rates through `CURRENCYRATE` are simple and predictable. If Advanced Currency Management is on, the converted roll-ups on Opportunity use dated rates, so the quote's EUR figure (static rate) can differ from the opportunity's converted amount. Document this or keep the static and dated rates aligned. To use dated rates, add a before-save flow or Apex step that queries `DatedConversionRate` (where `IsoCode` = the quote currency and `StartDate <= QuoteDate < NextStartDate`) and stamps a rate or an EUR amount field. The approval then reads the stamped field.
- Avoid hardcoding the 500,000 in several places. Store it in a Custom Metadata record or a Custom Label and reference it from the formula, the validation rules and the flow. Formulas can read Custom Metadata through `$CustomMetadata.Type__mdt.Record.Field__c`.

### Gaps
- The official CURRENCYRATE help page could not be fetched (JS-rendered). Its "static rates only" behaviour rests on the community thread above, and Salesforce documentation also says formulas don't use dated rates, but I didn't retrieve that text. Test it in the org.
- Whether Classic approval entry criteria on a native currency field compare in the record's currency or the corporate currency was not confirmed from a source. Use the EUR formula field to avoid the ambiguity.

## 3. Quote specifics: Status values, locking, blocking PDF, email, sync and acceptance until approved

### Takeaway
Use the standard Quote Status picklist as the approval state. The approval moves it Draft → In Review → Approved or Rejected. Classic and Flow both lock the record while it is pending. Then gate the downstream actions (Create PDF, Email Quote, Start Sync, Accepted) with validation rules on Status plus visibility rules on the Lightning actions. Validation rules can't block the PDF button itself, only data changes, so visibility rules are the main control for PDF and Email.

### Cited Findings
- In Flow Approval Steps you can lock the record and allow approvers to edit it. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Locking in Flow approvals is set per step. With parallel stages, lock only in the first stage or runtime errors occur. — [Salesforce Dictionary](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)
- Community pattern: a validation rule blocks Opportunity Closed Won unless the primary quote's status is Approved or Accepted. — [Trailblazer Community](https://trailhead.salesforce.com/trailblazer-community/feed/0D54S00000A99BlSAJ)
- Community report: after quote approval, page-layout or Lightning-page changes hid the Create PDF buttons. Visibility rules on record-page actions are the lever, and they can misfire. — [Trailblazer Community](https://trailhead.salesforce.com/es-MX/trailblazer-community/feed/0D54S00000A8O47SAF)
- Integration caution: a validation rule on the object can block the approval engine's own field update. Guard the rule so it excludes records being processed by the approval. — [CloudSense support article](https://supportportal.cloudsense.com/article/131443-custom-validation-rule-blocking-click-approve-submission)

### Inferences
- Status mapping. The standard values per the brief and platform defaults are Draft, Needs Review, In Review, Approved, Rejected, Presented, Accepted, Denied:
  - Quote is saved with `Amount_EUR__c >= 500000` → Status `Needs Review` (before-save flow), optional.
  - Initial submission action or Flow background step → `In Review` (record locked).
  - Final approval → `Approved`, unlocked or kept locked as wanted.
  - Final rejection or recall → `Rejected` or `Draft`, unlocked.
  - Below threshold → the rep can move straight to `Approved` or `Presented`.
- Validation rules on Quote, using a Number formula `Amount_EUR__c`:
  - Rule 1 blocks setting `Status` to Approved by hand: `ISCHANGED(Status) && ISPICKVAL(Status,'Approved') && Amount_EUR__c >= 500000 && NOT(Approval_Granted__c)`. `Approval_Granted__c` is a checkbox that only the approval's final action sets; users get read-only FLS on it.
  - Rule 2 blocks Presented, Accepted or Denied unless approved: `Amount_EUR__c >= 500000 && NOT(Approval_Granted__c) && (ISPICKVAL(Status,'Presented') || ISPICKVAL(Status,'Accepted'))`.
  - Rule 3 blocks Start Sync before approval. Start Sync sets `Opportunity.SyncedQuoteId` (Quote `IsSyncing` is read-only), so the rule goes on Opportunity: `ISCHANGED(SyncedQuoteId) && NOT(ISBLANK(SyncedQuoteId)) && SyncedQuote.Amount_EUR__c >= 500000 && NOT(SyncedQuote.Approval_Granted__c)`. Check that cross-object `SyncedQuote.` references resolve in Opportunity validation formulas; this is unverified.
  - Rule 4 blocks amount changes after approval. Use a validation rule, or have a before-save flow reset `Approval_Granted__c` and Status to Draft when line totals change. Note that `TotalPrice` changes come from QuoteLineItem edits, which don't fire validation on Quote the same way. The roll-up recalculation does update Quote, so test it.
- Button gating: in the Quote Lightning record page (Dynamic Actions), add visibility rules for "Create PDF", "Email Quote" and "Start Sync" so they show only when `Approval_Granted__c = true OR Amount_EUR__c < 500000`. The Create PDF action generates a QuoteDocument. If needed, a before-insert trigger or flow on `QuoteDocument` can add a hard block; whether a record-triggered flow can be built on QuoteDocument is unverified.
- Locking: while a record is locked by an approval, only admins (Modify All) and, if allowed, approvers can edit it. Line-item edits on a locked quote are also blocked, because child QuoteLineItems follow the parent's lock (general platform behaviour, unverified here).

### Gaps
- Could not fetch the Quote object reference (403) to confirm the exact Status picklist defaults, the `TotalPrice` and `GrandTotal` definitions, or whether Start Sync can be blocked by a Quote-side rule.
- I found no official Salesforce guidance on a "quote approval best practice" status mapping. The mapping above is a reasoned design, not a sourced one.

## 4. Approver assignment without hardcoding users; auto-submit vs manual; recall and resubmission

### Takeaway
Route to a queue (for example "Quote Approvers EUR 500k") or to the submitter's manager, never to a named user. Classic supports Manager, a related user field, queues and named users. Flow approval steps support User, Queue or Group, and a user resource must hold a username. Auto-submit: Flow record-triggered orchestration does it natively; Classic needs a flow or Apex that calls Submit. Recall: Classic has a Recall option; Flow added recall paths in Summer '25. An amount change after approval should reset approval state through automation.

### Cited Findings
- Flow approval step assignees: User, Queue or Group. "A User resource must contain the username, not the User Id." The Opportunity example routes to the owner's manager by resolving the manager in the flow; "manager" is not its own assignee type. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Winter '26: work items can be reassigned to a user, queue or group. — [Salesforce Dictionary](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)
- Approvers act by replying to email with keywords or through the Orchestration Work Guide component on the record page. The Approvals Lightning app has list views for Approval Submissions, Submission Details and Work Items, and approvers can reassign from there. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- Record-triggered Approval Orchestration submits automatically on create or update. Autolaunched orchestration is submitted through a custom button, Apex or REST. — [Apex Hours](https://www.apexhours.com/salesforce-flow-approval-processes/)
- Recall: recall paths on orchestration stages came in Summer '25 (Salesforce Ben), and users recall through "Manage My Approval Submissions" in the Approvals app (Salesforce Dictionary). — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/); [Salesforce Dictionary](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)
- Classic supports delegated approvers; Orchestration doesn't. — [UnofficialSF 2022](https://unofficialsf.com/understanding-your-approvals-choices-with-flow-orchestration/)
- Classic submission from Apex: `setSubmitterId` must name an allowed submitter and defaults to the current user. Without `setProcessDefinitionNameOrId`, "the submission of a record for approval evaluates entry criteria for all processes applicable to the submitter". — [Apex ProcessSubmitRequest Class](https://developer.salesforce.com/docs/atlas.en-us.apexref.meta/apexref/apex_ProcessSubmitRequest.htm) (via search extract)

### Inferences
- Classic design: entry criteria `Amount_EUR__c >= 500000`. Approver: "Automatically assign using the user field Manager" (the submitter's or owner's manager), with a queue as fallback, or "Automatically assign to queue". The queue must support the Quote object; create it with `Queue` metadata and `<queueSobject><sobjectType>Quote</sobjectType>`. The Classic "related user field" option can point at a custom user lookup on Quote, such as `Deal_Desk_Approver__c`, filled by a flow from a Custom Metadata mapping by region or currency (RSD → Serbia desk, MAD → Morocco desk).
- Flow design: a record-triggered approval orchestration on Quote with entry condition "`Amount_EUR__c >= 500000` AND Status changed to Needs Review" (or "is created or edited to meet the condition"). The Approval Step is assigned to the queue, or to the manager's Username resolved with a Get Records on User.
- Auto vs manual: auto-submit on save is good demo theatre but can fire on every edit. Gate it with "only when the record is updated to meet the condition". Classic auto-submit needs a record-triggered flow with the "Submit for Approval" core action, or Apex `Approval.process`.
- Resubmission when the amount changes: after approval, a before-save flow detects `ISCHANGED(Amount_EUR__c)` or `TotalPrice` crossing the threshold, clears `Approval_Granted__c` and sets Status back to Needs Review or Draft. Users then resubmit, or the record-triggered orchestration fires again. While the record is locked during approval, amount changes are blocked anyway.

### Gaps
- No source fetched documented the Classic approver options (Manager or related user field) or queue support for Quote in a current help page; they come from platform knowledge.
- Whether a Flow approval step can target a "related user" field directly, without resolving the username first, wasn't confirmed beyond the Salesforce Ben note.

## 5. Testing in Apex and showing approval history on the Lightning record page

### Takeaway
Classic is easy to test: submit with `Approval.ProcessSubmitRequest`, approve with `Approval.ProcessWorkitemRequest`, then assert Status and the lock. On the record page, Classic uses the standard Approval History related list. Flow approvals use the Approval Trace component plus the Orchestration Work Guide.

### Cited Findings
- The official Apex example inserts a record, builds `Approval.ProcessSubmitRequest` with `setObjectId`, optionally `setSubmitterId` and `setProcessDefinitionNameOrId`, and calls `Approval.process(req)`. It then reads `result.getNewWorkitemIds()`, builds `Approval.ProcessWorkitemRequest` with `setAction('Approve')` and `setWorkitemId(...)`, calls `Approval.process()` again and asserts with `Assert.areEqual` / `Assert.isTrue`. — [Apex Developer Guide: Apex Approval Processing Example](https://developer.salesforce.com/docs/atlas.en-us.apexcode.meta/apexcode/apex_process_example.htm) (via search extract)
- `setSkipEntryCriteria(true)`, with a named process, bypasses entry criteria. — [ProcessSubmitRequest Class](https://developer.salesforce.com/docs/atlas.en-us.apexref.meta/apexref/apex_ProcessSubmitRequest.htm) (via search extract)
- Flow approvals: the Approval Trace record-page component shows status, comments, and assigned and reviewing users. The Orchestration Work Guide component (renamed from Flow Orchestration Work Guide) is where approvers act, and it can hide when empty. Custom report types exist for Approval Submissions, Work Items and Submission Details. — [Salesforce Ben](https://www.salesforceben.com/salesforce-spring-25-release-new-flow-approval-process-capabilities/)
- The Approval History related list does not work with Flow approvals; Approval Trace replaces it and can't be customized. Flow approvals store data in the `ApprovalSubmission`, `ApprovalSubmissionDetail` and `ApprovalWorkItem` objects. — [Salesforce Dictionary](https://salesforcedictionary.com/blogs/classic-approval-processes-to-flow-approvals-2026)

### Inferences
- Classic test plan (`QuoteApprovalTest`):
  1. Set up the currencies. CurrencyType rows can't be inserted in Apex tests, so rely on the org's existing RSD and MAD rates and read them with SOQL on `CurrencyType` to compute expected values.
  2. Create an Opportunity, a Quote in RSD above and below the EUR equivalent, and line items with a standard pricebook through `Test.getStandardPricebookId()`.
  3. Submit, then assert `Approval.isLocked(quoteId)` and Status = In Review.
  4. Approve the work item, then assert Status = Approved and `Approval_Granted__c`.
  5. Negative test: a below-threshold submit throws `DmlException` / `NO_APPLICABLE_PROCESS`, caught and asserted.
  6. Validation rule tests: setting Accepted without approval fails.
  - Query `ProcessInstance` / `ProcessInstanceWorkitem` for assertions.
- Flow approval testing: there's no `Approval.process` equivalent for orchestrations. Test record-triggered behaviour by DML and asserting `ApprovalSubmission` or `ApprovalWorkItem` rows (async orchestration timing in tests is unverified), or use Flow Builder Debug with rollback mode (Winter '26). This is a real cost of the Flow option for an Apex-tested repo.
- Record page: Classic → add the "Approval History" related list (Related List – Single or the page layout's related lists) to the Quote Lightning page. Flow → add "Approval Trace" and "Orchestration Work Guide" components to the Quote flexipage in `cabopol-app/`.

### Gaps
- I couldn't confirm whether orchestration work items are created synchronously inside an Apex test context. Verify before choosing Flow if Apex test coverage of the approval itself is required.
- The developer.salesforce.com pages returned 403 when fetched directly, so their content above comes from search extracts. The method names and behaviour match long-standing documented API.
