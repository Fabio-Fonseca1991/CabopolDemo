"""Give named users the user-level access for AI email drafting, and show the result. Run from the project root.

Usage: python scripts/cabopol/grant_email_ai_access.py <org alias> <username> [<username> ...]
Does not grant the admin sets (CopilotSalesforceAdmin, EinsteinGPTPromptTemplateManager, AgentforceDeveloperAndAdminTools).
"""
import json
import subprocess
import sys

ORG = sys.argv[1]
USERS = sys.argv[2:]
PERMSETS = ["Cabopol_Demo", "EinsteinGPTSalesEmails", "CopilotSalesforceUser", "EinsteinGPTPromptTemplateUser"]


def sf(*args):
    proc = subprocess.run(["sf.cmd", *args, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200)
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError:
        return {"status": "raw", "message": proc.stdout[:300] + proc.stderr[:300]}


def q(soql):
    out = sf("data", "query", "--query", soql)
    if out.get("status") != 0:
        return f"ERROR {str(out.get('message'))[:220]}"
    rows = out["result"]["records"]
    for row in rows:
        row.pop("attributes", None)
    return rows


names = "','".join(PERMSETS)
for username in USERS:
    user = q(f"SELECT Id, Name, IsActive, LanguageLocaleKey, Profile.Name FROM User WHERE Username = '{username}'")
    if not isinstance(user, list) or len(user) != 1 or not user[0]["IsActive"]:
        print(f"{username}: not a single active user, skipped: {user}")
        continue
    before = {r["PermissionSet"]["Name"] for r in q(f"SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId = '{user[0]['Id']}' AND PermissionSet.Name IN ('{names}')")}
    print(f"\n{user[0]['Name']} | {username} | language {user[0]['LanguageLocaleKey']} | profile {user[0]['Profile']['Name']} | already had {sorted(before)}")
    for permset in PERMSETS:
        if permset in before:
            continue
        out = sf("org", "assign", "permset", "--name", permset, "--on-behalf-of", username)
        result = out.get("result") or {}
        failures = [f.get("message", "")[:160] for f in (result.get("failures") or [])]
        print(f"  {permset}: {'assigned' if result.get('successes') else 'FAILED'} {failures or ''} {str(out.get('message'))[:160] if out.get('status') != 0 else ''}")
    after = {r["PermissionSet"]["Name"] for r in q(f"SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId = '{user[0]['Id']}' AND PermissionSet.Name IN ('{names}')")}
    print(f"  now has all {len(PERMSETS)}: {after == set(PERMSETS)} | missing {sorted(set(PERMSETS) - after)}")

print("\nLicences:", [(r["MasterLabel"], r["UsedLicenses"], r["TotalLicenses"]) for r in q("SELECT MasterLabel, UsedLicenses, TotalLicenses FROM PermissionSetLicense WHERE DeveloperName IN ('EinsteinGPTSalesEmailsPsl','EinsteinGPTCopilotPsl')")])
print("Agent:", [(r["VersionNumber"], r["Status"]) for r in q("SELECT VersionNumber, Status FROM BotVersion WHERE BotDefinition.DeveloperName = 'Copilot_for_Salesforce'")])
print("Emails to these users today:")
addresses = "','".join(USERS)
for row in q(f"SELECT MessageDate, Status, FromAddress, ToAddress, Subject, CreatedBy.Name, Incoming FROM EmailMessage WHERE CreatedDate = TODAY AND ToAddress IN ('{addresses}') ORDER BY MessageDate DESC LIMIT 10"):
    print("  ", row if isinstance(row, str) else (row.get("MessageDate"), "status", row.get("Status"), "from", row.get("FromAddress"), "to", row.get("ToAddress"), row.get("Subject"), "by", (row.get("CreatedBy") or {}).get("Name")))
