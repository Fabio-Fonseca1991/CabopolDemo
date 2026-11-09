# CRM Analytics data layer options and trade-offs (2023-2026)

Scope: ways to get Salesforce records into CRM Analytics (CRMA) datasets for a small demo (7 datasets, under 500 rows each, EUR/RSD/MAD amounts converted to EUR), plus the security around them.

Note on sources: help.salesforce.com and developer.salesforce.com pages are rendered with JavaScript and returned "403" or empty shells to the fetch tool. The official guides were read as the current Salesforce PDF editions instead: *Analytics External Data API Developer Guide* (Winter '27, last updated 28 Aug 2026), *Analytics Security Implementation Guide* (Winter '27, last updated 22 Jul 2026), *Data Prep Recipe REST API Developer Guide* (Winter '27, last updated 9 Oct 2026) and *CRM Analytics REST API Developer Guide* (Winter '27, last updated 9 Oct 2026). Some Help article findings come from search-result extracts of the official article, and are marked as such.

## 1. External Data API (InsightsExternalData / InsightsExternalDataPart from Apex)

### Takeaway
The External Data API is a supported, long-standing (API v31+) way to push a CSV plus a metadata JSON into a dataset from any Salesforce API, Apex included. Its limits are far beyond what a 7 x 500-row demo needs: 40 GB per upload, 50 jobs per dataset per rolling 24 hours, 10 MB parts. Salesforce positions it for **external** data. For Salesforce-sourced data the official path is Data Sync plus recipes, and the API gives up sharing inheritance and native currency handling.

### Cited Findings
**Purpose and supported access**
- "You can integrate external data into CRM Analytics to make the data available for queries from lenses and designer. The External Data API enables you to upload external data files to CRM Analytics." Available in API version 31 and later. — [External Data API Developer Guide, Winter '27 (PDF)](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- "The following examples use SOAP API, but you can use any of the Salesforce APIs, such as REST API or Apex." The Web Services Connector converts the metadata JSON to Base64. With REST you must do that conversion yourself. — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- The documented steps are: (1) prepare a CSV and a metadata JSON; (2) connect; (3) insert an InsightsExternalData header row with the dataset name, format and operation; (4) split the data into 10 MB chunks and insert them as InsightsExternalDataPart rows; (5) set `Action` = `Process`; (6) monitor the header's `Status`. — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- "When the Action field is set to Process, a dataflow job is created and marked active. You can monitor the Status field of the header object to determine when the file upload is completed. After the Action field is updated to request processing, no user edits are allowed on the objects" (except a request to cancel). — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)

