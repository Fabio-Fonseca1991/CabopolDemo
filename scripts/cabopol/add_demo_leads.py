"""Add 10 fictitious leads and the 5 campaigns they came from. Sends nothing. Run from the project root, after load_demo_data.py.

Usage: python scripts/cabopol/add_demo_leads.py <lead org alias> <campaign org alias>
The campaign alias needs the Marketing User setting, which is what allows creating campaigns.
Records are appended to data/cabopol-demo/manifest.json. To remove them, run cleanup_demo_data.py with the campaign alias.

Assignment rules are switched off with a request header, so the leads stay with the user who creates them.
The SDO flow SDO_Service_Lead_On_Create sends an SMS to new leads that have a phone number, so leads are created without one
and the fake numbers are added afterwards. That flow only runs on creation.
"""
import json
import os
import subprocess
import sys
import tempfile
import unicodedata

LEAD_ORG, CAMPAIGN_ORG = sys.argv[1:3]
API = "/services/data/v68.0"
MANIFEST = os.path.join("data", "cabopol-demo", "manifest.json")
TAG = "CABDEMO"

# key: name, type, status, start, end, budgeted EUR, actual EUR
CAMPAIGNS = {
    "FEIRA": ("Lisbon Compounds Trade Fair Demo 2026", "Seminar / Conference", "Completed", "2026-03-10", "2026-03-12", 12000, 11350),
    "WEB": ("Website - Contact Form Demo", "Advertisement", "In Progress", "2026-01-01", "2026-12-31", 3000, 2100),
    "EMAIL": ("Recycled and Biobased Solutions Email Demo", "Email", "Completed", "2026-06-02", "2026-06-30", 1500, 1400),
    "SERVIA": ("Serbia Prospecting Demo 2026", "Telemarketing", "In Progress", "2026-09-01", "2026-12-15", 4000, 1800),
    "MARROCOS": ("Morocco Partners Demo 2026", "Partners", "In Progress", "2026-05-01", "2026-12-31", 5000, 2600),
}
# first name, title, company, city, country, dial, currency, source, status, rating, interest, [(campaign, member status)]
LEADS = [
    ("Beatriz", "Purchasing Director", "Cabelagem Mondego Demo, Lda.", "Coimbra", "Portugal", "+351", "EUR", "Marketing Event", "Qualified", "Hot", "Sofiplus HZ", [("FEIRA", "Responded"), ("EMAIL", "Responded")]),
    ("Gonçalo", "Product Engineer", "Perfis Tâmega Demo, S.A.", "Amarante", "Portugal", "+351", "EUR", "Marketing Event", "Working", "Warm", "Polyprime FLEX/RIGID", [("FEIRA", "Responded")]),
    ("Elena", "Purchasing Manager", "Interiores Cantábrico Demo, S.L.", "Santander", "Spain", "+34", "EUR", "Marketing Event", "New", "Warm", "Sofiprime TEC", [("FEIRA", "Responded")]),
    ("Mariana", "Production Director", "Calçado Vizela Demo, Lda.", "Vizela", "Portugal", "+351", "EUR", "Website", "Working", "Warm", "BIO-Lacoflex", [("WEB", "Responded")]),
    ("Daniel", "Buyer", "Brinquedos Sado Demo, Lda.", "Setúbal", "Portugal", "+351", "EUR", "Website", "New", "Cool", "Lacoflex SEBS", [("WEB", "Responded")]),
    ("Ricardo", "Technical Director", "Plásticos Sorraia Demo, Lda.", "Coruche", "Portugal", "+351", "EUR", "Website", "Unqualified", "Cool", "R-Polyprime", [("EMAIL", "Sent")]),
    ("Sanja", "Purchasing Manager", "Kablovi Timok Demo d.o.o.", "Zaječar", "Serbia", "+381", "RSD", "Cold Call", "Working", "Warm", "Polyprime POWER", [("SERVIA", "Responded")]),
    ("Nemanja", "Process Engineer", "Autoplast Šumadija Demo d.o.o.", "Topola", "Serbia", "+381", "RSD", "Cold Call", "New", "Cool", "R-Sofiprime", [("SERVIA", "Sent")]),
    ("Yasmine", "Purchasing Director", "Semelles Oriental Demo SARL", "Oujda", "Morocco", "+212", "MAD", "Partner", "Qualified", "Hot", "Lacoflex SBS", [("MARROCOS", "Responded")]),
    ("Mehdi", "Technical Manager", "Fils Tadla Demo SARL", "Béni Mellal", "Morocco", "+212", "MAD", "Partner", "Working", "Warm", "Sofiplus DATA", [("MARROCOS", "Responded")]),
]


