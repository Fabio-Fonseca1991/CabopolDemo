# Rules for changing the org

Follow these before changing the org or this repository. The first section holds the project's standing rules, set by the project owner. The rest are lessons from things that have already gone wrong.

## Standing rules

1. **Get explicit approval before changing the org or its configuration files.** Approval of one phase doesn't cover the next. Once a design is approved, build it, and only ask again if something new changes what was approved or the step is destructive.
2. **Never deploy the whole of `force-app`.** It is a reference copy. Deploy only explicitly selected components from `cabopol-app`.
3. **Don't delete, deactivate, rename or replace existing metadata** without explaining the impact and getting approval. Check dependencies first.
4. **Keep secrets and real data out.** No secrets, tokens, real personal data or business records in analysis files, prompts or reports, and never print login URLs.
5. **Don't invent data that looks real.** Nothing that could pass for a real customer, official price, real invoice or confirmed certification. Every price is illustrative and must never be presented as official. Don't copy data from the reference CRM screenshots.
6. **Commit or push only when asked.**
7. **If a job is faster for the project owner to do by hand, say so and guide them.** Explain unclear things in simple language.

## Before deploying

- **The team edits this org directly, so pull first.** Retrieve the page or layout right before changing it, then check `SetupAuditTrail` right before deploying.
- **An open App Builder tab can overwrite your deployment** when someone saves it later. This has already reverted a translation. Ask people to close App Builder and reload.
- **Leave the Home page and the AI summary to the teammates building them**, unless asked.
- **Don't put Days Overdue back on the Customer 360 panel.** It was removed on purpose.
- **This org requires tests when Apex deploys.** Use `--test-level RunSpecifiedTests`. A deployment's `numberTestsCompleted` shows 0 even when the tests ran, so run them separately with `sf apex run test` for real numbers. A synchronous run can only take one class.
- **For deletions, validate first** with `sf project deploy validate` and a destructive manifest. Remove the local files afterwards.
- **Retrieved CRM Analytics app files list who it is shared with by username.** Strip the `<shares>` block from `wave/Cabopol.wapp-meta.xml` before committing; the sharing stays in the org. Data, schedules and sharing don't deploy: after a deploy to another org, run `CabopolAnalyticsDatasets.refresh()`, `CabopolAnalyticsRefreshJob.scheduleHourly()` and share the app again.
- **A new tab deployed by metadata is hidden** until a permission set gives it visibility, as `Cabopol_Demo` does for Insights.
- **Deploying a changed prompt template does not change its published version**, even when the deploy reports success. Remove both version IDs from the source, deploy, read the new ID back, and set it as active.
- **`scripts/cabopol/generate_cabopol.py` is out of date.** It doesn't know about the Home page or about edits made in the org, and running it overwrites files. Don't use it without checking `git diff`.
- **Use the CLI from PowerShell, or `sf.cmd` from Python.** The `sf` in Git Bash doesn't work on this machine. PowerShell 5.1's `Set-Content -Encoding utf8` adds a byte-order mark that breaks anonymous Apex files, so write them another way.
- **Apex ignores case.** A constant `DELIVERED` and a field `delivered` are the same name, and a method called `order` clashes with the Order type. Pick names that differ by more than case.
- **A `$CustomMetadata` value in a formula field came back as text at run time.** `Quote.Requires_Approval__c` deployed fine, then every quote save on a Cabopol deal failed through the validation rule that reads it, until the two limits were written into the formula. Keep `Cabopol_Quote_Approval__mdt` and that formula in step. After deploying a formula, save a record to prove it.
- **Administrators see new fields only through the Cabopol Demo permission set.** The Admin profile has them switched off, so add every new field to the permission set, or anonymous Apex and pages can't see it.
- **A permission set needs read access to an object's parents** before it can grant access to the object: Contract Line needed Contract, which needed Account, which needed Contact.
- **`new AuraHandledException(message)` hides its message** from tests and logs, which see only "Script-thrown exception". Call `setMessage(message)` as well; `DealDeliveryPanelController.userError` does this.

## Data