**Limits (official table)**
- 40 GB maximum file size per external data upload.
- 50 GB maximum for all external data uploads in a rolling 24-hour period.
- **50 maximum external data jobs per dataset in a rolling 24-hour period.**
- 32,000 maximum characters in a field.
- 5,000 maximum fields in a record, including up to 1,000 date fields.
- 400,000 maximum characters for all fields in a record.
- These apply "in addition to the general CRM Analytics limits". — [External Data API Limits, Winter '27 guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- Each part must be smaller than 10 MB. Larger data must be gzip-compressed first, then split (only gzip is supported). Part numbers must be a contiguous sequence starting at 1. — [InsightsExternalDataPart object, same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- Third-party figures for concurrent API calls conflict: 100 per org per a reseller page, 250 per org per an ETL vendor blog. Neither was confirmed against the official limits page. — [Tectonic](https://gettectonic.com/crm-analytics-limits/); [EigenX](https://www.eigenx.com/blogs/blog/http/sforcemaximizercom/how-to-load-millions-of-records-in-einstein-using-external-etl-tools)

**InsightsExternalData fields (Winter '27)**
- `Action` (picklist): `Abort`, `Delete`, `None`, `Process`.
- `Operation` (picklist): `Append`, `Delete`, `Overwrite`, `Upsert`.
- `Format`: `Csv`, `Binary`.
- `EdgemartAlias`: unique dataset alias, up to 80 characters.
- `EdgemartLabel`: display name, up to 255 characters.
- `EdgemartContainer`: the app developer name or ID that holds the dataset.
- `MetadataJson`: Base64 blob.
- `Mode`: `Incremental` or `None`.
- `NotificationSent`: defaults to `WarningsFailures`.
- `NotificationEmail`.
- `Status`: defaults to `New`.
- `StatusMessage`: "error or warning reason for the upload status".
- `SubmittedDate`.
- `Dataflow`: the ID of the dataflow that created the dataset (API v34+).
- `Target`: `Dataset`.
- `IsIndependentParts` and `IsDependentOnLastUpload`: reserved for future use.
- `LicenseType`: defaults to `EinsteinAnalytics`.
- Supported calls: create, delete, describeSObjects, query, retrieve, update, upsert.
- Source for all of the above: [InsightsExternalData object, same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- Updating data means setting `Action` = `Process` and `Operation` = `Append`, `Upsert` or `Delete`. `Mode` = `Incremental` gives faster uploads. If `Mode` is not set or is `None`, "the append is a bulk upload that processes data slower." — [Update the Data, same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- `isUniqueId` in the metadata marks the primary key and "is required for incremental extract. Only 1 field can be set to be the unique ID. Only text fields can be unique IDs." — [Metadata Format Reference, same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)

**Metadata JSON, field types, dates, numbers**
- Providing a metadata file is recommended. "Otherwise, every field is treated as text." — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- The metadata JSON has three sections: fileFormat, objects and fields.
  - fileFormat: `charsetName` must be UTF-8. `numberOfLinesToIgnore` defaults to 1 and must be set to 0 for a CSV without a header row, "or the first row of every data part upload may be lost".
  - objects: only one object definition is allowed.
  - fields: must be in the same order as the CSV columns.
  - Source: [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- The object section supports `rowLevelSecurityFilter`, a security predicate set at load time (for example `'OwnerId' == "$User.Id"`). — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- Field types are `Text`, `Numeric` and `Date`.
  - Numeric needs `precision` (up to 18) and `scale`, and "all numeric types require a default value". Text precision defaults to 255 and can go up to 32,000.
  - Numeric values cannot contain formatting. "$1,000.00 isn't a valid numeric value; the correct value is 1000.00."
  - Numeric values range from -36,028,797,018,963,968 to 36,028,797,018,963,967.
  - Source: [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- Date fields need a `format` from a fixed list, for example `yyyy-MM-dd'T'HH:mm:ss.SSS'Z'`, `yyyy-MM-dd HH:mm:ss`, `dd.MM.yyyy HH:mm:ss`, `MM/dd/yyyy hh:mm:ss a`. The timestamp part is optional.
  - "Dates must match the format exactly and can't have any extra text". For example, a value with extra milliseconds fails.
  - Two-digit formats reject one-digit date parts.
  - Optional attributes: `fiscalMonthOffset` (a non-zero value generates fiscal date fields), `isYearEndFiscalYear` and `firstDayOfWeek` (-1 means January 1, the default).
  - Source: [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- CSV and field rules:
  - At least one column must hold dimension values.
  - Field names must be alphanumeric or underscore, start with a letter, not end with an underscore, and not contain double underscores except a trailing `__c`.
  - Salesforce recommends field names of 40 characters or fewer.
  - Field values are not trimmed.
  - Source: [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- The Winter '27 edition does not list the `Status` picklist values. Its release notes section says only to check the Salesforce Release Notes for changes. — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)

### Inferences
- Volume is a non-issue for the demo: 7 datasets x 500 rows of CSV is a few hundred KB at most, so one part per dataset and well under 10 MB. The binding constraint is **50 jobs per dataset per 24 h**. An hourly Overwrite refresh (24 runs a day) fits.
- External Data uploads appear as dataflow jobs in the Data Monitor ("a dataflow job is created"). Whether they count toward the 60-run limit in section 4 is not stated. CSV uploads are reported not to count, and runs under 2 minutes do not count (see section 4), so tiny uploads very likely do not consume the run budget.
- Using it for Salesforce data means rebuilding in Apex what the platform otherwise provides:
  - currency conversion;
  - row-level security, either via `rowLevelSecurityFilter` or by setting the predicate later;
  - date formatting;
  - delete handling, since Overwrite each time avoids it.
- It does give a precise, code-reviewed, source-controlled transformation, and no recipe or WaveRecipe metadata to deploy. For a demo where the team edits the org directly, that is a legitimate trade-off.
- Overwrite is the simplest correct operation at this size. Upsert and Delete need a text `isUniqueId` column (the record Id), which adds complexity with no benefit at under 500 rows.
- Apex heap and callout considerations are not documented in the External Data guide. Building the CSV in a Queueable or Schedulable context keeps it within async heap limits. This is general Apex practice and was not verified in this research.

### Gaps
- No official statement found on whether External Data uploads count toward the "60 dataflow and recipe runs per rolling 24 h" limit.
- The current list of `Status` values (New, Queued, InProgress, Completed, CompletedWithWarnings, Failed, NotProcessed in older docs) is not in the Winter '27 guide text. The values were not verified for 2026.
- No official sentence was found saying "do not use the External Data API for Salesforce data". The positioning ("external data") is implicit.
- The official CRMA Limits help page (bi_limits) could not be rendered, so per-edition External Data limits were not checked.

## 2. Data Sync (Salesforce local connection) + Recipes (Data Prep), including multi-currency and deployability

### Takeaway
Data Sync plus a recipe is Salesforce's recommended path for Salesforce-sourced data. Syncs through the local connector do not use Bulk API entitlement, recipes can be run and scheduled via REST, and sharing inheritance works on synced objects. Currency fields arrive **converted into the Analytics Integration User's currency**, not as the record's own currency. Setting that user's currency to the corporate currency (EUR) yields EUR amounts with no extra logic, using static rates (Advanced Currency Management's dated rates are not applied).

### Cited Findings
**Setup and positioning**
- Data Sync extracts Salesforce (and remote) data into the Data Manager. Synced objects are then used as Connected Objects in Data Prep recipes. — [Trailhead: Extract Salesforce Data into CRM Analytics](https://trailhead.salesforce.com/modules/wave_enable_data_integration_basics/units/wave_extract_salesforce_data)
- "Data Sync is enabled by default if you turned on CRM Analytics after the Winter '20 release" (search extract of the official Help article). — [Help: Considerations When Creating or Updating Dataflows with Data Sync](https://help.salesforce.com/s/articleView?id=sf.bi_integrate_considerations_updating_dataflows_replication.htm&language=en_US&type=5)
- Practitioner guidance (Aug 2026, Mark Tossell, explicitly not an official Salesforce blog):
  - Use incremental sync by default; for local objects it "tracks change via the SystemModstamp field".
  - SystemModstamp misses hard deletes, so "Schedule a full sync weekly or monthly during off-peak hours".
  - Put filters in the connection settings using SOQL WHERE syntax.
  - Syncs via the local connector (SFDC_LOCAL) "do not consume your org's Bulk API entitlement".
  - "Turn on Data Sync failure notifications in Analytics Settings."
  - Source: [Salesforce Blogger: CRM Analytics Data Platform Best Practices](https://www.salesforceblogger.com/2026/08/31/crm-analytics-data-platform-best-practices/)
- Same source:
  - Recipes are "the recommended path for all new development". Prefer event-based recipe schedules that run "automatically after its upstream data sync completes".
  - "Tightly packed event-based or time-based schedules cause jobs to queue and get canceled."
  - A predicate set by hand in the UI "is erased every time the recipe regenerates the dataset". Set it on the recipe Output node instead.
  - Source: [Salesforce Blogger, 2026](https://www.salesforceblogger.com/2026/08/31/crm-analytics-data-platform-best-practices/)
- The Integration User extracts the data and has View All Data. "If the dataflow is configured to extract data from an object or field on which the Integration User does not have permission, the dataflow job fails." Restrict sensitive fields by editing a clone of the "Analytics Cloud Integration User" profile. — [Analytics Security Implementation Guide, Winter '27 (PDF)](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)

**Multi-currency**
- Sync runs as the Analytics Integration User, so "the sync converts all of the currency-type fields into the currency selected on the Analytics Integration User", whatever each record's CurrencyIsoCode. The author recommends setting that user's currency to the corporate currency.
  - Exchange rates come from the CurrencyType sObject, which can be synced and joined on CurrencyIsoCode in a recipe to get original-currency amounts back (formula `"ConversionRate.ConversionRate" * ExpectedRevenue`).
  - "Advanced Currency Management is turned off" and "Dated Exchange Rates are not considered" in the method.
  - Source: Jan Binder, 25 Mar 2024, [aboutsalesforce.com: How to manage multi-currency in CRM Analytics](https://www.aboutsalesforce.com/2024/03/how-to-manage-multi-currency-in-crm-analyticstics.html)
- An older blog says CRMA "does not support multiple currency" and only extracts in the Integration User's default currency. Its description of the mechanism (Integration User currency) agrees; its "no support" claim conflicts with newer write-ups. — [Salesforce-Trailblazer](https://salesforce-trailblazer.com/einstein-analytics-multi-currency/); a 2019 write-up on the same Integration-User mechanism: [salesforceblogger.com, 2019](https://www.salesforceblogger.com/2019/08/26/but-thats-not-my-preferred-currency/)
- A community report: CRMA converted a custom object's Total Price to the org currency (EUR) with more variance than expected, while standard Opportunity conversion looked right. The thread was unresolved. — [Trailblazer Community thread](https://trailhead.salesforce.com/trailblazer-community/feed/0D5KX00000jAQk30AG)
- The corporate currency is the base of all conversion rates; the personal currency is each user's default for reports. — [International Organizations: Using Multiple Currencies, Winter '27 (PDF)](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/salesforce_using_multiple_currencies.pdf)

**Recipes: REST run and schedule, deployability**
- Recipe REST API (Connect REST):
  - GET `/wave/recipes` lists recipes. You can filter by format and by license type (`EinsteinAnalytics`, `Sonic`, `MulesoftDataPath`, `Cdp`); page size is 1-200 (default 25).
  - GET `/wave/recipes/<id>?format=R3` returns the definition, the schedule attributes and `targetDataflowId` (prefix 02K).
  - **To run:** POST `/wave/dataflowjobs` with `{"dataflowId": "<targetDataflowId>", "command": "start"}`. To stop: PATCH `/wave/dataflowjobs/<jobId>` with `{"command": "stop"}`.
  - **To schedule:** PUT, GET or DELETE `/wave/asset/<recipeId>/schedule`.
  - Recipes created in v48 or later are R3 only.
  - Notifications default to `warnings` and can be set with PUT `/wave/recipes/<id>/notification`.
  - Source: [Data Prep Recipe REST API Developer Guide, Winter '27 (PDF)](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/salesforce_recipes_api.pdf)
- LWC `createDataflowJob` is the equivalent of "Run Now" for a recipe (command `start`). — [LWC reference: createDataflowJob](https://developer.salesforce.com/docs/platform/lwc/guide/reference-analytics-create-dataflow-job.html)
- Deploying recipes as metadata:
  - The WaveRecipe metafile names its associated WaveDataflow, which must be retrieved and deployed with it.
  - The CLI's list-metadata does not show the recipe's WaveDataflow, so it has to be retrieved by API name (CLI issue #2806).
  - Deployment moves metadata, not data: recipes must be run after deploy, and schedules re-set.
  - Sources: [forcedotcom/cli issue #2806](https://github.com/forcedotcom/cli/issues/2806); [Salesforce Blogger: Uncovering Deployment Techniques (2020)](https://www.salesforceblogger.com/2020/06/15/uncovering-deployment-techniques-for-einstein-analytics/)

### Inferences
- For EUR/RSD/MAD to EUR, Data Sync is the lowest-effort path if:
  - the org's corporate currency is EUR, and the Analytics Integration User's currency is EUR;
  - the demo accepts static conversion rates.
  Then synced `Amount` and other currency fields are already EUR. Converted amounts from a REST/Apex extract would need explicit `convertCurrency()` or CurrencyType math.
- Check the shared SDO org's corporate currency first. SDO orgs are often USD corporate. If the corporate currency is not EUR, changing it on a shared org is a high-impact change. Setting the Integration User's currency to EUR, or a recipe join to CurrencyType, are the alternatives.
- Recipe-as-metadata is possible but brittle. You need WaveRecipe plus a hidden WaveDataflow, deployed by explicit name, and schedules do not travel. On a team org that is edited directly, recipes built in the UI drift from source control.

### Gaps
- No official Help text was retrievable stating the Integration-User currency behavior, or how Advanced Currency Management and dated rates are treated. The evidence is practitioner and community sources only.
- Official Data Sync limits (maximum synced objects, fields per object, sync frequency) were not retrieved. The REST limits enum includes `MaxReplicatedObjects` ("Maximum number of connected objects"), but not the value.
- No official confirmation found of a minimum interval for Data Sync schedules.

## 3. Legacy dataflows: status and migration

### Takeaway
Dataflows are in maintenance mode: no new features, recipes recommended, and a Data Manager "Convert to Recipe" tool exists. As of 2026 there is no announced end-of-life date. A Metadata API setting for creating "legacy dataflows" appears to exist (API 67.0, Summer '26), which is consistent with creation being opt-in, but the default could not be confirmed from an official page.

### Cited Findings
- Salesforce (Spring '23 product blog): support for dataflows "will end in the near future", and recipes are available now for better performance. "Convert to Recipes" in Data Manager generates recipes and leaves the original dataflow and its sync schedule unchanged. — [Salesforce blog: CRM Analytics Spring Release](https://www.salesforce.com/blog/crm-analytics-spring-release/)
- 2026 practitioner view:
  - Dataflows are "in maintenance mode" and "receive no new features".
  - "There is no announced end-of-life or forced cutover date; plan migration on your own timeline."
  - Convert to Recipe is "tool-assisted, not a clean one-click port".
  - Source: [Salesforce Blogger, Aug 2026](https://www.salesforceblogger.com/2026/08/31/crm-analytics-data-platform-best-practices/)
- 2022: the 15-month clock would start once dataflow end-of-life was formally announced in release notes. — [Salesforce Blogger: Next-gen Visual Data Prep (2022)](https://www.salesforceblogger.com/2022/05/24/next-gen-visual-data-prep-whats-happening-with-dataflows-and-recipes/)
- A "Manage Dataflows" legacy workspace remains, mainly for existing customers whose Historical Trends still rely on dataflows. — [Cloudaware docs: Data Manager](https://docs.cloudaware.com/platform/advanced-analytics/ingestion/data-manager/)
- A search extract of the Metadata API AnalyticsSettings page lists a field `enableCreateLegacyDataflows` (API 67.0+). The description shown in the extract was mismatched, and the page itself returned 403. — [Metadata API: AnalyticsSettings](https://developer.salesforce.com/docs/atlas.en-us.api_meta.meta/api_meta/meta_analyticssettings.htm)
- External Data API uploads still create "a dataflow job" internally, and the header has a `Dataflow` system field. This is an internal mechanism, not a user-authored dataflow. — [External Data API guide, Winter '27](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)

### Inferences
- Do not build new dataflows for the demo. Use recipes, or the External Data API.
- If the "new creation disabled by default" premise matters, check the org's AnalyticsSettings (`enableCreateLegacyDataflows`) through a metadata retrieve rather than relying on documentation.

### Gaps
- No official release note was found that states dataflow creation is turned off by default in new orgs, or when that started. The exact label, default and API version of `enableCreateLegacyDataflows` are unconfirmed.

## 4. Refresh scheduling options and daily run limits

### Takeaway
Three schedulers are available:
- **Recipe or dataflow schedules:** time-based (minutely or sub-hourly, hourly, daily, weekly, monthly) or event-driven after the Salesforce Local sync.
- **Data Sync schedules:** time-based only.
- **Apex Schedulable plus the External Data API.**

All Data Manager jobs share an org-wide budget of **60 dataflow and recipe runs per rolling 24 hours**. Runs under 2 minutes and CSV uploads reportedly do not count. External Data has its own limit of 50 jobs per dataset per 24 h.

### Cited Findings
- "You can automate dataflows, recipes, and data syncs to run on a time-based schedule by hour, week, or month, on specific days of the week, or dates in the month."
  - "You can also set an event-based schedule to run a dataflow or recipe after the Salesforce Local connection syncs ... The event-based schedule applies to dataflows and recipes only and isn't currently available for data syncs."
  - Use PUT `/wave/asset/<assetId>/schedule`. The example is hourly every 3 hours from 2:30, stopping at 20:00, with a time zone.
  - Source: [CRM Analytics REST API Developer Guide, Winter '27 (PDF)](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_rest.pdf)
- Schedule frequency enum: `Daily`, `EventDriven`, `Hourly`, `Minutely` ("Run subhourly each day"), `Monthly`, `MonthlyRelative`, `None`, `Weekly`. — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_rest.pdf)
- The REST Limits resource (GET `/wave/limits`) exposes, among others:
  - `MaxDailyWorkflowExecutions`: "Maximum number of dataflow and recipe runs in a rolling 24-hour period";
  - `BatchTransformationHours`: maximum dataflow runtime per month;
  - `DatasetRowCount`: maximum rows across all datasets combined;
  - `MaxDailyUploadVolume`: maximum bytes of data files uploaded in a rolling 24 h;
  - `MaxRecipeOutRowsPerMonth`;
  - `MaxReplicatedObjects`.
  - This allows usage to be monitored in code. Source: [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_rest.pdf); [REST Limits Resource](https://developer.salesforce.com/docs/atlas.en-us.bi_dev_guide_rest.meta/bi_dev_guide_rest/bi_resources_limits.htm)
- From a reseller mirror of the Salesforce limits table, not verified against the official page:
  - maximum 60 dataflow and recipe runs per rolling 24 hours;
  - "Runs under 2 minutes, including data sync, don't count toward that limit";
  - when the limit is reached, no dataflow, recipe or data sync can run;
  - CSV uploads don't count;
  - Data Pipelines raises the recipe limit;
  - 48-hour maximum runtime per recipe or dataflow;
  - 100 dataflow definitions with data sync enabled.
  - Source: [Tectonic: CRM Analytics limits](https://gettectonic.com/crm-analytics-limits/)
- External Data: 50 jobs per dataset per rolling 24 h. — [External Data API guide, Winter '27](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- Practitioner guidance:
  - Match cadence to the latency need.
  - Prefer event-based recipe runs after the sync.
  - Leave buffers between runs, because tight schedules queue and cancel jobs.
  - Source: [Salesforce Blogger, Aug 2026](https://www.salesforceblogger.com/2026/08/31/crm-analytics-data-platform-best-practices/)

### Inferences
- Demo options, from simplest to most controlled:
  - (a) Data Sync on a daily or hourly schedule, with each recipe on an EventDriven schedule. There is nothing to code.
  - (b) An Apex Schedulable at 1-24 runs a day, each Overwrite-ing 7 datasets. That is 7 jobs per run, one per dataset, so up to 24 per dataset per day, under the 50 limit.
  - (c) Run on demand after loading demo data, via POST `/wave/dataflowjobs` for recipes, or the Apex job for External Data.
- With under 500 rows, every recipe or External Data job should finish in well under 2 minutes, so the 60-run budget is unlikely to bind. The SDO org is shared, though, and other teams' jobs consume the same org budget.
- Apex scheduled-job limits (100 scheduled Apex jobs per org) are a general platform limit not researched here.

### Gaps
- The official CRMA Limits page could not be rendered. The values of 60 runs, the 2-minute exclusion and the CSV exclusion rest on a secondary mirror, though `MaxDailyWorkflowExecutions` in the official REST enum confirms that the limit exists. The minimum interval for Minutely schedules was not found.

## 5. Row-level security: predicates, sharing inheritance, app sharing, demo good practice

### Takeaway
By default, anyone with access to a dataset sees every row. Row access comes from sharing inheritance (Salesforce sharing replicated for supported objects, such as Opportunity and Account) plus a mandatory backup security predicate, or from a predicate alone. App sharing (Viewer, Editor, Manager) controls access to the assets, not the rows. For one non-admin sales user, the fitting setup is: Viewer on the app; an ownership predicate (`'OwnerId' == "$User.Id"`) or sharing inheritance, with a `false` backup on the Opportunity-grain datasets; and the predicate set in the recipe output node or the External Data metadata so it survives refreshes.

### Cited Findings
**Default and model**
- "If a dataset does not have row-level security, users who have access to the dataset can view all records." — [Analytics Security Implementation Guide, Winter '27 (PDF)](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)
- "Most Salesforce orgs can use a combination of sharing inheritance and a backup security predicate ... For users with access to many of their own or shared records, like a CEO or dashboard builder, a security predicate is set as backup." "If you use sharing inheritance, you must also set a security predicate to take over in situations when sharing settings can't be honored." — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)

**Sharing inheritance**
- It covers role hierarchy, role, group, Apex-managed and team-based sharing for supported objects.
  - "Sharing inheritance is on by default in new Salesforce orgs." It is enabled in Setup > Analytics > Settings > "Inherit sharing from Salesforce".
  - With Data Sync, it is turned on per object in Data Manager > Connect > (object) > Row Level Sharing > "Sharing inheritance on".
  - The trade-off is "an increase in the time to complete data syncs, dataflow and recipe jobs, and queries".
  - Salesforce recommends testing in a sandbox.
  - Source: [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)
- Search extract of the official Help article:
  - A user is covered if they have "View All Data", or their access is granted by fewer than 3,000 sharing descriptors (ownership, sharing rules, manual sharing). Above that, the backup predicate applies.
  - "Without a security predicate, users not covered by sharing inheritance see no data." The default backup on existing datasets is `false`.
  - It only works for Salesforce users.
  - A Sharing Inheritance Coverage Assessment Report exists.
  - Source: [Help: Sharing Inheritance Limits and Considerations](https://help.salesforce.com/s/articleView?language=en_US&id=sf.bi_security_datasets_sharing_limits.htm&type=5)
- The Security Coverage REST resource reports whether an object is an eligible sharing source, and which records and users are not covered (v41.0+, with unsupported-records fields from v50.0). — [REST: Security Coverage Object resource (v53)](https://developer.salesforce.com/docs/atlas.en-us.232.0.bi_dev_guide_rest.meta/bi_dev_guide_rest/bi_resources_security_coverage_object.htm)
- The supported-object list conflicts:
  - an older blog lists Account, Case, Contact, Lead and Opportunity — [SimplySfdc 2021](https://www.simplysfdc.com/2021/02/einstein-analytics-sharing-inheritance.html);
  - a forum adds Campaign, Order and User, and says custom objects need predicates — [ExamTopics discussion](https://www.examtopics.com/discussions/salesforce/view/72771-exam-certified-tableau-crm-and-einstein-discovery-consultant/).
  - Not confirmed from the current official page.

**Security predicates**
- Syntax is `'<dataset column>' <operator> <value>`.
  - The expression is case-sensitive, has a maximum of 5,000 characters, and needs spaces around operators.
  - Values can be string literals (double-quoted), numbers, or `$User.<field>`. User fields can be of type string, number or multivalue picklist; boolean is not supported.
  - Operators: `==`, `!=`, `<`, `<=`, `>`, `>=` (the comparisons for measures only), `in` (multivalue picklist), `&&`, `||`.
  - "If you try to apply a predicate to a dataset and the predicate is not valid, an error appears when any user tries to query the dataset."
  - Source: [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)
- Predicates that use `$User` are evaluated with the Insights Security User's permissions. By default that user cannot read custom User fields; grant field-level security on a clone of the "Analytics Cloud Security User" profile. — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)
- The guide has worked examples for record ownership (on a CSV-built dataset), opportunity teams, role hierarchy plus ownership, and territory management. — [same guide](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)
- External Data metadata can carry the predicate (`rowLevelSecurityFilter`). — [External Data API guide, Winter '27](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_ext_data.pdf)
- Recipes: set the predicate on the Output node, because UI-set predicates are erased on regeneration. "Security predicates and sharing inheritance are not available with Direct Data for Data 360." — [Salesforce Blogger, Aug 2026](https://www.salesforceblogger.com/2026/08/31/crm-analytics-data-platform-best-practices/)

**App sharing**
- All users start with Viewer on the default Shared App. My Private App is personal. New apps are private, and the owner and admins are Managers.
- Viewer: view dashboards, lenses and datasets; see who has access; explore datasets they can view; save to apps where they are Editor or Manager.
- Editor: also save changes to existing assets (saving a dashboard needs the right PSL and permission) and update asset visibility.
- Manager: also change sharing and rename or delete the app.
- "If the underlying dataset is in a different app than a lens or dashboard, the user must have access to both apps."
- Assign at least one active Manager before deactivating an app's manager.
- Source: [same guide, App-Level Sharing](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_admin_guide_security.pdf)

### Inferences
- Demo good practice with one non-admin sales user:
  - (1) Keep the datasets and the dashboard in **one** app, so the "access to both apps" rule cannot cause a blank dashboard. Share it with the sales user, or a public group or role, as **Viewer**. Keep Manager with the admins.
  - (2) If the story is "the rep sees only their own deals", add an ownership predicate (`'OwnerId' == "$User.Id"`) to the Opportunity, Order and Quote-grain datasets.
    - With the External Data API, put it in `rowLevelSecurityFilter`. With recipes, put it in the Output node. Otherwise a refresh may wipe it.
    - Datasets of fictitious reference data (rates, products) can stay unrestricted.
  - (3) With Data Sync, sharing inheritance on Opportunity or Account mirrors the org's real sharing for free. The predicate then becomes a backup, and `false` is fine for a demo.
    - The SDO's OWD and sharing rules are shared with other teams and may give the rep wider access than the story wants. Test as the rep, using "log in as".
  - (4) The admin presenter usually has View All Data, which sharing inheritance covers, so the full view is shown when logged in as admin.
  - (5) Restrict the Integration User's field access if any real or sensitive fields exist. The demo data is fictitious, so this is low priority.
- An Apex-built External Data dataset carries no Salesforce sharing. Its only row security is the predicate the code writes, which makes predicate correctness a code-review item.

### Gaps
- The current official list of objects eligible as sharing sources was not retrieved.
- Whether sharing inheritance can be applied to datasets created through the External Data API (rather than via sync, recipe or dataflow) is not stated in the sources found. It is presumably not, because the sharing source must be a synced Salesforce object.
