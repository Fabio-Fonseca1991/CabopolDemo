"""Read-only checks on the loaded demo data. Reconciles the component's GraphQL query against SOQL. Run from the project root.

Usage: python scripts/cabopol/verify_demo_data.py <org alias> <work dir>
"""
import collections
import json
import os
import subprocess
import sys

ORG, work = sys.argv[1:3]
YEAR = 2026
LWC = os.path.join("cabopol-app", "main", "default", "lwc", "cabopolAccountInsights", "cabopolAccountInsights.js")
query_text = open(LWC, encoding="utf-8").read().split("gql`", 1)[1].split("`;", 1)[0]


def soql(q):
    out = json.loads(subprocess.run(["sf.cmd", "data", "query", "--query", q, "--target-org", ORG, "--json"], capture_output=True,
                                    text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
    assert out["status"] == 0, f"{q}: {out.get('message')}"
    return out["result"]["records"]


def graphql(account_id):
    path = os.path.join(work, "gql_demo.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"query": query_text, "variables": {"accountId": account_id, "first": 2000}}, f)
    out = json.loads(subprocess.run(["sf.cmd", "api", "request", "rest", "/services/data/v68.0/graphql", "--method", "POST", "--body", f"@{path}",
                                     "--target-org", ORG], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
    assert not out.get("errors"), out["errors"]
    return out["data"]["uiapi"]["query"]


accounts = soql("SELECT Id, Name, CurrencyIsoCode, Credit_Balance__c, CreditLimit__c, Credit_Remaining__c, External_ID__c FROM Account WHERE External_ID__c LIKE 'CABDEMO%' ORDER BY External_ID__c")
ids = "','".join(a["Id"] for a in accounts)
all_ok = True
print("## Indicators, component query against SOQL")
for a in accounts:
    gql = graphql(a["Id"])
    won = soql(f"SELECT Amount, CloseDate, CurrencyIsoCode FROM Opportunity WHERE AccountId = '{a['Id']}' AND IsWon = true")
    lines = soql(f"SELECT Quantity, TotalPrice, CurrencyIsoCode, Product2.Name, Order.Status FROM OrderItem WHERE Order.AccountId = '{a['Id']}'")
    counted = [r for r in lines if r["Order"]["Status"] != "Draft"]

    def won_by(rows, amount, date, currency):
        current, history = collections.Counter(), collections.Counter()
        for r in rows:
            history[currency(r)] += amount(r) or 0
            if date(r).startswith(str(YEAR)):
                current[currency(r)] += amount(r) or 0
        return {k: round(v, 2) for k, v in current.items()}, {k: round(v, 2) for k, v in history.items()}

    g_won = won_by(gql["Opportunity"]["edges"], lambda e: e["node"]["Amount"]["value"], lambda e: e["node"]["CloseDate"]["value"], lambda e: e["node"]["CurrencyIsoCode"]["value"])
    s_won = won_by(won, lambda r: r["Amount"], lambda r: r["CloseDate"], lambda r: r["CurrencyIsoCode"])
    g_q, g_v, s_q, s_v = collections.Counter(), collections.Counter(), collections.Counter(), collections.Counter()
    for e in gql["OrderItem"]["edges"]:
        n = e["node"]
        g_q[n["Product2"]["Name"]["value"]] += n["Quantity"]["value"]
        g_v[(n["Product2"]["Name"]["value"], n["CurrencyIsoCode"]["value"])] += n["TotalPrice"]["value"]
    for r in counted:
        s_q[r["Product2"]["Name"]] += r["Quantity"]
        s_v[(r["Product2"]["Name"], r["CurrencyIsoCode"])] += r["TotalPrice"]
    ok = g_won == s_won and g_q == s_q and {k: round(v, 2) for k, v in g_v.items()} == {k: round(v, 2) for k, v in s_v.items()}
    all_ok &= ok
    print(f"  {a['Name']} ({a['CurrencyIsoCode']}): won count {len(won)} | current {s_won[0]} | history {s_won[1]} | match={ok}")
    print(f"     quantity by product (draft excluded: {len(lines) - len(counted)} line): {dict(s_q)}")
    print(f"     saldo {a['Credit_Balance__c']} | plafond {a['CreditLimit__c']} | disponivel {a['Credit_Remaining__c']}")
print("  ALL MATCH" if all_ok else "  MISMATCH")

print("\n## Finance reconciliation")
orders = soql(f"SELECT Id, OrderNumber, Status, TotalAmount, CurrencyIsoCode, ContractId, Account.Name, External_ID__c FROM Order WHERE AccountId IN ('{ids}') ORDER BY External_ID__c")
invoices = {r["Encomenda__c"]: r for r in soql(f"SELECT Name, Encomenda__c, Valor__c, CurrencyIsoCode, Estado__c FROM Fatura__c WHERE Cliente__c IN ('{ids}')")}
for o in orders:
    inv = invoices.get(o["Id"])
    print(f"  {o['External_ID__c']} {o['Status']} {o['TotalAmount']} {o['CurrencyIsoCode']} contract={bool(o['ContractId'])} | invoice {inv['Name'] + ' ' + str(inv['Valor__c']) + ' ' + inv['CurrencyIsoCode'] + ' ' + inv['Estado__c'] if inv else 'none'} | match={inv is None or (inv['Valor__c'] == o['TotalAmount'] and inv['CurrencyIsoCode'] == o['CurrencyIsoCode'])}")
for a in accounts:
    rows = soql(f"SELECT Tipo_Movimento__c, Valor__c, CurrencyIsoCode, Estado__c FROM Conta_Corrente__c WHERE Cliente__c = '{a['Id']}'")
    net = collections.Counter()
    for r in rows:
        net[r["CurrencyIsoCode"]] += r["Valor__c"] if r["Tipo_Movimento__c"] == "Debito" else -r["Valor__c"]
    print(f"  {a['Name']}: statement net by currency {dict((k, round(v, 2)) for k, v in net.items())} | Saldo field {a['Credit_Balance__c']}")

print("\n## Automation side effects (expected 0 unless stated)")
for label, q in [
    ("Assets on demo accounts", f"SELECT COUNT() FROM Asset WHERE AccountId IN ('{ids}')"),
    ("Orders Activated", f"SELECT COUNT() FROM Order WHERE AccountId IN ('{ids}') AND Status = 'Activated'"),
    ("Billing schedules on demo orders", f"SELECT COUNT() FROM BillingSchedule WHERE BillingAccountId IN ('{ids}')"),
    ("Contracts the loader did not create", f"SELECT COUNT() FROM Contract WHERE AccountId IN ('{ids}') AND External_ID__c = null"),
    ("Entitlements on demo accounts", f"SELECT COUNT() FROM Entitlement WHERE AccountId IN ('{ids}')"),
    ("Pending routing items", "SELECT COUNT() FROM PendingServiceRouting WHERE WorkItem.Type = 'Case' AND CreatedDate = TODAY"),
]:
    try:
        out = json.loads(subprocess.run(["sf.cmd", "data", "query", "--query", q, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
        print(f"  {label}: {out['result']['totalSize'] if out['status'] == 0 else 'query failed: ' + str(out.get('message'))[:120]}")
    except Exception as exc:
        print(f"  {label}: {exc}")
for c in soql(f"SELECT CaseNumber, Subject, Status, Priority, Owner.Name, Origin, EntitlementId FROM Case WHERE AccountId IN ('{ids}')"):
    print(f"  Case {c['CaseNumber']} '{c['Subject']}' owner={c['Owner']['Name']} status={c['Status']} entitlement={c['EntitlementId']}")

print("\n## Scope of what exists")
for label, q in [("Products", "SELECT COUNT() FROM Product2 WHERE External_ID__c LIKE 'CABDEMO%'"), ("Excel link", f"SELECT COUNT() FROM ContentDocumentLink WHERE LinkedEntityId IN (SELECT Id FROM Opportunity WHERE External_ID__c = 'CABDEMO-OPP-D4')")]:
    out = json.loads(subprocess.run(["sf.cmd", "data", "query", "--query", q, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
    print(f"  {label}: {out['result']['totalSize'] if out['status'] == 0 else out.get('message')}")
