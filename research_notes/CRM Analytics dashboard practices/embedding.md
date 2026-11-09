# Embedding CRM Analytics dashboards in Lightning Experience (2023-2026)

Research date: 2026-11-09. Retrieval caveat: developer.salesforce.com returned HTTP 403 to direct fetches and help.salesforce.com returned only its JavaScript shell or a CAPTCHA. Developer-doc pages were read through a text proxy (r.jina.ai), so they are the real pages. **The help.salesforce.com article bodies ("Embed Dashboards in Lightning Pages", "Filter and Selection Syntax for Embedded Dashboards") could not be read directly.** What these notes attribute to them comes from search-engine extracts of those pages, and is flagged where it matters.

## 1. The Lightning "CRM Analytics Dashboard" component: properties, heights, app vs record pages, dark mode

### Takeaway
There are two components with the same purpose and different defaults. One is the newer LWC, `wave-wave-dashboard-lwc` (shown in App Builder as "LWC CRM Analytics Dashboard"). The other is the older Aura `wave:waveDashboard` (shown as "CRM Analytics Dashboard"). Either one needs exactly one of dashboard ID or developer name. Height is a fixed number of pixels, 300 by default, so a full-width dashboard tab needs an explicit height, roughly 750 px or more. Dark mode is still incomplete, and Analytics is reportedly one of the areas it does not fully cover yet.

