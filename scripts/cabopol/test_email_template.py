"""Generate real drafts from the Cabopol Sales Email template for demo contacts. Sends nothing. Run from the project root.

Usage: python scripts/cabopol/test_email_template.py <org alias> <work dir> <sender username>
Each generation uses the org's generative AI allowance. Checks the drafts for invented prices.
"""
import json
import os
import re
import subprocess
import sys

ORG, work, SENDER = sys.argv[1:4]
TEMPLATE = "Cabopol_Sales_Email"


def query(q):
    out = json.loads(subprocess.run(["sf.cmd", "data", "query", "--query", q, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
    assert out["status"] == 0, out.get("message")
    return out["result"]["records"]


sender = query(f"SELECT Id FROM User WHERE Username = '{SENDER}'")[0]["Id"]
cases = [("With deal: Marta Demo, Sofiplus AT", "CABDEMO-CON-Marta", "CABDEMO-OPP-D4"),
         ("With deal: Salma Demo, BIO-Lacoflex", "CABDEMO-CON-Salma", "CABDEMO-OPP-D10"),
         ("No deal: Jelena Demo", "CABDEMO-CON-Jelena", None)]
for label, contact_key, deal_key in cases:
    contact = query(f"SELECT Id FROM Contact WHERE External_ID__c = '{contact_key}'")[0]["Id"]
    values = {"Input:Sender": {"value": {"id": sender}}, "Input:Recipient": {"value": {"id": contact}}}
    if deal_key:
        values["Input:RelatedObject"] = {"value": {"id": query(f"SELECT Id FROM Opportunity WHERE External_ID__c = '{deal_key}'")[0]["Id"]}}
    body = {"isPreview": "false", "inputParams": {"valueMap": values}, "additionalConfig": {"numGenerations": 1, "applicationName": "PromptBuilderPreview"}}
    path = os.path.join(work, "gen_body.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(body, f)
    proc = subprocess.run(["sf.cmd", "api", "request", "rest", f"/services/data/v68.0/einstein/prompt-templates/{TEMPLATE}/generations", "--method", "POST", "--body", f"@{path}", "--target-org", ORG],
                          capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=280)
    print(f"\n=== {label}")
    try:
        result = json.loads(proc.stdout)
    except json.JSONDecodeError:
        print("raw:", proc.stdout[:500], proc.stderr[:500])
        continue
    generations = result.get("generations") if isinstance(result, dict) else None
    if not generations:
        print("no draft:", json.dumps(result, ensure_ascii=False)[:800])
        continue
    text = generations[0].get("text", "")
    print(text)
    words = len(text.split())
    money = re.findall(r"\d[\d .,]*\s*(?:€|EUR|USD|RSD|MAD|euros?)", text)
    print(f"--- words: {words} | money mentions: {money} | ISO/cert mentions: {re.findall(r'ISO|certific', text, re.I)}")