- **Don't set a demo Order to Activated.** That fires the active `RC_` flows, which create assets and billing records. Clearing an order's contract also starts `RC_Order_Contract_Creation_and_Association`, but it stops when the order has no subscription products, as all demo orders are; this was checked on 2026-11-07.
- **A Cabopol deal can't be closed, Won or Lost, while it has an order that isn't Delivered** (validation rule `Close_Only_Without_Open_Orders`). Inserting a deal already closed is allowed, because Open Orders is 0 until orders are added.
- **A Cabopol deal can't be closed as Won by hand until everything is delivered.** Scripts that load won deals insert them as Closed Won (the check only runs on an update), or deliver their orders first. Delivering the last order closes the deal by itself.
- **A contract line with 0 contracted is deleted on the next recalculation**, because it means the material is not in the contract. Add a material to a contract with its tons, or through Yes on the order's question.
- **Contract lines' Ordered, Shipped and Delivered are calculated.** Change orders, not those fields. Run `ContractDeliveryService.recalculate` for a contract if its figures ever look wrong.
- **An order created on a contract deal takes the contract.** To create one outside the contract, insert it without the deal and then set its Opportunity, as `build_contract_demo.py` does. Clearing an order's Contract also works while it is Draft, but starts the `RC_` flow described above.
- **New Cabopol orders need a quote or Order Source = Integration** (validation rule `Order_From_Quote`). Scripts that load historical orders send `Order_Source__c = Integration`; call-offs send the synced quote and Shipment. Test classes too: `CabopolTestDataFactory.buildOrder` marks its orders Integration, and the test orders in `CabopolAISummaryTest` and `CabopolHomeControllerTest` were marked the same way on 2026-11-09, with the project owner's approval. Run all nine Cabopol test classes after changing a rule like this; a run of only the affected classes missed those two.
- **Order dates take today's date when left blank.** A script that sets an old order to Shipped or Delivered must send `Shipped_Date__c` and `Delivered_Date__c` in the same update, or the order looks shipped today. `load_demo_data.py` and `build_contract_demo.py` already do.
- **Change demo records in place. Don't delete and reload**, unless that is the task. Records made by teammates sit on demo customers and are not in the manifest. To reload, use `load_demo_data.py` and `cleanup_demo_data.py`.
- **Every deal with an order has a transportation answer on its synced quote.** Won deals say No on purpose, so their amounts match the invoices; don't switch them to Yes without asking, as it raises past amounts and the Home page totals.
- **The AI summary is on, so changing related records queues AI work.** Before any bulk change or data reload, check with its owner whether to set `Enabled__c` to false on `Cabopol_AI_Summary_Config__mdt`, so it doesn't queue a summary for every affected customer.
- **API inserts of leads fire the assignment rules.** Send the header `Sforce-Auto-Assign: FALSE`. Create leads without a phone number first, because the SDO flow `SDO_Service_Lead_On_Create` sends an SMS, and add the phones afterwards. `add_demo_leads.py` already does this.
- **Campaigns need a login with the Marketing User setting.** Only the second admin login has it. Campaign member statuses take the language of the user who creates the campaign.
- **When updating a deal line by API, send `UnitPrice` along with `Quantity`.** If only `Quantity` is sent, Salesforce keeps the line total and changes the unit price: 31,000 × 2.10 became 62,000 × 1.05. Editing in the browser is not known to have this problem.
- **Test with real records in a rolled-back transaction.** In anonymous Apex, set a savepoint, make the change, roll back, then throw an exception carrying the results. Flows can have side effects, and this leaves nothing behind.

## Checking your work

- **In tests, keep queries out of loops before `Test.startTest()`.** A helper that queried inside a 251-record loop used up the 100-query limit before the code under test ran, which looked like a problem in the automation.
- **Validation is not enough.** Real pages and data have repeatedly found defects that a successful deployment did not. Look at the screen, and confirm the page has finished loading before believing a check. A count of 0 on a half-loaded page proves nothing.
- **Automated browsers can mislead here.** Playwright doesn't find the Draft with AI button. Start Sync shows "Sorry to interrupt: CSS Error" in Playwright, even in a visible window, while it works in a real browser. If a standard button fails only under automation, ask a person to try it before treating it as an org fault.
- **Fields can go missing from pages because of a stale cache.** After one deployment that both added and deleted fields on Opportunity, Lightning pages kept using the old field list: the new fields didn't show and the deleted ones were still listed, while the REST API was correct. Redeploying the unchanged page did nothing. Deploying a small real change to a field on that object fixed it straight away. Why the cache went stale wasn't established.
- **`uiBehavior` read-only on a page doesn't stop administrators from editing the field.** The pencil stays. If a value must not be edited on a page, use a formula field.
- **Check figures against the source page, not a search summary.** One transport rate came from a summary and turned out to be on no page that could be opened.

## Repository

Keep passwords, tokens, login links, org IDs, record IDs, usernames and real personal data out of tracked files. Scripts take real addresses as arguments. `force-app/` stays ignored.
