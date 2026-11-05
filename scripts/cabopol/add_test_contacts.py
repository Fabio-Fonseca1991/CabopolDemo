"""Add labelled test contacts with the test addresses given on the command line. Sends nothing. Run from the project root.

Usage: python scripts/cabopol/add_test_contacts.py <org alias> <work dir> <FirstName=email> [<FirstName=email> ...]
They are appended to data/cabopol-demo/manifest.json, so the cleanup script removes them with the demo data.
Addresses stay out of this file on purpose, because the project is kept in Git.
"""
import json
import os
import subprocess
import sys
import unicodedata

ORG, work = sys.argv[1:3]
MANIFEST = os.path.join("data", "cabopol-demo", "manifest.json")


def external_id(first):
    plain = unicodedata.normalize("NFKD", first).encode("ascii", "ignore").decode().upper()
    return f"CABDEMO-CON-TESTE-{plain}"


PEOPLE = [(first, email, external_id(first)) for first, email in (arg.split("=", 1) for arg in sys.argv[3:])]


def query(q):
    out = json.loads(subprocess.run(["sf.cmd", "data", "query", "--query", q, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
    assert out["status"] == 0, out.get("message")
    return out["result"]["records"]


account = query("SELECT Id FROM Account WHERE External_ID__c = 'CABDEMO-ACC-C1'")[0]["Id"]
records = json.load(open(MANIFEST, encoding="utf-8"))
for first, email, key in PEOPLE:
    existing = query(f"SELECT Id FROM Contact WHERE External_ID__c = '{key}'")
    if existing:
        print(f"{first}: already exists")
        continue
    path = os.path.join(work, "contact_body.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"FirstName": first, "LastName": "Teste", "Email": email, "Title": "Contacto de teste", "AccountId": account, "CurrencyIsoCode": "EUR", "External_ID__c": key,
                   "Description": "Contacto de teste do envio de emails. Remover depois dos testes."}, f)
    proc = subprocess.run(["sf.cmd", "api", "request", "rest", "/services/data/v68.0/sobjects/Contact", "--method", "POST", "--body", f"@{path}", "--target-org", ORG],
                          capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200)
    result = json.loads(proc.stdout)
    if not (isinstance(result, dict) and result.get("success")):
        sys.exit(f"{first} failed: {proc.stdout[:400]} {proc.stderr[:300]}")
    records.append({"type": "Contact", "id": result["id"]})
    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(records, f, indent=1)
    print(f"{first}: created {result['id']}")
print("manifest records:", len(records))
