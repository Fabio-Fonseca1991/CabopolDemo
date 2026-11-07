# Cabopol Salesforce demo

Salesforce DX project that adapts an SDO org into a sales demo for Cabopol, a B2B maker of polymer compounds. All clients, orders, invoices and prices in the demo are fictitious. Prices are illustrative, because Cabopol does not publish any.

## What is here

| Folder | Contents |
| --- | --- |
| `cabopol-app/` | The metadata to deploy: app, pages, home page, layouts, objects, fields, LWC, Apex, reports, report types, email prompt template, permission set and pt_PT translations. Synced from the org on 2026-11-05 |
| `scripts/cabopol/` | Metadata generator, demo data load and removal, and verification scripts |
| `data/cabopol-demo/` | Demo quote file and the list of loaded demo records, used by the removal script |
| `analysis/` | Read-only inventory of the org, dependencies, record counts and screenshots |

`scripts/cabopol/generate_cabopol.py` does not know about the home page or about changes made directly in the org, such as the layout and client page edits. Running it overwrites those files, so review `git diff` afterwards and keep what the org already has.

`force-app/` is deliberately not in this repository. It is a 123 MB reference copy of the whole SDO org, is not part of `packageDirectories`, and must never be deployed. To recreate it, retrieve the metadata from the org.

## Deploy

Requires the Salesforce CLI and a login to the org.

```
sf org login web --alias <alias>
sf project deploy start --source-dir cabopol-app --target-org <alias> --dry-run
sf project deploy start --source-dir cabopol-app --target-org <alias>
```

Deploying a changed prompt template does not change its published version, even when the deploy reports success. Remove both version ids from the source, deploy, read the new id back, then set it as the active version.

## Demo data

Run these from the project root:

```
python scripts/cabopol/load_demo_data.py <alias>
python scripts/cabopol/build_contract_demo.py <alias>
python scripts/cabopol/cleanup_demo_data.py <alias>
```

`build_contract_demo.py` adds the 6 contract deals after a load. Switch off the AI account summary first (`Cabopol_AI_Summary_Config__mdt`, `Enabled`), or every change queues a summary.

To add the demo leads and campaigns, run `python scripts/cabopol/add_demo_leads.py <alias> <marketing alias>`. Creating and removing campaigns needs a login with the Marketing User setting, so run `cleanup_demo_data.py` with that login.

The demo is in English. API names such as `Fatura__c` and picklist API values stay in Portuguese, because reports, scripts and data depend on them.

Before deploying pages, pull them from the org first, and ask people to close App Builder. A page left open there and saved later overwrites what was deployed.

Do not set a demo order to Activated. That fires the active `RC_` flows, which create assets and billing records.

For the current state, decisions and rules, read `data/context/` and `AGENTS.md`.

## Rules for this repository

Keep secrets, tokens, login URLs and real personal or business data out of it. Pass real addresses to scripts as arguments rather than writing them in the files.
