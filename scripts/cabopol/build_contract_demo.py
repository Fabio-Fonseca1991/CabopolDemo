"""Build the 6 demo contract deals on top of the loaded demo data. Run from the project root, after load_demo_data.py.

Usage: python scripts/cabopol/build_contract_demo.py <org alias>

Per currency, one finished 2025 contract (all delivered, deal already Won) and one live contract (partly shipped,
deal at Awaiting Delivery). The MAD live contract has a draft order that goes over it, to show the warning and the question
on the order, and its deal has a draft order outside the contract, for a material the contract doesn't cover. Contracts are created with ContractSetupService.createFromDeal,
the same code as the Create Contract button, so the triggers fill in the figures. A deal that already has a contract
is skipped, so the script can be run again. New records are added to data/cabopol-demo/manifest.json.
Turn off the AI account summary first (Cabopol_AI_Summary_Config__mdt, Enabled), or every change queues a summary.
"""
import datetime
import json
import os
import subprocess
import sys
import tempfile

ORG = sys.argv[1]
API = "/services/data/v68.0"
MANIFEST = os.path.join("data", "cabopol-demo", "manifest.json")
TAG = "CABDEMO"

# Marks an order on the deal that is outside the contract: a one-off order for a material the contract doesn't cover.
OUTSIDE = "outside"
# Live contracts: the deal's materials in kg, contract start and term, the deal's expected close, and the orders placed so far.
LIVE = [
    {"deal": "A4-2", "kg": {"T2T3": 120000, "POWER": 80000}, "start": "2026-08-01", "term": 12, "close": "2027-07-31",
     "orders": [("2026-08-18", "Delivered", {"T2T3": 20000}), ("2026-09-22", "Delivered", {"POWER": 15000}),
                ("2026-11-03", "in transportation", {"T2T3": 15000}), ("2026-12-01", "Draft", {"POWER": 20000})]},
    {"deal": "A10-2", "kg": {"FLEX": 60000}, "start": "2026-09-01", "term": 6, "close": "2027-02-28",
     "orders": [("2026-09-15", "Delivered", {"FLEX": 20000}), ("2026-10-28", "Shipped", {"FLEX": 10000})]},
    {"deal": "A14-1", "kg": {"RPP": 48000}, "start": "2026-08-01", "term": 6, "close": "2027-01-31",
     "orders": [("2026-08-25", "Delivered", {"RPP": 24000}), ("2026-11-02", "in transportation", {"RPP": 20000}),
                ("2026-11-20", "Draft", {"RPP": 12000}), ("2026-11-20", "Draft", {"PPTEC": 4000}, OUTSIDE)]},
]
# Finished contracts: an existing 2025 won deal whose delivered order moves onto the contract.
FINISHED = [{"deal": "W1-2025-4", "start": "2025-01-01", "term": 12}, {"deal": "W2-2025-3", "start": "2025-01-01", "term": 12},
            {"deal": "W13-2025-1", "start": "2025-01-01", "term": 12}]


