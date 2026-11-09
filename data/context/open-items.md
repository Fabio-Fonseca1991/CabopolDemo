# What is still open

As of 2026-11-09. Most urgent first within each group. The org's trial ends on **2026-12-05**.

## Decisions waiting on the project owner

- **Do samples come before the quote at Cabopol?** Samples & Approval sits before Proposal/Quote. Swap them if Cabopol quotes first.
- **Should sync start by itself** when a quote is Accepted? It is a manual Start Sync today.
- **"Schedule New Visit"** is still an option under Recommended Follow-up. It implies an earlier visit, so "Schedule Visit" may read better.
- **Payment status ideas not chosen:** a grace period before a customer turns red, and a credit limit indicator.

## To confirm with people who know Cabopol

- How Cabopol handles orders above a contract and materials outside it: tolerance, price for the extra, and whether such orders are split. The demo follows general industry practice
- Transportation rates, ideally replaced with real carrier prices. See [transportation-rates.md](transportation-rates.md)
- Products, prices, customer types and the illustrative list values (D05)
- Whether customers really test samples before buying, and from which plant each market is supplied
- Official colours (D07). `#22283D` is set in the app, unconfirmed
- Indicator rules: "current year" based on CloseDate, history including all years, orders in totals being all except Draft, chart values converted to EUR
- Exchange rates (D03)
- Whether financial calculations must be dynamic (D02). Today the objects don't calculate balances, and balances were entered to match the entries
- Whether Customer Terms is needed. It is not built
- The presentation user and mobile access (D08), and the demo date (D09)

## Still to build

- **Invoices for the 9 orders on the live contracts.** They have none, so the customers' balances don't include them
- **Transportation on orders.** Two contract orders are In Transportation, but the Transportation line only lives on quotes and deals; it doesn't reach orders or count against a contract
- **Sales Agent** (D04). Only the default employee agent exists, for email drafts. Licences must be confirmed first
- **Order history chart** on the Customer
- **Slack**
- **Client presentation, and a mobile video**
- **Campaigns tab** in the Cabopol app's navigation. Campaign pages only open from the lead today
- The transportation question isn't on the teammate's New Opportunity action (`Cabopol_New_Opportunity`). That is right if the question stays on the Quote

## In progress by teammates

- **AI account summary.** Fixed on 2026-11-09 (application name); all 15 demo customers show a summary. Its owner should know about the one-line change in `CabopolAISummaryJob`. Both teammates should also know their test orders now carry Order Source = Integration (`CabopolAISummaryTest`, `CabopolHomeControllerTest`), because new Cabopol orders need a quote
- **Home page and country reports.** Today's Tasks and Today's Events on the page show SDO sample records

## Not tested or not confirmed

- **Insights as Bill South or a teammate:** shared and licensed, but only seen as the project owner. The Quotes page of the dashboard wasn't screenshotted; the other three were
- **Insights on a phone:** no mobile layout was built; the dashboard is meant for desktop
- **Draft with AI in the browser with the two templates:** both were tested through the API on a demo contact, not picked in the Draft with AI window

- **The approval in a real browser:** Bill South submits, the approving teammate approves from Approval History or Items to Approve. It was tested in Apex with the real approval process and on real data in a rolled-back transaction, not pressed on screen. Nobody has logged in as Bill yet
- **Bill South's view of the demo:** his tasks, reports, home page and Draft with AI. Tasks are private and stay with their owners; Einstein email permissions weren't given
- **Accepting a quote on screen**, for both a one-off order and a supply contract
- **Supply contract quotes with a contract already on the deal** are refused (one contract per deal)

- **Generate PDF pressed on screen.** The button shows and the PDF was generated through the same action by script; the window wasn't pressed in a real browser. The PDF shows the deal owner's login email as the sales contact, so check you're happy with which email appears
- **The deal's Contract and Orders panel in a real browser.** New Shipment and Mark as Delivered worked on the real data in a headless browser, and the test order was removed afterwards. No one has pressed them in a real browser yet, and the panel hasn't been viewed in light mode or on a phone
- **New Shipment for more than one material.** It creates one material per order. An order with two materials, like the MAD draft, is still made from Orders
- **Create Contract and the contract question in a real browser.** Both were checked on the real data by script in rolled-back transactions, and the pages render, but no one has pressed them on screen. Mark as Delivered opened and answered correctly under automation
- **The question card after answering.** It hides once the page is reloaded; whether Lightning hides it straight away wasn't checked
- **Contracts with a different start than their orders.** Salesforce may refuse an order that starts before its contract; Create Contract only moves deal orders that start on or after the contract
- **Start Sync, then a real change in a browser.** The first sync was confirmed in a real browser. Recalculation afterwards was only checked by script in a rolled-back transaction
- **Editing a synced deal's line quantity in a browser.** By script, sending only quantity changes the unit price, which is why the guidance says to make changes on the quote
- **Add Products** on a quote with transportation switched on, through the browser
- **Stopping a sync.** The deal keeps its lines, while its two formula fields go blank
- **A second quote on a deal** that is already synced. It inherits the answer by a unit test, but copying lines through the New Quote button wasn't tried
- **The Draft with AI button in English.** Confirmed only on the earlier Portuguese version
- **The subject of emails sent through the agent.** It once came out with an unfilled field, and hasn't been retested
- **Lead conversion**, creating records on screen, and all mobile use
- **RSD and all-time views on the Home page.** They open without errors, but their values weren't compared
- **The cause of the stale field cache**, and of the "CSS Error" under automation. See [org-change-rules.md](org-change-rules.md)

## Known issues to live with or fix

- **My Domain deploy fails.** Pressing Deploy New Domain returns "Time limit exceeded" after about 2 minutes. The cause isn't confirmed, and the size of the SDO is only a guess. The demo works on the current domain. Don't press Cancel New Domain. Retry off-peak or open a support case
- **Agent activation warnings** were not resolved: overlapping subagents, conflicting instructions, Data Cloud off
- **The win rate report has fixed years**, 2025 and 2026, so it needs editing when the year changes
- **USD in brackets** appears beside amounts for logins whose personal currency is USD. Changing it to EUR gives euros there, which suits the demo better
- **Header actions:** New Contact and New Deal were configured but didn't appear on the Customer in earlier tests, and the country doesn't show at the top. Recheck after the team's page changes
- **SDO records** remain in the org and in customer lists, next to the Cabopol ones
- **Cases:** all 15 were assigned to one team member with an SDO entitlement by the org's rules

## Clean up after the demo

- Delete the public `cabopol-login` GitHub repository, which serves the login page panel
- Remove the demo data with `cleanup_demo_data.py`, run with the second admin login because campaigns need it. Teammates' records aren't in the manifest
