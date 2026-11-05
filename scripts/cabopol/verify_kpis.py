"""Reconcile the component's GraphQL query against direct SOQL for several Accounts (spec tests A01, A03, A04, A09)."""
import collections
import json
import os
import subprocess
import sys

ORG, work = sys.argv[1:3]
YEAR = 2026
LWC = os.path.join("cabopol-app", "main", "default", "lwc", "cabopolAccountInsights", "cabopolAccountInsights.js")
source = open(LWC, encoding="utf-8").read()
query_text = source.split("gql`", 1)[1].split("`;", 1)[0]


def soql(q):
    out = json.loads(subprocess.run(["sf.cmd", "data", "query", "--query", q, "--target-org", ORG, "--json"], capture_output=True,
                                    text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
    assert out["status"] == 0, out.get("message")
    return out["result"]["records"]


def graphql(account_id):
    path = os.path.join(work, "gql_verify.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"query": query_text, "variables": {"accountId": account_id, "first": 2000}}, f)
    out = json.loads(subprocess.run(["sf.cmd", "api", "request", "rest", "/services/data/v68.0/graphql", "--method", "POST", "--body", f"@{path}",
                                     "--target-org", ORG], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200).stdout)
    assert not out.get("errors"), out["errors"]
    return out["data"]["uiapi"]["query"]


with_orders = [r["AccountId"] for r in soql("SELECT AccountId FROM Order WHERE Status != 'Draft' AND TotalAmount > 0 GROUP BY AccountId ORDER BY COUNT(Id) DESC LIMIT 2")]
with_won = [r["AccountId"] for r in soql("SELECT AccountId FROM Opportunity WHERE IsWon = true GROUP BY AccountId ORDER BY COUNT(Id) DESC LIMIT 2")]
empty = [r["Id"] for r in soql("SELECT Id FROM Account WHERE Id NOT IN (SELECT AccountId FROM Order) AND Id NOT IN (SELECT AccountId FROM Opportunity WHERE IsWon = true) LIMIT 1")]
targets = list(dict.fromkeys(with_orders + with_won + empty))
print("accounts tested:", len(targets), "| empty account found:", bool(empty))
selection = {"withOrders": with_orders, "withWon": with_won, "empty": empty}
json.dump(selection, open(os.path.join(work, "verify_accounts.json"), "w"))

all_ok = True
for account in targets:
    gql = graphql(account)
    won_rows = soql(f"SELECT Amount, CloseDate, CurrencyIsoCode FROM Opportunity WHERE AccountId = '{account}' AND IsWon = true")
    line_rows = soql(f"SELECT Quantity, TotalPrice, Product2.Name FROM OrderItem WHERE Order.AccountId = '{account}' AND Order.Status != 'Draft'")

    g_won = gql["Opportunity"]["edges"]
    g_lines = gql["OrderItem"]["edges"]
    g_won_sum = round(sum(e["node"]["Amount"]["value"] or 0 for e in g_won), 2)
    s_won_sum = round(sum(r["Amount"] or 0 for r in won_rows), 2)
    g_year = sum(1 for e in g_won if e["node"]["CloseDate"]["value"].startswith(str(YEAR)))
    s_year = sum(1 for r in won_rows if r["CloseDate"].startswith(str(YEAR)))

    def by_product(rows, name, qty, price):
        q, v = collections.Counter(), collections.Counter()
        for r in rows:
            q[name(r)] += qty(r)
            v[name(r)] += price(r) or 0
        return {k: round(x, 2) for k, x in q.items()}, {k: round(x, 2) for k, x in v.items()}

    g_q, g_v = by_product(g_lines, lambda e: e["node"]["Product2"]["Name"]["value"], lambda e: e["node"]["Quantity"]["value"], lambda e: e["node"]["TotalPrice"]["value"])
    s_q, s_v = by_product(line_rows, lambda r: r["Product2"]["Name"], lambda r: r["Quantity"], lambda r: r["TotalPrice"])
    ok = len(g_won) == len(won_rows) and g_won_sum == s_won_sum and g_year == s_year and g_q == s_q and g_v == s_v
    all_ok &= ok
    print(f"  {account[:6]}…{account[-3:]} won {len(g_won)} (year {g_year}) sum {g_won_sum} | lines {len(g_lines)} products {len(g_q)} | match={ok}")
print("ALL MATCH" if all_ok else "MISMATCH FOUND")