def sf(*args, timeout=300):
    proc = subprocess.run(["sf.cmd", *args, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
    return json.loads(proc.stdout)


def query(soql):
    out = sf("data", "query", "--query", soql)
    if out.get("status") != 0:
        raise SystemExit(f"Query failed: {soql[:200]}: {out.get('message')}")
    return out["result"]["records"]


def rest(method, path, body):
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(body, f)
        name = f.name
    proc = subprocess.run(["sf.cmd", "api", "request", "rest", API + path, "--method", method, "--body", f"@{name}", "--target-org", ORG],
                          capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
    os.unlink(name)
    text = proc.stdout.strip()
    result = json.loads(text) if text else {}
    if isinstance(result, list) and result and isinstance(result[0], dict) and result[0].get("errorCode"):
        raise SystemExit(f"{method} {path} failed: {text[:600]}")
    return result


def insert(sobject, rows):
    body = {"allOrNone": True, "records": [{"attributes": {"type": sobject}, **r} for r in rows]}
    results = rest("POST", "/composite/sobjects", body)
    if not isinstance(results, list) or not all(r.get("success") for r in results):
        raise SystemExit(f"{sobject} insert failed: {json.dumps(results)[:800]}")
    return [r["id"] for r in results]


def update(sobject, rows):
    body = {"allOrNone": True, "records": [{"attributes": {"type": sobject}, **r} for r in rows]}
    results = rest("PATCH", "/composite/sobjects", body)
    if not isinstance(results, list) or not all(r.get("success") for r in results):
        raise SystemExit(f"{sobject} update failed: {json.dumps(results)[:800]}")


def apex(code):
    with tempfile.NamedTemporaryFile("w", suffix=".apex", delete=False, encoding="utf-8") as f:
        f.write(code)
        name = f.name
    out = sf("apex", "run", "--file", name)
    os.unlink(name)
    res = out.get("result") or {}
    if not res.get("success"):
        raise SystemExit(f"Apex failed: {res.get('compileProblem') or res.get('exceptionMessage') or out.get('message')}")
    return res.get("logs") or ""


def create_contract(deal_id, start, term):
    marker = "CONTRACT_ID="
    logs = apex(f"System.debug('{marker}' + ContractSetupService.createFromDeal('{deal_id}', Date.valueOf('{start}'), {term}));")
    at = logs.rindex(marker) + len(marker)
    return logs[at:at + 18]


records = json.load(open(MANIFEST, encoding="utf-8"))


def remember(sobject, ids):
    records.extend({"type": sobject, "id": i} for i in ids)
    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(records, f, indent=1, ensure_ascii=False)


def remember_contract(contract_id):
    remember("Contract", [contract_id])
    remember("Contract_Line__c", [r["Id"] for r in query(f"SELECT Id FROM Contract_Line__c WHERE Contract__c = '{contract_id}'")])


for plan in FINISHED:
    deal = query(f"SELECT Id, Name, ContractId, IsWon FROM Opportunity WHERE External_ID__c = '{TAG}-OPP-{plan['deal']}'")[0]
    if deal["ContractId"]:
        print("finished contract already there:", deal["Name"])
        continue
    contract_id = create_contract(deal["Id"], plan["start"], plan["term"])
    update("Contract", [{"id": contract_id, "Status": "Activated"}])
    update("Contract", [{"id": contract_id, "Status": "Contract Expired"}])
    remember_contract(contract_id)
    print("finished contract:", deal["Name"])

for plan in LIVE:
    deal = query(f"SELECT Id, Name, ContractId, AccountId, Pricebook2Id, CurrencyIsoCode FROM Opportunity WHERE External_ID__c = '{TAG}-OPP-{plan['deal']}'")[0]
    if deal["ContractId"]:
        print("live contract already there:", deal["Name"])
        continue
    quote = query(f"SELECT Id FROM Quote WHERE OpportunityId = '{deal['Id']}' AND Status = 'Accepted' LIMIT 1")[0]
    quote_lines = query(f"SELECT Id, UnitPrice, Product2.External_ID__c FROM QuoteLineItem WHERE QuoteId = '{quote['Id']}'")
    by_product = {line["Product2"]["External_ID__c"].replace(f"{TAG}-PROD-", ""): line for line in quote_lines}
    # Unit price goes with the quantity, or Salesforce keeps the line total and changes the price.
    update("QuoteLineItem", [{"id": by_product[p]["Id"], "Quantity": kg, "UnitPrice": by_product[p]["UnitPrice"]} for p, kg in plan["kg"].items()])
    update("Opportunity", [{"id": deal["Id"], "SyncedQuoteId": quote["Id"], "CloseDate": plan["close"]}])
    contract_id = create_contract(deal["Id"], plan["start"], plan["term"])
    update("Contract", [{"id": contract_id, "Status": "Activated"}])
    remember_contract(contract_id)
    entries = {r["Product2"]["External_ID__c"].replace(f"{TAG}-PROD-", ""): r for r in query(
        f"SELECT Id, UnitPrice, Product2.External_ID__c FROM PricebookEntry WHERE Pricebook2Id = '{deal['Pricebook2Id']}' AND CurrencyIsoCode = '{deal['CurrencyIsoCode']}'")}
    for number, (start, status, kg_by_product, *kind) in enumerate(plan["orders"], 1):
        if kind == [OUTSIDE]:
            # Created without deal or contract, then linked to the deal: an order created on a contract deal takes the contract.
            order_id = insert("Order", [{"AccountId": deal["AccountId"], "EffectiveDate": start, "Status": "Draft", "Pricebook2Id": deal["Pricebook2Id"],
                                         "CurrencyIsoCode": deal["CurrencyIsoCode"], "Description": "Fictitious demo order, outside the contract.",
                                         "Order_Source__c": "Integration", "External_ID__c": f"{TAG}-ORD-{plan['deal']}-K{number}"}])[0]
            update("Order", [{"id": order_id, "OpportunityId": deal["Id"]}])
        else:
            # A call-off: it carries the accepted, synced quote, as New Shipment does (validation rule Order_From_Quote).
            order_id = insert("Order", [{"AccountId": deal["AccountId"], "ContractId": contract_id, "EffectiveDate": start, "Status": "Draft",
                                         "Quote__c": quote["Id"], "Order_Source__c": "Shipment",
                                         "Description": "Fictitious demo order, placed against the contract.", "External_ID__c": f"{TAG}-ORD-{plan['deal']}-K{number}"}])[0]
        remember("Order", [order_id])
        item_ids = insert("OrderItem", [{"OrderId": order_id, "PricebookEntryId": entries[p]["Id"], "Quantity": kg, "UnitPrice": entries[p]["UnitPrice"]}
                                        for p, kg in kg_by_product.items()])
        remember("OrderItem", item_ids)
        if status != "Draft":
            # Shipped a day after the order date, delivered two days later, as in load_demo_data.py.
            dates = {"Shipped_Date__c": str(datetime.date.fromisoformat(start) + datetime.timedelta(days=1))}
            if status == "Delivered":
                dates["Delivered_Date__c"] = str(datetime.date.fromisoformat(start) + datetime.timedelta(days=3))
            update("Order", [{"id": order_id, "Status": status, **dates}])
    print("live contract:", deal["Name"])

print("\nContracts:")
for c in query(f"SELECT ContractNumber, Status, Account.Name, Contracted_Tons__c, Ordered_Tons__c, Shipped_Tons__c, Delivered_Tons__c, Remaining_Tons__c, Open_Orders__c, Delivery_Complete__c, Contract_Warning__c, (SELECT Name, StageName, Amount FROM Opportunities) FROM Contract WHERE Account.External_ID__c LIKE '{TAG}%' ORDER BY StartDate"):
    deal = (c.get("Opportunities") or {}).get("records") or [{}]
    print(f"  {c['ContractNumber']} {c['Status']:16} {c['Account']['Name'][:26]:26} contracted {c['Contracted_Tons__c']} | ordered {c['Ordered_Tons__c']} | shipped {c['Shipped_Tons__c']} | delivered {c['Delivered_Tons__c']} | remaining {c['Remaining_Tons__c']} | open {c['Open_Orders__c']} | complete {c['Delivery_Complete__c']} | {c['Contract_Warning__c'] or ''} | deal {deal[0].get('StageName')} {deal[0].get('Amount')}")
print("manifest records:", len(records))
