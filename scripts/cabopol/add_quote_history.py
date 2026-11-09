"""Gives every Cabopol deal with orders an accepted, synced quote, so each order traces back to a quote and every such deal
shows a Transportation answer. Run from the project root, after load_demo_data.py and build_contract_demo.py.

Usage: python scripts/cabopol/add_quote_history.py <org alias> [--limit N]

- Won deals with orders and no synced quote get an Accepted quote with the deal's products, Transportation Needed = No
  (so no past amount, report or invoice changes), marked Converted, and synced. A deal with a contract gets a supply contract
  quote pointing at it. Its orders then carry the quote: call-offs on a contract as Shipment, the others as Quote.
- The live contract deals get a real transportation answer per customer on their synced quote. Yes adds the Transportation line.
A deal that already has a synced quote is left alone, so the script can be run again. New records go into the manifest.
"""
import json
import os
import subprocess
import sys
import tempfile

ORG = sys.argv[1]
LIMIT = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else None
API = "/services/data/v68.0"
MANIFEST = os.path.join("data", "cabopol-demo", "manifest.json")
SYNC_BATCH = 10
# Live contract deals: whether the customer needs transportation. Fictitious choices.
LIVE_ANSWERS = {"CABDEMO-OPP-A4-2": "Yes", "CABDEMO-OPP-A10-2": "No", "CABDEMO-OPP-A14-1": "Yes"}