### Cited Findings
**Component identity**
- `wave-wave-dashboard-lwc` shows a CRM Analytics dashboard on a Lightning page, and `wave-community-dashboard` does the same in Experience Cloud. The drag-and-drop component "LWC CRM Analytics Dashboard" is available in both Lightning App Builder and Experience Builder. You can also build your own LWC that drives either component in code. Only one attribute is required (`dashboard` or `developer-name`), and every other attribute has a default — [Lightning Web Component for Analytics Dashboards](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-lwc-overview.html)
- The Aura component reference says it "Adds a Tableau CRM dashboard to a Lightning Experience page". It is available in Lightning App Builder as a drag-and-drop component, it can be used inside your own component or a Visualforce page as `wave:waveDashboard`, and users can drill in and explore inside the frame — [Wave Dashboard component reference](https://developer.salesforce.com/docs/component-library/bundle/wave:waveDashboard/documentation)

**LWC attributes (`wave-wave-dashboard-lwc`)**, from [Attributes for the LWC for Analytics Dashboards](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-lwc-attributes.html):
- `dashboard` (string): the 18-character ID, which starts with `0FK`. Required if `developer-name` is absent, and the two can't be used together.
- `developer-name` (string): the dashboard's developer name. Required if `dashboard` is absent. **So the LWC does take a developer name directly.** This is the better choice for metadata that is deployed between orgs, because IDs change from org to org.
- `height` (integer): height in pixels, default **300**. `width` (integer) is optional, with no default stated.
- `show-header` (boolean, default **false**): a header bar with dashboard information and controls. The header appears automatically whenever `show-sharing` or `show-title` is true.
- `show-title` (boolean, default false). `show-sharing` (boolean, default false): shows the Share icon if the dashboard is shareable, and **needs a frame of at least 800x612 px**.
- `show-post-to-slack` (boolean): the Post to Slack icon in the header. Not available on `wave-community-dashboard`.
- `open-location` (string): where the dashboard opens when a user launches it in its own page.
- `hide-on-error` (boolean, default false): if true, a dashboard with an error is hidden. If false, it shows without data.
- `enable-notifications` (boolean, default **false**) and `enable-subscriptions` (boolean, default **false**): widget notifications, and subscriptions to widgets.
- `record-id` (string): the ID of the entity the dashboard is displayed with.
- `state` (string): the filters or selections to apply. The syntax is in the help article "Filter and Selection Syntax for Embedded Dashboards". The LWC uses `state` here where the Aura component uses `filter`.
- `page-id` (string): the dashboard page to show first. This is useful for multi-page dashboards.
- `context` (string), `dashboard-metadata` (object), `is-loaded` (boolean, default false; says whether the dashboard has fully loaded).
- The attributes page links to a separate "Methods" page for the LWC, which was not retrieved — [Reference for Analytics Dashboards LWC](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-lwc-reference.html)

**Aura attributes (`wave:waveDashboard`)**, from [Attributes for the Aura Component for Analytics Dashboards](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-attributes.html):
- `dashboardId` (`0FK...`) or `developerName`, one or the other. Older docs say the `developerName` can be found with the `describeDashboard` method of the `wave:sdk` component — [search extract of the Aura overview](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-aura-overview.html)
- `filter` (JSON string): applies selections or filters at runtime.
- `height` (integer, default 300).
- `showHeader` (boolean, default **true**): the header bar with dashboard information and controls, "such as the Open in Analytics icon and views menu".
- `showTitle` (default **true**). `showSharing` (default false; needs a height of at least 612 px).
- `openLinksInNewWindow` (default **true**): links to other dashboards open in a new window.
- `openLocation` (default `OPEN_IN_STUDIO`). The other values are `OPEN_IN_TAB` (opens in a Salesforce Lightning tab) and `HIDE` (removes the open icon).
- `hideOnError` (default false). Errors happen when the user lacks permission or the dashboard was deleted.
- `enableNotifications` and `enableSubscriptions` (default **true** on Aura). With the header shown they add icons, and a width of at least 400 px is recommended.
- `recordId`: the ID of the current entity.
- **Default conflict:** the Aura component defaults `showHeader`, `showTitle`, `enableNotifications` and `enableSubscriptions` to true. The LWC defaults all four to false. Same pages as above.

**Heights in practice**
- In the Trailhead project for a Home page, the height was set to **750** "because the default height shows only part of the dashboard". It also warns that a narrow browser window squeezes labels — [Trailhead: embed an analytics dashboard in a home page](https://trailhead.salesforce.com/content/learn/projects/embed-an-einstein-analytics-dashboard-in-lightning-experience/embed-an-analytics-dashboard-in-a-home-page)
- A practitioner example on an Account record page tab used Height 500 with Show Header false. It is from 2018, so old — [Aaron Winters, 2018](https://aaronwinters.com/embed-einstein-analytics-dashboard-in-salesforce-records/)

**Access**
- To see embedded dashboards, users need the CRM Analytics Platform permission set license. They also need the "Use CRM Analytics Templated Apps" permission for templated-app dashboards, or "Use CRM Analytics" for other dashboards — [Trailhead home page project](https://trailhead.salesforce.com/content/learn/projects/embed-an-einstein-analytics-dashboard-in-lightning-experience/embed-an-analytics-dashboard-in-a-home-page)

**Dark mode**
- Summer '26: dark mode is available in Performance and Unlimited editions for orgs that use SLDS 2 themes. An admin turns on "Let users enable dark mode" under Themes and Branding, and each user then chooses it in their profile menu — [Trailhead Summer '26 UX Designer maintenance](https://trailhead.salesforce.com/content/learn/modules/platform-user-experience-designer-certification-maintenance-summer-26/maintain-your-platform-user-experience-designer-certification-for-summer-26)
- Search extracts of that module, and a Spring '26 release summary, say dark mode is "not yet fully supported" in Analytics, Reports and Dashboards, Experience Builder, App Builder and Setup — [Time Technology, Spring '26 summary](https://time-technology.com/salesforce-insights/spring-26-salesforce-release-highlights/). **Contradicted:** a direct read of the Trailhead page returned no such list of exclusions. The text may have been in a collapsed section, or the extract was wrong. Treat it as unverified.
- Dark mode was earlier limited to Starter Edition (Winter '26), and Setup pages and builders were not supported — [Salesforce Ben](https://www.salesforceben.com/salesforce-dark-mode-is-back-what-admins-need-to-know/); see also [Admin blog: preparing your org for dark mode](https://admin.salesforce.com/blog/2025/the-admin-guide-to-preparing-your-org-for-dark-mode)

### Inferences
- For a full-width tab in a custom app, the LWC is the better choice. It takes `developer-name`, which survives deployment between orgs, and its defaults are lean (no header, title, notifications or subscriptions). Turn on `show-header` only if users need Open in Analytics, views or sharing. If sharing is wanted, the frame must be at least 800x612.
- The embedded dashboard has no "fill viewport" mode. Height is a fixed pixel number, so set it to about the dashboard's canvas height so the frame doesn't add a scrollbar of its own inside the page. The values seen in sources are 500 to 750 or more, and a full-page tab would use the height of the dashboard's grid layout.
- On a dashboard tab, `open-location` set to open in a Lightning tab, or to hide the icon, stops users being sent to Analytics Studio during a demo.
- Embedded CRM Analytics renders in its own frame with its own styling. With dark mode still marked incomplete for Analytics, expect a light dashboard inside a dark Lightning shell. Test in your own org.

### Gaps
- An official recommended height for app pages, and the maximum height App Builder allows: not found.
- The exact allowed values of the LWC's `open-location`: the LWC page gives no list. The Aura values (`OPEN_IN_STUDIO`, `OPEN_IN_TAB`, `HIDE`) are probably the same, but this is unconfirmed.
- Whether the LWC has an equivalent of `openLinksInNewWindow`: it isn't in the LWC attribute list.
- The full text of the help article "Embed Dashboards in Lightning Pages" ([help URL](https://help.salesforce.com/s/articleView?id=bi_embed_lightning.htm&language=en_US&type=5)), including the labels of the App Builder properties: it could not be extracted.

## 2. Dashboard as a Lightning tab directly vs an app page with the component; Analytics Studio

### Takeaway
The official embedding route is an app page (Lightning App Builder) with the dashboard component. The docs confirm a "Salesforce Lightning tab" is a supported target for the open icon (`OPEN_IN_TAB`). I found no current official source describing a dedicated "dashboard tab" type you can add straight to a custom app's navigation.

### Cited Findings
- `openLocation` can send users to Analytics Studio (`OPEN_IN_STUDIO`, the default) or to a "Salesforce Lightning tab" (`OPEN_IN_TAB`), or hide the icon (`HIDE`) — [Aura attributes](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-attributes.html)
- Trailhead's Financial Services Cloud admin module creates a new tab on a page and drags the CRM Analytics Dashboard component onto it — [Trailhead FSC: embed CRM Analytics dashboards in Lightning pages](https://trailhead.salesforce.com/content/learn/modules/crm-analytics-administration-for-financial-services-cloud/embed-the-crm-analytics-dashboards-in-lightning-pages)
- The help hub "Embed Dashboards Everywhere" covers embedding in Lightning pages, Visualforce, Experience Cloud and other places. Its body could not be extracted — [Help: Embed Dashboards Everywhere](https://help.salesforce.com/s/articleView?id=bi_embed.htm&language=en_US&type=5)

### Inferences
- The usual pattern is: a Lightning App Page with a one-region template, the dashboard LWC full width, a Lightning Page tab for that app page, and the tab added to the custom Lightning app. This keeps users in the app's navigation instead of moving them into Analytics Studio, the standalone "Analytics Studio" app with its own Lightning app context.
- Building with an App Page also lets you add other components later, such as a page header, related lists, or a second dashboard on another tab.

### Gaps
- No 2023-2026 official source found on a "CRM Analytics dashboard tab" type in Setup > Tabs, or on pinning a dashboard to an app's navigation without an app page. Check Setup in the org itself.
- The behaviour and navigation of the Analytics Studio app compared with a custom app: not researched for lack of budget.

## 3. Filtering an embedded dashboard by the record (filter JSON syntax), for Account pages

### Takeaway
Filters are JSON in the `state` attribute of the LWC, or the Filter / Filter String attribute of the Aura component. Values can be fixed or read from the page record with `$FieldName`, for example `$Id` or `$Name`. App Builder also has a point-and-click Filter Builder, with Locked and Hidden options.

### Cited Findings
- The help article "Filter and Selection Syntax for Embedded Dashboards" says JSON filter strings go in the Filter attribute of the LWC CRM Analytics Dashboard component, or the Filter String attribute of the Aura component. Values can be static, or taken from the page context "using the $ prefix like $<FieldName>" — [Help: Filter and Selection Syntax](https://help.salesforce.com/s/articleView?id=sf.bi_embed_filters.htm&language=en_US&type=5) (seen only through a search extract; the body could not be read directly)
- Behaviour described in the same help article (search extract):
  - Use the Filter Builder to make a dashboard show the data for each record page it appears on.
  - A filter created or edited in the Filter String box can't then be viewed or edited in the Filter Builder.
  - **Locked**: the Filters menu shows in the embedded header, but users can't change or delete the filters.
  - **Hidden**: the Filters menu doesn't show at all.
  - If a filter or selection can't be applied, it is ignored and the dashboard shows all its data with no selection. **It fails silently.**
- The JSON structure, from search extracts of the developer docs: a `datasets` object keyed by dataset developer name, holding an array of `{ "fields": [...], "filter": { "operator": ..., "values": [...] } }` or `{ "fields": [...], "selection": [...] }`. A `selection` highlights values and keeps all the data. A `filter` limits the data to the matching values. Measure filters wrap their values in an extra array (`[[value]]`). The dataset name in the filter must match the dashboard's dataset developer name — [Wave Dashboard reference](https://developer.salesforce.com/docs/component-library/bundle/wave:waveDashboard/specification) (search extract)
- A working record-page example using `matches` and `$Id` (2018, straight quotes restored): `{"datasets":{"Opportunities_with_Accounts":[{"fields":["AccountId"],"filter":{"operator":"matches","values":["$Id"]}}]}}` — [Aaron Winters](https://aaronwinters.com/embed-einstein-analytics-dashboard-in-salesforce-records/). A 2019 commenter got an error applying it, and no fix was posted.
- Trailhead's Account-page project uses the Filter Builder: Add Dashboard Filter, then Data Source = the dataset, Data Source Field = Account Name, Operator = Equals, Object Field = Account > Name — [Trailhead: filter an embedded dashboard](https://trailhead.salesforce.com/content/learn/projects/embed-an-einstein-analytics-dashboard-in-lightning-experience/filter-an-embedded-dashboard)
- A community answer: switching the Filter Builder to Filter String mode and using the `matches` operator fixed a filter that wasn't applying — [Trailblazer Community thread](https://trailhead.salesforce.com/de/trailblazer-community/feed/0D5KX00000kTIzz0AG) (search extract)
- Record-context filters only work where there is a record. On a Home page there is no record to take a value from, per the same community thread (search extract).
- The `wave:update` Aura event can apply a filter or selection to an embedded dashboard at runtime — [CRM Analytics Aura Events](https://developer.salesforce.com/docs/analytics/bi-dev-guide-sdk/guide/bi-sdk-web.html) (search extract)

### Inferences
- For Cabopol Account pages, filter on an ID field the dataset already carries, for example `AccountId` with the value `$Id`, rather than on Name. IDs are unique and don't break when an account is renamed. Use the `in` or `matches` operator in the Filter Builder, or in `state` on the LWC.
- Because bad filters fail silently, test the filter on an account known to have data, and on one known to have none.
- On a full-width app page there is no record, so leave the filter off there. Use the same dashboard, filtered, on the Account record page.

### Gaps
- The full operator list (`in`, `not in`, `matches`, `>=`, and so on), date-filter syntax, and examples with several datasets: they are in the help article, which could not be extracted.
- Whether `$` tokens work in the LWC `state` attribute the way they do in Aura `filter`: the help article (via extract) says the LWC's "Filter attribute" supports them, but the LWC attribute page calls it `state` and doesn't mention tokens.

## 4. Performance, user experience, and the Salesforce mobile app

### Takeaway
Official guidance on embedding performance is thin. The concrete points: the frame height is fixed, a narrow frame squeezes labels, and the header controls need minimum widths. Dashboards can have mobile layouts designed in the dashboard designer, and embedded dashboards do show in the Salesforce mobile app.

### Cited Findings
- A frame with a header should be at least 400 px wide when notifications or subscriptions are on, and sharing needs at least 612 px of height — [Aura attributes](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-attributes.html); the LWC sharing minimum is 800x612 — [LWC attributes](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-lwc-attributes.html)
- At the default height only part of the dashboard is visible, and narrow browser windows squeeze labels — [Trailhead home page project](https://trailhead.salesforce.com/content/learn/projects/embed-an-einstein-analytics-dashboard-in-lightning-experience/embed-an-analytics-dashboard-in-a-home-page)
- New data can take time to sync into dashboards. Trailhead suggests refreshing after about 10 minutes — [Trailhead FSC module](https://trailhead.salesforce.com/content/learn/modules/crm-analytics-administration-for-financial-services-cloud/embed-the-crm-analytics-dashboards-in-lightning-pages) (search extract)
- Dashboards can have a separate mobile layout. The default layout isn't optimized for small screens — [Trailhead: Take CRM Analytics on the go](https://trailhead.salesforce.com/content/learn/modules/wave_dashboard_designer_basics/wave_take_analytics_on_the_go) (search extract)
- A Consumer Goods Cloud Trailhead unit shows a field rep opening a dashboard embedded on her Home page in the mobile app — [Trailhead CGC: insights on visits](https://trailhead.salesforce.com/content/learn/modules/tableau-crm-dashboards-for-consumer-goods-cloud/get-nsights-on-your-visits-and-performance) (search extract)
- The component is responsive, and you can create record-page tabs for the mobile layout — [Aaron Winters, 2018](https://aaronwinters.com/embed-einstein-analytics-dashboard-in-salesforce-records/)

### Inferences
- To keep a page fast, use one dashboard per tab. Use `page-id` and multi-page dashboards rather than stacking several dashboard components on one page, since each frame loads its own dashboard. The usual CRM Analytics practice is to keep the number of steps (queries) per page modest, because every step runs a query when the page loads. Neither point comes from an official embedding source found here.
- For the demo, set the component height to match the dashboard's desktop layout height, and design a phone layout in the dashboard designer if it will be shown on mobile.

### Gaps
- No official 2023-2026 guidance found on lazy loading, step counts, or how embedded dashboards on non-visible tabs are loaded. Lightning generally defers rendering of components on inactive tabs, but no CRM Analytics-specific source confirms this.
- Whether the LWC dashboard component is supported on App Pages in the Salesforce mobile app, compared with Home or record pages: not confirmed.

## 5. Embedding with a custom LWC (lightning/analyticsWaveApi, wave-wave-dashboard-lwc): does it add value?

### Takeaway
A custom LWC adds value only when you need logic: picking the dashboard or filter at runtime, reacting to events, or drawing your own charts from SAQL/SQL results with `lightning/analyticsWaveApi`. For a static full-width dashboard tab, the standard App Builder component is enough.

### Cited Findings
- You can build your own LWC that drives `wave-wave-dashboard-lwc` or `wave-community-dashboard` in code — [LWC overview](https://developer.salesforce.com/docs/analytics/dashboard-component/guide/bi-dbcomp-lwc-overview.html)
- `lightning/analyticsWaveApi` is a set of wire adapters and functions built on the CRM Analytics REST API. `executeQuery` runs SAQL or SQL. It needs API version 52.0 or later, and works in Lightning Experience, Experience Builder sites and the Salesforce mobile app — [CRM Analytics API (lightning-analytics-wave-api)](https://developer.salesforce.com/docs/platform/lightning-component-reference/guide/lightning-analytics-wave-api.html); [CRM Analytics Lightning Web Components](https://developer.salesforce.com/docs/atlas.en-us.bi_dev_guide_rest.meta/bi_dev_guide_rest/bi_rest_lwc.htm) (search extracts)
- Separately, custom LWCs can be placed *inside* CRM Analytics dashboards (the "LWC in dashboards" developer guide) — [bi_dev_guide_lwc_in_db](https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_lwc_in_db.pdf) (search extract). Lightning events from custom components work when the dashboard is embedded in Salesforce pages, but not in Analytics Studio (search extract of the same family of docs).
- Summer '26 made custom LWCs in **Lightning (Reports and Dashboards) dashboards** generally available. That is a different product from CRM Analytics — [Trailhead Summer '26 UX Designer maintenance](https://trailhead.salesforce.com/content/learn/modules/platform-user-experience-designer-certification-maintenance-summer-26/maintain-your-platform-user-experience-designer-certification-for-summer-26)
- Community advice for custom charts: query the data and render it with a library such as Chart.js. This is not official guidance — [r/SalesforceDeveloper thread, Apr 2025](https://redlib.ssps.io/r/SalesforceDeveloper/comments/1jxru01/lwc_to_display_report_charts_i_have_been)

### Inferences
- A thin wrapper LWC around `wave-wave-dashboard-lwc` would make sense for these cases:
  - Computing the `state` JSON from the record, for example with a field the Filter Builder can't map.
  - Choosing a dashboard by developer name from custom metadata.
  - Watching `is-loaded` to show a placeholder while the dashboard loads.
- Otherwise it is extra code to deploy and test, and it adds no rendering benefit.
- A fully custom `executeQuery` chart gives full control over styling, including possible dark-mode support with SLDS 2 styling hooks. But you lose drill-in, faceting and Explore, which a demo of CRM Analytics is usually meant to show.

### Gaps
- The LWC "Methods" page, and any events the LWC emits: not retrieved.
- No source found comparing the performance of the embedded dashboard with a custom `executeQuery` component.