def rest(org, method, path, body):
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(body, f)
        name = f.name
    proc = subprocess.run(["sf.cmd", "api", "request", "rest", API + path, "--method", method, "--body", f"@{name}", "--header", "Sforce-Auto-Assign: FALSE", "--target-org", org], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=280)
    os.unlink(name)
    try:
        return json.loads(proc.stdout) if proc.stdout.strip() else {}
    except json.JSONDecodeError:
        sys.exit(f"Bad response for {path}: {proc.stdout[:400]} {proc.stderr[:300]}")


def query(soql):
    proc = subprocess.run(["sf.cmd", "data", "query", "--query", soql, "--target-org", LEAD_ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200)
    out = json.loads(proc.stdout)
    if out.get("status") != 0:
        sys.exit(f"Query failed: {soql}: {out.get('message')}")
    return out["result"]["records"]


def ascii_name(text):
    return unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()


records = json.load(open(MANIFEST, encoding="utf-8"))
if query(f"SELECT Id FROM Lead WHERE External_ID__c LIKE '{TAG}-LEA-%'") or query(f"SELECT Id FROM Campaign WHERE External_ID__c LIKE '{TAG}-CMP-%'"):
    sys.exit("Demo leads or campaigns already exist. Nothing created.")


def save():
    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(records, f, indent=1)


def insert(org, sobject, rows):
    body = {"allOrNone": True, "records": [{"attributes": {"type": sobject}, **r} for r in rows]}
    results = rest(org, "POST", "/composite/sobjects", body)
    if not isinstance(results, list) or not all(r.get("success") for r in results):
        sys.exit(f"{sobject} failed: {json.dumps(results, ensure_ascii=False)[:900]}")
    ids = [r["id"] for r in results]
    records.extend({"type": sobject, "id": i} for i in ids)
    save()
    print(f"  {sobject}: {len(ids)}", flush=True)
    return ids


record_type = query("SELECT Id FROM RecordType WHERE SobjectType = 'Lead' AND DeveloperName = 'SDO_Lead_Default'")[0]["Id"]
keys = list(CAMPAIGNS)
campaign_ids = dict(zip(keys, insert(CAMPAIGN_ORG, "Campaign", [
    {"Name": CAMPAIGNS[k][0], "Type": CAMPAIGNS[k][1], "Status": CAMPAIGNS[k][2], "StartDate": CAMPAIGNS[k][3], "EndDate": CAMPAIGNS[k][4], "BudgetedCost": CAMPAIGNS[k][5], "ActualCost": CAMPAIGNS[k][6],
     "IsActive": True, "CurrencyIsoCode": "EUR", "Description": "Fictitious demo campaign. Illustrative costs.", "External_ID__c": f"{TAG}-CMP-{k}"} for k in keys])))
# Campaign member statuses take the language of the user who creates the campaign, so set them explicitly.
statuses = query("SELECT Id, HasResponded FROM CampaignMemberStatus WHERE CampaignId IN ('" + "','".join(campaign_ids.values()) + "')")
results = rest(CAMPAIGN_ORG, "PATCH", "/composite/sobjects", {"allOrNone": True, "records": [{"attributes": {"type": "CampaignMemberStatus"}, "id": s["Id"], "Label": "Responded" if s["HasResponded"] else "Sent"} for s in statuses]})
if not isinstance(results, list) or not all(r.get("success") for r in results):
    sys.exit(f"Member status update failed: {json.dumps(results)[:600]}")
lead_ids = insert(LEAD_ORG, "Lead", [
    {"RecordTypeId": record_type, "FirstName": first, "LastName": "Demo", "Title": title, "Company": company, "City": city, "Country": country, "CurrencyIsoCode": currency, "Industry": "Manufacturing",
     "Email": f"{ascii_name(first).lower()}.demo@example.com", "LeadSource": source, "Status": status, "Rating": rating, "External_ID__c": f"{TAG}-LEA-{n}",
     "Description": f"Fictitious demo lead. Interest: {interest}."}
    for n, (first, title, company, city, country, dial, currency, source, status, rating, interest, _) in enumerate(LEADS, 1)])
results = rest(LEAD_ORG, "PATCH", "/composite/sobjects", {"allOrNone": True, "records": [
    {"attributes": {"type": "Lead"}, "id": i, "Phone": f"{row[5]} 000 000 {100 + n}"} for n, (i, row) in enumerate(zip(lead_ids, LEADS), 1)]})
if not isinstance(results, list) or not all(r.get("success") for r in results):
    sys.exit(f"Phone update failed: {json.dumps(results)[:600]}")
print("  phones added", flush=True)
insert(LEAD_ORG, "CampaignMember", [
    {"CampaignId": campaign_ids[key], "LeadId": lead_id, "Status": member_status}
    for lead_id, row in zip(lead_ids, LEADS) for key, member_status in row[11]])
print("Manifest records:", len(records))