def sf(*args, timeout=300):
    proc = subprocess.run(["sf.cmd", *args, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
    return json.loads(proc.stdout)


def query(soql):
    # sf.cmd on Windows can't take an argument with line breaks.
    soql = " ".join(soql.split())
    out = sf("data", "query", "--query", soql)
    if out.get("status") != 0:
        raise SystemExit(f"Query failed: {soql[:160]}: {out.get('message')}")
    return out["result"]["records"]


def rest(method, path, body):
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(body, f)
        name = f.name
    proc = subprocess.run(["sf.cmd", "api", "request", "rest", API + path, "--method", method, "--body", f"@{name}", "--target-org", ORG],
                          capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
    os.unlink(name)
    text = proc.stdout.strip()
    return json.loads(text) if text else {}


def save(method, sobject, rows, all_or_none=True):
    """Creates or updates rows, 200 at a time. Returns one (id or None, error or None) per row."""
    results = []
    for start in range(0, len(rows), 200):
        body = {"allOrNone": all_or_none, "records": [{"attributes": {"type": sobject}, **r} for r in rows[start:start + 200]]}
        out = rest(method, "/composite/sobjects", body)
        if not isinstance(out, list):
            raise SystemExit(f"{sobject} {method} failed: {json.dumps(out)[:600]}")
        for r in out:
            results.append((r.get("id"), None if r.get("success") else (r.get("errors") or [{}])[0].get("message")))
        if all_or_none and any(err for _, err in results):
            raise SystemExit(f"{sobject} {method} failed: {[e for _, e in results if e][:3]}")
    return results


records = json.load(open(MANIFEST, encoding="utf-8"))


def remember(sobject, ids):
    records.extend({"type": sobject, "id": i} for i in ids if i)
    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(records, f, indent=1, ensure_ascii=False)


# 1. Won deals with orders and no synced quote.
deals = query("""SELECT Id, Name, Amount, CloseDate, Pricebook2Id, ContractId, Contract.StartDate, Contract.ContractTerm,
    (SELECT PricebookEntryId, Quantity, UnitPrice, Description FROM OpportunityLineItems),
    (SELECT EffectiveDate FROM Orders ORDER BY EffectiveDate LIMIT 1)
    FROM Opportunity
    WHERE RecordType.DeveloperName = 'Negocio_Cabopol' AND IsWon = true AND SyncedQuoteId = null AND Id IN (SELECT OpportunityId FROM Order)
    ORDER BY CloseDate""")
deals = [d for d in deals if (d.get("OpportunityLineItems") or {}).get("records")]
if LIMIT:
    deals = deals[:LIMIT]
print("won deals to quote:", len(deals))
quote_rows = []
for d in deals:
    supply = bool(d["ContractId"])
    first_order = ((d.get("Orders") or {}).get("records") or [{}])[0].get("EffectiveDate")
    quote_rows.append({
        "Name": ("Quote " + d["Name"])[:255], "OpportunityId": d["Id"], "Pricebook2Id": d["Pricebook2Id"], "Status": "Accepted",
        "ExpirationDate": d["CloseDate"], "Transportation_Needed__c": "No", "Converted__c": True,
        "Order_Type__c": "Supply contract" if supply else "One-off order",
        **({"ContractId": d["ContractId"], "Contract_Start_Date__c": d["Contract"]["StartDate"], "Contract_Term_Months__c": d["Contract"]["ContractTerm"]} if supply
           else {"Requested_Delivery_Date__c": first_order}),
        "Description": "Fictitious demo quote: the accepted quote behind this won deal. Prices are illustrative.",
    })
quote_ids = [i for i, _ in save("POST", "Quote", quote_rows)]
remember("Quote", quote_ids)
line_rows = []
for d, quote_id in zip(deals, quote_ids):
    for line in d["OpportunityLineItems"]["records"]:
        row = {"QuoteId": quote_id, "PricebookEntryId": line["PricebookEntryId"], "Quantity": line["Quantity"], "UnitPrice": line["UnitPrice"]}
        if line.get("Description"):
            row["Description"] = line["Description"]
        line_rows.append(row)
remember("QuoteLineItem", [i for i, _ in save("POST", "QuoteLineItem", line_rows)])
print("quotes:", len(quote_ids), "| lines:", len(line_rows))

# 2. Sync each quote to its deal, a few at a time: syncing rebuilds the deal's products.
failed = []
for start in range(0, len(deals), SYNC_BATCH):
    rows = [{"id": d["Id"], "SyncedQuoteId": q} for d, q in zip(deals[start:start + SYNC_BATCH], quote_ids[start:start + SYNC_BATCH])]
    for (deal_id, error), d in zip(save("PATCH", "Opportunity", rows, all_or_none=False), deals[start:start + SYNC_BATCH]):
        if error:
            failed.append((d["Name"], error))
print("sync failures:", failed[:5], f"({len(failed)})")
amounts = {r["Id"]: r["Amount"] for r in query("SELECT Id, Amount FROM Opportunity WHERE Id IN ('" + "','".join(d["Id"] for d in deals) + "')")} if deals else {}
changed = [(d["Name"], d["Amount"], amounts.get(d["Id"])) for d in deals if round(d["Amount"] or 0, 2) != round(amounts.get(d["Id"]) or 0, 2)]
print("deal amounts changed by the sync:", changed[:5], f"({len(changed)})")

# 3. Live contract deals: a real transportation answer on their synced quote.
for external, answer in LIVE_ANSWERS.items():
    rows = query(f"SELECT SyncedQuoteId, SyncedQuote.Transportation_Needed__c FROM Opportunity WHERE External_ID__c = '{external}'")
    if rows and rows[0]["SyncedQuoteId"] and not (rows[0].get("SyncedQuote") or {}).get("Transportation_Needed__c"):
        save("PATCH", "Quote", [{"id": rows[0]["SyncedQuoteId"], "Transportation_Needed__c": answer}])
        print("live deal", external, "answered", answer)

# 4. Orders carry their deal's synced quote: call-offs on a contract as Shipment, the others as Quote.
updates = []
for o in query("SELECT Id, ContractId, Order_Source__c, Quote__c, Opportunity.SyncedQuoteId FROM Order WHERE Opportunity.RecordType.DeveloperName = 'Negocio_Cabopol'"):
    synced = (o.get("Opportunity") or {}).get("SyncedQuoteId")
    if not synced:
        continue
    wanted = {"Quote__c": synced, "Order_Source__c": "Shipment" if o["ContractId"] else "Quote"}
    if any(o.get(k) != v for k, v in wanted.items()):
        updates.append({"id": o["Id"], **wanted})
save("PATCH", "Order", updates)
print("orders linked to their quote:", len(updates))
print("manifest records:", len(records))
