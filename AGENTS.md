# AGENTS.md

Salesforce DX project: a sales demo for Cabopol, a B2B maker of polymer compounds, built on a shared SDO org.

**Read [`data/context/`](data/context/README.md) before working.** It holds the current state, the decisions and why they were made, the rules for changing the org, the transportation rates and their sources, and what is still open. Read [`org-change-rules.md`](data/context/org-change-rules.md) before changing the org.

The rules that matter most:

- Get explicit approval before changing the org. Commit or push only when asked.
- New metadata goes in `cabopol-app/`. Never deploy `force-app/`.
- The team edits the org directly, so pull right before you change anything.
- All data and prices are fictitious, and must never be presented as Cabopol's.
- Keep passwords, tokens, login links and real personal data out of the repository.

When the org or a decision changes, update `data/context/` in the same piece of work.
