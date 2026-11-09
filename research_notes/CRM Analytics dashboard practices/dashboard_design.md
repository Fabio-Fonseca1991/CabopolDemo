# CRM Analytics Dashboard Design Best Practices (2023-2026), for a 4-page executive dashboard built as JSON

Source notes:
- **Primary source:** Salesforce's *Analytics Dashboard JSON Developer Guide*, Winter '27 edition, "Last updated: July 22, 2026". I downloaded it as a PDF from `https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_json.pdf` and read the full text. Citations below say "JSON Guide (W'27)". The same content is on the HTML pages at `developer.salesforce.com/docs/analytics/bi-dev-guide-json/...`, but those returned HTTP 403 to automated fetching.
- **Second primary source:** Salesforce's *Analytics Extended Metadata (XMD) Developer Guide*, Winter '27, from `https://resources.docs.salesforce.com/latest/latest/en-us/sfdc/pdf/bi_dev_guide_xmd.pdf`. Cited as "XMD Guide (W'27)".
- **Local evidence:** Salesforce's own **Revenue Insights** template dashboards, which are in this repo at `force-app/main/default/waveTemplates/RevenueInsights/dashboards/Revenue_Insights.json`. They are a real example of how Salesforce builds a multi-page sales dashboard in JSON. Cited as "Revenue Insights template (repo)". This is not a URL. The path is relative to the repo root.
- **Pages I could not read:** help.salesforce.com articles, Trailhead units (404/403), Packt, gyde.ai and Atrium blocked automated fetching. Where I use them, the finding comes only from a search excerpt and is marked "(search excerpt only)".

## 1. Recommended layout patterns: KPI row, charts, tables, pages, grid columns, rowHeight

### Takeaway
The grid is defined per layout in `state.gridLayouts[]`: `numColumns`, `rowHeight` ("normal" or "fine"), `style`, `selectors`, and `pages[]`. Each page has its own `widgets[]` placement list with column, row, colspan and rowspan. Salesforce's own Revenue Insights template has these features:
- a 48-column grid with "fine" rows and 0 px cell spacing
- 3 pages, navigated with `link` widgets whose `destinationType` is "page"
- containers as tinted header and KPI "cards"
- text widgets for labels
- compact number widgets for KPIs

Copy that pattern rather than the 9-column sample in the docs.

