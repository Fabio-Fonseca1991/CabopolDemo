# Project context

Everything someone new needs to work on this project safely, whether a person or an AI agent. Facts are as of **2026-11-09**.

Nothing in `data/` is deployed. The Salesforce CLI only deploys from `cabopol-app`, the one entry in `packageDirectories` in `sfdx-project.json`.

## Read these

| File | Read it for |
| --- | --- |
| [current-state.md](current-state.md) | What is built and live in the org now |
| [org-change-rules.md](org-change-rules.md) | What you may and may not do, and the traps that have already cost time. **Read this before changing the org** |
| [decisions.md](decisions.md) | What was decided and why, so settled questions stay settled |
| [transportation-rates.md](transportation-rates.md) | How transportation is priced, every rate, and where each figure comes from |
| [open-items.md](open-items.md) | What is unfinished, undecided or unverified |

## Keep it current

When the org or a decision changes, update the file it affects in the same piece of work, and change the date above. These files replace reading old conversations, so a wrong line here misleads whoever comes next.

The org can be ahead of these files, because the team also edits it directly. Trust the org for what exists now, and these files for why.

## What stays out

No passwords, tokens, login links, org IDs, record IDs or usernames, and no real personal or customer data. People are described by role. Customer names in these files are fictitious demo records. The URLs listed are public source pages.

## Related

- `README.md` at the repo root covers deploying and loading the demo data.
- The Work Report tutor document was the earlier written record. It is on hold at the project owner's request, so don't update it until they ask. It is behind these files.