### Cited Findings
- The dashboard JSON has these top-level keys: `label`, `mobileDisabled`, `description`, `state`, `datasets`. `state` holds `dataSourceLinks`, `filters`, `gridLayouts`, `widgetStyle`, `steps` and `widgets` — [JSON Guide (W'27), "Dashboard JSON Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-properties.html)
- `gridLayouts` contains one node per layout. Its properties are:
  - `name`
  - `maxWidth`: the maximum width in pixels. Analytics rearranges widgets to fit it.
  - `numColumns`: the number of columns in the designer grid.
  - `pages`
  - `rowHeight`: valid values are "fine" and "normal" (the default).
  - `selectors`
  - `style`

  — [JSON Guide (W'27), "gridLayouts Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-gridlayoutproperties.html)
- `pages[]` items have `label` (shown in the designer), `name` (a page ID, typically a GUID) and `widgets[]`. Each widget placement has:
  - `name`
  - `column` and `row`: the top-left corner. These are relative to the container if the widget sits in a container.
  - `colspan`: the width. Columns are added if the grid is too small.
  - `rowspan`: the height.
  - `widgetStyle`

  — [JSON Guide (W'27), "pages / widgets Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-gridlayoutproperties.html)
- The guide still says "Currently, the Dashboard Designer supports only one page for each layout". The same guide's own example has a "Default" layout with two pages ("Page 1", "Page 2"), and the Revenue Insights template has 3 pages. Treat the sentence as stale text. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-gridlayouts.html); contradicted by Revenue Insights template (repo)
- **Docs example layout:** `"numColumns": 9`. A filter panel spans the full width (`colspan` 9, `rowspan` 3), then a chart (`colspan` 9, `rowspan` 5), then a link (`colspan` 2, `rowspan` 1). `"rowHeight": "normal"`, `style.cellSpacingX/Y: 4`. A widget can appear on several pages, as `filterpanel_1` does on both pages. — [JSON Guide (W'27), "gridLayouts JSON"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-gridlayouts.html)
- `style` properties:
  - `backgroundColor`: hex, default #FFFFFF.
  - `cellSpacingX` and `cellSpacingY`: valid values 0, 4, 8 (default) and 16 px.
  - `gutterColor`.
  - `alignmentX` and `alignmentY`: alignment of a background image.
  - `fit`: original, stretch, tile, fitwidth or fitheight.
  - `documentId` or `image`: a background image. The image must be an externally available Salesforce document.

  — [JSON Guide (W'27), "style Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-gridlayoutproperties.html)
- **Revenue Insights template, layout "Default":**
  - `numColumns: 48`, `rowHeight: "fine"`, `selectors: ["minWidth(1)"]`.
  - 3 pages: "Overview", "Team Performance", "Sales Performance".
  - `style.backgroundColor: #FFFFFF`, `cellSpacingX/Y: 0`, `gutterColor: rgb(229,229,229)`.
  - 71 steps: 48 saql, 9 soql, 9 staticflex, 5 aggregateflex.
  - Widget counts: 62 text, 22 container, 15 number, 12 chart, 10 listselector, 8 link, 4 table, 1 filterpanel, 1 dateselector, 3 component, 3 repeater.

  — Revenue Insights template (repo)
- **Revenue Insights header band:** a `container` with `colspan` 48 and `rowspan` 7 at row 0, styled `backgroundColor rgb(243,243,243)`, `borderColor rgb(201,201,201)`, `borderWidth 1`. Inside it, from left to right:
  - a text title (`colspan` 5)
  - a date selector (`colspan` 6) with a white background, `borderEdges ["all"]`, `borderRadius 4` and a grey border
  - a small text label
  - list selectors (`colspan` 6 each)

  — Revenue Insights template (repo)
- **Page navigation in the template uses `link` widgets:** `"destinationType": "page"`, `"destinationLink": {"name": "<page GUID>"}`, `"text": "Overview"`, `"includeState": false`, `fontSize` 14. — Revenue Insights template (repo)
- Supported widget `type` values: chart, comparetable, container, dateselector, globalfilters, filterpanel, image, link, listselector, number, pillbox, rangeselector, table, text, valuestable. The template also uses `component` and `repeater`. — [JSON Guide (W'27), "widget Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html); Revenue Insights template (repo)
- A `container` lists its children in `parameters.containedWidgets`. In the docs example, `"containedWidgets": ["meafilter_1","chart_1"]`. Child positions are relative to the container. — [JSON Guide (W'27), "containedWidgets"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **Pages vs. linked dashboards (search excerpt only):** a CRMA book recommends pages over linked dashboards, saying "rather than creating multiple dashboards and linking between them, thereby hindering performance and losing filters, it is often best to leverage the smart use of pages". It describes moving from summary pages to detail pages. — [Packt, *Creating Actionable Insights Using CRM Analytics*, ch. 11 (search excerpt only)](https://www.packtpub.com/en-us/product/creating-actionable-insights-using-crm-analytics-14-9781801074391/chapter/chapter-11-best-practices-in-dashboard-design-using-crma/best-practice-in-crma-dashboard-design)
- **Generic, not CRMA-specific (search excerpts only):** put primary KPIs and filters top-left (F-pattern), keep to about 7–10 metrics or 8–10 widgets per view, and use role-based views where an executive view is aggregated. — [explo.co](https://explo.co/blog/crm-dashboards-key-elements-best-practices); [lazarev.agency](https://www.lazarev.agency/articles/crm-dashboard-design)

### Inferences
- For a 4-page executive dashboard (Sales & Pipeline, Contracts & Delivery, Finance, Quotes), the template pattern suggests this layout. On each page:
  - row 0: a full-width header container with the title text, the date selector and list selectors or a filter panel, plus page-nav links
  - next: a row of 4–6 KPI "cards" (container + text label + number widget)
  - then 2–3 charts in a row
  - then a table at the bottom

  A 48-column fine grid gives fine control. A 12-column grid with "normal" rows is simpler to hand-author: KPI tiles 3 columns wide, charts 6 or 4 wide, tables 12 wide.
- Keep page `name` GUIDs stable. Link widgets point at them.
- Reusing the same filter or header widget names on every page keeps one selection state across all pages, as `filterpanel_1` does in the docs example.

### Gaps
- I could not retrieve Salesforce Help's "Design Dashboards" or "dashboard design best practices" article body, or the Trailhead "Analytics App Design" unit (both returned 404/403). I found no official numeric recommendation such as "N KPIs per row".
- The docs list no numeric limit for `numColumns`. 9 (docs example) and 48 (template) are both used.

## 2. Global filters and list selectors across several datasets (dataSourceLinks, bindings, filter panel)

### Takeaway
Faceting works within one dataset by default. To make selections and global filters act across datasets, add connections to `state.dataSourceLinks`: one node per shared field, listing each dataset and the field that matches. Global filters live in `state.filters[]` and display in a `filterpanel` widget. Steps opt in with `useGlobal: true`, and SAQL steps also need `autoFilter: true`. Where a step cannot facet, use bindings.

### Cited Findings
- **`dataSourceLinks` shape:**
  ```json
  "dataSourceLinks": [
    {"fields": [
       {"dataSourceName": "ServiceOpportunity3", "dataSourceType": "saql", "fieldName": "AccountId"},
       {"dataSourceName": "account", "dataSourceType": "saql", "fieldName": "Id"}],
     "label": "ServiceOpportunities Dataset to Account Dataset: Account ID",
     "name": "Link_970"},
    {"fields": [
       {"dataSourceName": "ServiceOpportunity3", "dataSourceType": "saql", "fieldName": "StageName"},
       {"dataSourceName": "Static_Opp_Stage_1", "dataSourceType": "static", "fieldName": "value"}],
     "label": "Static Opp Stage to ServiceOpportunities Dataset", "name": "Link_953"}]
  ```
  The property table describes the fields this way:
  - `dataSourceName`: the API name of the dataset, or the ID of a static step.
  - `dataSourceType`: "dataset" or "static".
  - `fieldName`: the field used to match records.
  - `label`: shown in the UI.
  - `name`: the API name, not shown in the UI.

  The example uses `"saql"` as the type while the table says "dataset". — [JSON Guide (W'27), "dataSourceLinks JSON/Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-datasourcelinksproperties.html)
- **Revenue Insights (real template) uses `"dataSourceType": "dataset"`.** It adds `"dataSourceNamespace"`, and one link can join three datasets on a shared key: opportunity `Owner.UniqueUserName`, userrole `UniqueUserName` and OpptyProduct `Opportunity.Owner.UniqueUserName`, labelled "UniqueUserName". It has 3 links, including one on CloseDate. — Revenue Insights template (repo)
- The guide refers to the Help topic "Configure Cross-Dataset Faceting with Connected Data Sources" for the UI procedure. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-datasourcelinks.html)
- **Step faceting properties for aggregateflex and saql steps:**
  - `broadcastFacet`: default true.
  - `receiveFacetSource`: `{"mode": "all"|"none"|"include"|"exclude", "steps": [...]}`, default all.
  - `selectMode`: none, single, singlerequired, multi or multirequired. It does not apply to number, values table, date, range and global filter widgets.
  - `useGlobal`: "If the step is in SAQL form, you must also set autoFilter to true to apply the global filters. By default, the global filter widget filters compact-form steps only."

  — [JSON Guide (W'27), "aggregateflex / saql Step Type Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **`isGlobal`** applies only to global filters created before Winter '18. Newer global filters, created in the global filter panel widget, don't need a step. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **`state.filters[]` items:**
  - `label`
  - `fields`: one field only. A global filter can't be based on several fields.
  - `operator`: `in`, `not in` or `matches`.
  - `locked`: stops viewers from changing the filter and stops an incoming filter from a linked dashboard from overwriting it.
  - `dataset: {"name": "<api name>"}` (the example also has id and url).
  - `value[]`

  "Global filters apply to all layouts, but you can specify whether each widget applies the global filters." — [JSON Guide (W'27), "filters Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-filters.html)
- **`filterpanel` widget parameters:**
  - `filterItemOptions`: `propertyColor`, `valueColor`, `backgroundColor`, `borderColor`, `borderWidth`, `borderRadius`.
  - `itemsPerRow`: default 6.
  - `title`: `visible`, `text` (label, color, fontSize, align) and `separatorColor`.

  — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **Template filterpanel:**
  ```json
  {"filterItemOptions": {"backgroundColor":"#FFFFFF","borderColor":"rgb(174, 174, 174)","borderRadius":4,"borderWidth":1,"propertyColor":"#54698D","valueColor":"#16325C"},
   "filters":[], "itemsPerRow":5, "showAllFilters":true,
   "title":{"separatorColor":"#E6ECF2","text":{"align":"left","color":"#091A3E","fontSize":16,"label":"Filters"},"visible":false}}
  ```
  — Revenue Insights template (repo)
- **Template list selector as a filter "pill":**
  ```json
  "listselector": {"compact":false, "displayMode":"filter", "exploreLink":false,
    "filterStyle":{"titleColor":"rgb(116, 116, 116)","valueColor":"rgb(24, 24, 24)"},
    "instant":true, "step":"sales_selector_3", "title":""}
  ```
  The date selector uses `"displayMode":"filter"`, `customFilterPresets` (currentMonth, currentFiscalQuarter, …), `defaultFiscalMode: true` and `relativeModeEnabled: false`. — Revenue Insights template (repo)
- **`displayTemplate`** for listselector and pillbox, for example `"[Account.Type] - [Account.BillingCountry] ([avg_Amount])"`. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **Salesforce Ben tutorial (search excerpt only):** create the connection in the editor by picking each data source and the field that relates them, and make sure "Apply Global Filters" is selected on each component. — [Salesforce Ben](https://www.salesforceben.com/how-to-connect-b2bma-components-that-use-different-datasets/)
- **Community advice (search excerpt only, lower authority):** widgets from different datasets won't auto-facet. Use connections, bindings, or one combined dataset built in a recipe. — [Trailblazer Community thread](https://trailhead.salesforce.com/trailblazer-community/feed/0D5KX00000jARZR0A4)

### Inferences
- For the Cabopol model, define a few `dataSourceLinks` on shared keys so that one Account or Region selector filters all four pages: Account Id or name, Owner, and a date or fiscal period. Any SAQL step meant to react needs `"useGlobal": true` and `"autoFilter": true`. Otherwise, write the facet logic with bindings.
- A global filter is tied to one dataset field (`dataset.name` + `fields[0]`). Through the connections it reaches steps on linked datasets.

### Gaps
- I could not retrieve the full Help article "Configure Cross-Dataset Faceting with Connected Data Sources". Its limits are not confirmed, for example whether SAQL steps receive connected facets or how many links a dashboard can have.
- I did not confirm where `autoFilter` sits in a saql step's JSON (inside `query` or at step level). The guide names it but shows no example in the extract I read.

## 3. Number formatting: currency, compact (K/M), decimals, percent, EUR

### Takeaway
There are three places to set number formatting:
- **Widget level:** `compact: true` on number, listselector and pillbox widgets abbreviates 48,081 to "48k".
- **Dataset XMD:** a measure's `format.customFormat` is `"[\"<pattern>\",<multiplier>]"`, with optional `delimiters`. For EUR, use a pattern such as `"€#,##0"` or `"#,##0.00 €"`, with `delimiters {"thousands": ".", "decimal": ","}` for European separators.
- **Dashboard JSON:** a top-level `xmd.measures[]` block keyed `"<stepName>.<field>"` carries `format` and `conditionalFormatting` for SAQL step outputs.

### Cited Findings
- **`compact`** (boolean, default false) abbreviates numbers. If true, "48,081 appears as 48k … The value 48,081 is preserved in charts and when performing calculations." For number widgets, shortened numbers are rounded to the nearest tenth. It is available for listselector, number and pillbox. — [JSON Guide (W'27), "compact"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **`measureField`** for number, listselector and pillbox widgets uses the form `<formula>_<field>`, for example `sum_Profit`, `avg_Discount` or `unique_ModelNumber`. It must match the step's `measures` pair. — [JSON Guide (W'27), "measureField"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **XMD `customFormat` syntax** is `"customFormat": "[format,multiplier]"`.
  - Symbols: `0` is one digit (leading or trailing zeros), `#` is zero or one digit, `.` is the decimal separator and `,` the grouping separator.
  - Prefixes and suffixes can contain any characters, "such as minus signs or currency symbols".
  - The multiplier must be positive. Use 100 for percentages.
  - Example: `"customFormat": "[\"-$#,###.00$\",1]"`.

  — [XMD Guide (W'27), "Measures and Derived Measures in XMD"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-xmd/guide/bi-xmd-reference-measures.html)
- **`delimiters`** replace the default separators, for example `"delimiters": {"thousands": ".", "decimal": ","}`. "Custom delimiters are not honored in CSV downloads." — [XMD Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-xmd/guide/bi-xmd-reference-measures.html)
- **Official examples:**

  | Pattern | Result |
  |---|---|
  | `"[\"$###0\",1]"` | $500000 |
  | `"[\"$###,#00\",1]"` | $500,000 |
  | `"[\"$###,#00.00\",1]"` | $500,000.00 |
  | `"[\"#,##0.00CAD\",1]"` | currency-code suffix |
  | `"[\"$#,###.##;-$#,###.##\",1]"` | positive;negative |
  | `"[\"$#,###.##;($#,###.##)\",1]"` | accounting brackets |
  | `"[\"$#,###.##;$#,###.##;-\",1]"` | a third section for zero |
  | `"[\"##.##%\",100]"` | percent from a decimal |

  — [XMD Guide (W'27), "Format Measures"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-xmd/guide/bi-xmd-formatting-dataset-fields-and-values.html)
- **Multiplier caveat:** a multiplier of 0 makes all values export as "0" to .xls or .csv. — [XMD Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-xmd/guide/bi-xmd-formatting-dataset-fields-and-values.html)
- **Format is inherited from the first-loaded dataset in a SAQL `cogroup`.** If the projected field comes from a dataset whose XMD has no format, it appears as a plain number. "To format the amount as currency, load the Opportunity dataset first." — [XMD Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-xmd/guide/bi-xmd-formatting-dataset-fields-and-values.html)
- **Measure formatting by data source:** available for CRM Analytics datasets and Direct Data/Live Connectors, not for Data 360 objects. "XMD doesn't update formatting for user input or context-driven fields." — [XMD Guide (W'27), overview and "Format Measures"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-xmd)
- **Dashboard-level `xmd`:** the dashboard JSON has a top-level `xmd` with `measures[]` entries such as `{"field": "Team_Performance_1.Closed Won", "format": {"delimiters": {}}, "conditionalFormatting": {"chartColor": {"referenceField": "Closed Won", "type": "static", "parameters": {"formatValue": "rgb(195, 152, 245)"}}}}`. The field is keyed `<stepName>.<column>`. — Revenue Insights template (repo)
- **Template number widget:** `{"compact": true, "measureField": "user_gap_to_quota", "noResultsLabel": "-", "numberColor": "rgb(24, 24, 24)", "numberSize": 24, "textAlignment": "left", "title": "", "titleColor": "#091A3E", "titleSize": 10, "step": "saql_user_metrics"}`. Its chart reference-line labels use `"displayTemplate": "Quota: $[QuotaAmount]", "compact": true` to put a "$" prefix in text. — Revenue Insights template (repo)
- **Currency handling (2019, Einstein Analytics era):** currency fields arrive converted to the integration user's currency. Set that user's currency to the corporate currency. Use XMD custom formats to show the symbol before or after the number. Multi-currency was "not supported out of the box". — [Rikke Hovgaard, salesforceblogger.com, 26 Aug 2019](https://www.salesforceblogger.com/2019/08/26/but-thats-not-my-preferred-currency/)

### Inferences
- **EUR on Cabopol datasets:** in the dataset XMD, set amount measures to `"format": {"customFormat": "[\"€#,##0\",1]"}`, or `"[\"#,##0.00 €\",1]"` for 2 decimals. `€` is a literal prefix or suffix, which the docs allow ("any characters"). Save the XMD as UTF-8. The XMD reference notes "use UTF-8 format to be sure that Analytics visualizations correctly display international characters".
- On number widgets, set `compact: true` for executive KPIs, which shows "€1.2M"-style values.
- For SAQL-derived columns, use one of these:
  - add `customFormat` to the dashboard-level `xmd.measures[]` entry `"<step>.<alias>"`. The structure exists in the template with `format.delimiters`, but I saw no `customFormat` example at dashboard level, so test it.
  - load the formatted dataset first in a `cogroup`.
- Percentages: either compute ×100 in SAQL and add a "%" suffix with multiplier 1, or keep the decimal and use `"[\"#0.0%\",100]"`.
- Because the data is fictitious, the integration user's currency matters only if the source fields are Salesforce currency fields. The XMD prefix just labels the number. It doesn't convert anything.

### Gaps
- I found no official doc for a widget-level "Number Format" JSON property (such as `numberFormat`) on chart or table widgets in 2023–2026. The template dashboard has none. I can't confirm whether newer releases added per-widget currency formatting in JSON. If needed, check in the designer and read the JSON it saves (Ctrl/Cmd+E).
- Whether `compact` respects a custom `€` prefix ("€48k") was not documented. Test it.

## 4. Colors, themes and dark mode; widgetStyle; palettes

### Takeaway
Color is set per element in hex or `rgb()`/`rgba()`:
- dashboard background and gutter: `gridLayouts[].style`
- default widget card: `state.widgetStyle`
- per-placement override: `pages[].widgets[].widgetStyle`
- per widget: `numberColor`, `textColor`, `titleColor`, chart `theme`
- dimension or measure colors: XMD `conditionalFormatting.chartColor`

There is no official dashboard-level dark-mode switch in the docs. Dark mode is built by hand: dark backgrounds, light text, and a chart `theme` change, optionally driven by bindings.

### Cited Findings
- **`widgetStyle` properties:**
  - `backgroundColor`: default #FFFFFF.
  - `borderColor`: default #FFFFFF.
  - `borderEdges`: left, right, top, bottom or all. The default is no border.
  - `borderRadius`: 0 (default), 4, 8 or 16.
  - `borderWidth`: 1, 2 (default), 4 or 8.

  Set the default for all widgets with `widgetStyle` at dashboard state level, and override per widget in the layout placement. — [JSON Guide (W'27), "widgetStyle JSON and Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgetstyle.html)
- The property table says the dashboard default goes in "the widgetStyle field under gridLayouts". The real template puts it at `state.widgetStyle` = `{"backgroundColor":"#FFFFFF","borderColor":"#E6ECF2","borderEdges":[],"borderRadius":0,"borderWidth":1}`. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgetstyle.html); Revenue Insights template (repo)
- **Color strings:** widget color parameters (`numberColor`, `textColor`, `titleColor`, `positiveColor`, `negativeColor`, `totalColor`, `startColor`) accept `rgb(a, b, c, d)` with d as transparency, or hex, which is always opaque. Defaults are #000 for numberColor, textColor and titleColor. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **Chart `theme`:** the docs chart example uses `"theme": "wave"`, and every chart in the template does too (61 occurrences). — [JSON Guide (W'27), "widgets JSON" example](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets.html); Revenue Insights template (repo)
- **The template's light palette:**
  - header band rgb(243,243,243) with border rgb(201,201,201)
  - text #181818 / #091A3E
  - filter labels #54698D, values #16325C
  - table header font #7D98B3, cell font #16325c, link #006dcc
  - chart series colors set through dashboard `xmd` `chartColor`: rgb(195,152,245), rgb(78,212,205), rgb(119,181,242), rgb(250,202,155)
  - transparent text backgrounds `rgba(255, 255, 255, 0)` so text sits on container colors

  — Revenue Insights template (repo)
- **Chart bins / conditional color bands** (template chart_9): `"bins": {"breakpoints": {"high": 100, "low": 0}, "bands": {"high": {"color": "#008000"}, "medium": {"color": "#ffa500"}, "low": {"color": "#B22222"}}}` with `"applyConditionalFormatting": true`. — Revenue Insights template (repo)
- **XMD supports custom chart colors by field value** for datasets and live connectors, not Data 360. — [XMD Guide (W'27), overview table](https://developer.salesforce.com/docs/analytics/bi-dev-guide-xmd)
- **Dark mode (practitioner, search excerpt only; the page returned 403):** Atrium's "AnalyticsKata" tutorial builds a light/dark toggle. A static or custom query holds hex colors per mode (white for light, dark slate blue for dark), and those colors are bound into backgrounds and text. "Many CRM Analytics chart widgets have built-in dark and light versions", and the chart `theme` is bound to the toggle. — [Atrium, "AnalyticsKata: Converting a Dashboard to Light or Dark Mode" (search excerpt only)](https://atrium.ai/resources/analyticskata-converting-a-dashboard-to-light-or-dark-mode/)

### Inferences
- The project memory says Fábio's own login is dark mode. Lightning dark mode, if active, probably won't recolor CRM Analytics widgets that have hard-coded hex colors. I found no source on SLDS dark-theme integration for CRMA. Pick one fixed theme for the demo, light being the safest for screen-sharing, or build a toggle with bindings as Atrium describes.
- For the Cabopol brand look, set:
  - `state.widgetStyle` to white cards with `borderRadius` 8 or 16 and `borderColor` light grey
  - `gridLayouts[].style.backgroundColor` to a light neutral (for example #F3F3F3)
  - `cellSpacingX/Y` to 8 or 16 so cards stand apart. The template uses 0 and puts the spacing in containers instead.

  Use dashboard `xmd.measures[].conditionalFormatting.chartColor` to fix series colors per page so the same metric keeps the same color everywhere.

### Gaps
- There is no official list of valid chart `theme` values. "wave" is confirmed, and "dark" or "light" is asserted only by the Atrium excerpt.
- I found no official doc on CRM Analytics responding to Lightning's dark theme or SLDS 2 "Cosmos" theming.

## 5. Text, number and chart widget parameters that matter (richTextContent, legend, axes, showValues, tables, compare tables)

### Takeaway
Text widgets come in two forms. The older docs show `parameters.text/fontSize/textAlignment/textColor`. Current saved dashboards, such as the template, use `parameters.content.richTextContent[]` (Quill-style "insert" + "attributes") with optional `values` that bind live step results into the text. The chart parameters that matter are `visualizationType`, `title{label, subtitleLabel, align}`, `legend{show, position, inside, showHeader}`, `axisMode`, `measureAxis1/2` and `dimensionAxis{showAxis, showTitle, title}`, `showValues`, `theme`, `columnMap` and `autoFitMode`.

### Cited Findings
- **Text widget, documented form:** `"text_1": {"parameters": {"fontSize": 20, "text": "Grouping", "textAlignment": "center", "textColor": "#091A3E"}, "type": "text"}`. Defaults are fontSize 26 for text and 36 for number, and textAlignment center for text and right for number. `tooltip` is available for text and image. — [JSON Guide (W'27), "widgets JSON", "fontSize", "textAlignment", "tooltip"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **Text widget, rich-text form (template):**
  ```json
  {"parameters": {"content": {
     "richTextContent": [
       {"attributes": {"color": "#181818", "size": "16px", "bold": true}, "insert": "[display]"},
       {"attributes": {"align": "left"}, "insert": "\n"}],
     "values": {"display": {"field": "display", "sourceType": "selection", "step": "team_selector_4"}}},
   "showActionMenu": false}, "type": "text"}
  ```
  `[display]` is a token filled from `values`. `sourceType` "selection" reads a step's current selection. Line-level attributes such as `align` go on the `"\n"` insert. — Revenue Insights template (repo)
- **Number widget parameters:**
  - `measureField`, `compact`, `numberSize` (default 26), `numberColor`
  - `title` and `titleColor`, `titleSize` (default 26)
  - `textAlignment` (default right)
  - `exploreLink`
  - `step`

  The template also uses `noResultsLabel`. Number and chart properties can be set dynamically with bindings. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html); Revenue Insights template (repo)
- **Chart widget example parameters:**
  ```json
  "autoFitMode": "fit", "showValues": true,
  "legend": {"showHeader": true, "show": true, "position": "right-top", "inside": false},
  "axisMode": "multi", "visualizationType": "hbar", "exploreLink": true,
  "title": {"label": "", "align": "center", "subtitleLabel": ""},
  "trellis": {"enable": false, "type": "x", "chartsPerLine": 4},
  "measureAxis1": {"showTitle": true, "showAxis": true, "title": ""},
  "measureAxis2": {...},
  "dimensionAxis": {"showTitle": true, "showAxis": true, "title": ""},
  "theme": "wave", "step": "..."
  ```
  — [JSON Guide (W'27), "widgets JSON"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets.html)
- **Template chart additions:**
  - `title.fontSize: 14` and `subtitleFontSize: 11`
  - `legend.customSize: "auto"` and `descOrder`
  - `axisMode: "sync"`
  - `measureAxis*.customDomain.showDomain`
  - `referenceLines[]` with dynamic labels and values from another step
  - `tooltip.content.legend{showDimensions, showMeasures, showPercentage, showNullValues}`
  - `showActionMenu: false`
  - `autoFitMode: "keepLabels"`

  — Revenue Insights template (repo)
- **`columnMap`** in a step's `visualizationParameters`, for example `{"trellis": [], "plots": ["avg_Amount"], "dimensionAxis": ["Account_Owner"]}`, with `"applyConditionalFormatting": true` and `"showActionMenu": true`. — [JSON Guide (W'27), aggregateflex example](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **`visualizationType` values:** calheatmap, choropleth, combo, flatgauge, funnel, hbar, hdot, heatmap, matrix, parallelcoords, pie (donut), pivottable, polargauge, pyramid, rating, scatter, stackhbar, stackpyramid, stackvbar, stackwaterfall, time, time-bar, time-combo, vbar, vdot, waterfall. Widget parameters override step `visualizationParameters`. — [JSON Guide (W'27), "visualizationParameters Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **`legend`** defaults to false for all chart types except pivottable. "Mobile devices can only display legends for pie widgets." `legendWidth` defaults to 145, and `legendHideHeader` can be set only in JSON. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **`showValues`** (default true) is documented only for waterfall and stackwaterfall, but the docs' own hbar example and the template's hbar both set it. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html); Revenue Insights template (repo)
- **Other chart parameters:**
  - `multiMetrics` (hbar/vbar): measures as adjacent bars.
  - `splitAxis`.
  - `totals` (pivottable): a sum row.
  - `normalize` and `sqrt` scales.
  - `computeTotal`, `positiveColor` and `negativeColor` for waterfalls.

  — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **`columns`** (chart, table) lists the step fields to show and their order. Example: `"columns": ["Name","Amount"]` hides Id and Profit. — [JSON Guide (W'27), "columns"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **Table widget:**
  - `columnProperties` with types Bar, Image and Text.
  - Text type takes alignment, `styles.bold` and `linkColor`.
  - `pivoted` pivots on the last grouping.
  - `customBulkActions` takes a Visualforce bulk action.

  The template's table parameters:
  ```json
  {"mode": "fittocontainer", "totals": true, "showRowIndexColumn": false, "numberOfLines": 1, "verticalPadding": 4,
   "header": {"backgroundColor": "#FFFFFF", "fontColor": "#7D98B3", "fontSize": 11},
   "cell": {"backgroundColor": "#ffffff", "fontColor": "#16325c", "fontSize": 12, "textWrap": false},
   "columnProperties": {"Account.Name": {"type": "text", "parameters": {"alignment": "left", "styles": {"linkColor": "#006dcc"}}},
                        "sum_Amount": {"type": "text", "parameters": {"alignment": "right", "styles": {"bold": true}}}}}
  ```
  In the template, `columnProperties` is an object keyed by column name. In the docs it is an array. — [JSON Guide (W'27), "columnProperties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html); Revenue Insights template (repo)
- **`hideHeaderColumn`** (chart, valuestable) hides the row-count first column. It can be set only in JSON and doesn't apply on mobile. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **Compare table:** `comparetable` is a widget type. `columns` "appears when you reorder or hide a field while editing a widget that's based on an aggregateflex (for a compare table) or a saql step". Its `selectMode` doesn't apply. — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)

### Inferences
- For KPI cards, use a container, then a rich-text label (12–14 px, grey), then a number widget with `compact: true`, `numberSize` 24–32 and `textAlignment` left. Optionally add a second small rich-text widget for a delta, with color bound to the sign.
- Set `exploreLink: false` and `showActionMenu: false` on executive widgets to keep the demo clean.
- Prefer the `table` widget, with header, cell and columnProperties styling, over the legacy `valuestable` for formatted detail tables.

### Gaps
- `richTextContent` and `content.values` are not in the JSON Guide's parameter list. They are evidenced only by the template, so the full attribute set (font, italic, link, and so on) is unconfirmed.
- I found no full compare-table JSON example (the `aggregateflex` step with computed columns) in what I read.

## 6. Mobile rendering and mobile layouts

### Takeaway
Mobile is handled with extra entries in `gridLayouts[]` whose `selectors` target devices, for example `"maxWidth(599)"`, `minWidth(n)`, `orientation(portrait|landscape)` or `platform(iOS|Android)`. They usually have 2 columns and stack widgets vertically. `mobileDisabled: true` at the top level hides the dashboard from the mobile app. There is no `deviceType` key in the current schema.

### Cited Findings
- **The docs "Mobile" layout:** `"numColumns": 2`, `"selectors": ["maxWidth(599)"]`, one page whose filter panel spans `colspan` 2 / `rowspan` 2 and whose chart spans `colspan` 2 / `rowspan` 10. The page `name` GUID is the same as the Default layout's Page 1. — [JSON Guide (W'27), "gridLayouts JSON"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-gridlayouts.html)
- **`selectors` options:** `minWidth(<width>)`, `maxWidth(<width>)`, `orientation(<portrait|landscape>)` (both if omitted), `platform(<iOS|Android>)` (both if omitted). They "help CRM Analytics choose the optimal layout for the device". The guide points to "Generate Unique Dashboard Layouts for Different Devices". — [JSON Guide (W'27), "selectors Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-gridlayoutproperties.html)
- **`mobileDisabled`** (boolean, default false): "Specifies whether the dashboard can be accessed in the mobile app. Use this parameter to hide dashboards that don't perform well on mobile devices." — [JSON Guide (W'27), "Dashboard JSON Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-properties.html)
- **Mobile-specific behavior:**
  - Legends render only for pie charts on mobile.
  - The explore icon shows on mobile regardless of `exploreLink`.
  - `hideHeaderColumn`, `legendHideHeader`, `legendWidth`, `splitAxis`, `sqrt`, `totals` and `trellis` don't apply on mobile.

  — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-widgets-parameters-properties.html)
- **The template has a single "Default" layout with `selectors: ["minWidth(1)"]`**, so it matches every device, and `state.layouts: []`. — Revenue Insights template (repo)
- **Practitioner claim (search excerpt only):** if no mobile layout is configured, mobile users see the desktop layout scaled down, "typically unusable". — [claudskills.com analytics-dashboard-design (search excerpt only, low authority)](https://claudskills.com/skills/analytics-dashboard-design/SKILL.md)

### Inferences
- For the demo, add a "Phone" layout with `numColumns` 2 and `selectors ["maxWidth(599)"]`, reusing each page's `name` GUID. Stack the header, the KPIs two per row, then one chart each. Leave tables out, or make them tall.
- If the demo is desktop only, a mobile layout is optional. Don't set `mobileDisabled: true` unless a mobile demo is ruled out.

### Gaps
- I could not retrieve the Help article "Generate Unique Dashboard Layouts for Different Devices". I found no confirmation of whether each mobile layout must repeat every page, or how page navigation works on the phone app.
- The brief's `deviceType` key is not in the W'27 schema. Device targeting is done only through `selectors`.

## 7. Performance: steps per page, SAQL vs. compact form, faceting

### Takeaway
I found no official number for steps per page. The documented levers are:
- keep each page's queries few, because only the visible page's steps run
- prefer compact-form (aggregateflex) steps where possible, since they facet and take global filters automatically and are explorable
- set SAQL `limit`s, since the default is up to 10,000 rows
- restrict faceting with `receiveFacetSource` or `broadcastFacet: false`
- measure with the Dashboard Inspector, page by page

### Cited Findings
- **SAQL step row limits:** a saql step has no limit by default and can return up to 10,000 results. "The higher you increase the limit, the longer the query takes." The limit affects only the rows displayed, not calculations, and totals still cover all records. — [JSON Guide (W'27), "saql Step Type Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **Compact form vs. SAQL form:**
  - The global filter widget "filters compact-form steps only" by default. SAQL steps need `useGlobal` + `autoFilter`.
  - `exploreLink` "only applies to widgets based on steps in compact form. You can't explore widgets that are built on SAQL form steps."

  — [JSON Guide (W'27)](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **Use the saql step type for special cases**: derived fields in a values table, dimensions without groupings, or binding the dataset or the whole query. — [JSON Guide (W'27), "saql Step Type Properties"](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **Faceting controls:** `broadcastFacet` (default true) and `receiveFacetSource.mode` (all / none / include / exclude with a `steps` list). The overview lists "Manually set up bindings to override the default faceting behavior" and "Set query limits" as JSON-only tasks. — [JSON Guide (W'27), overview and step properties](https://developer.salesforce.com/docs/analytics/bi-dev-guide-json/guide/bi-dbjson-steps.html)
- **Dashboard Inspector (third-party page that mirrors Help; search excerpt only):** run a Performance check, then use the Steps tab, which shows run counts and timings per step. "Steps may run multiple times because of faceting or bindings." The inspector covers only the current page, so run it on each page. A page with fewer queries performs better. — [gyde.ai "Optimize Dashboard Performance" (search excerpt only)](https://gyde.ai/kb/sf/16)
- **Practitioner (2024):** use the Dashboard Inspector's recommendations and reduce query times and calculation complexity. — [Jiri Dvorak, Nebula Consulting, 27 Jun 2024](https://nebulaconsulting.co.uk/insights/drive-for-data-insights-dashboard-builder-tips-and-tricks-for-crm-analytics/)
- **The scale of Salesforce's own template** is 71 steps across 3 pages, 48 of them SAQL, with many SOQL steps feeding SAQL through result bindings (`cell(soql_user_quota.result, 0, "QuotaAmount")`). Salesforce itself ships SAQL-heavy dashboards. — Revenue Insights template (repo)
- **Book (search excerpt only):** prefer pages within one dashboard over linked dashboards, for performance and to keep filters. — [Packt ch. 11 (search excerpt only)](https://www.packtpub.com/en-us/product/creating-actionable-insights-using-crm-analytics-14-9781801074391/chapter/chapter-11-best-practices-in-dashboard-design-using-crma/best-practice-in-crma-dashboard-design)

### Inferences
- With 4 pages, aim for roughly 10–20 steps per page. This is a rule of thumb, not sourced. Merge KPIs into one SAQL step with `group q by all` and several generated columns, as the template's `saql_user_metrics` does, and bind each number widget to a different `measureField`.
- Set `"limit"` on table steps (for example 100–500) and `broadcastFacet: false` on steps for KPI tiles that shouldn't drive other widgets.
- After building, run the Dashboard Inspector on each of the 4 pages.

### Gaps
- I found no official Salesforce numeric guidance (steps per page, widgets per page) for 2023–2026. The Help article "Dashboard Performance Best Practices" / "Dashboard Inspector" body was not retrievable.
- I found no published benchmark of compact form vs. SAQL query speed.
