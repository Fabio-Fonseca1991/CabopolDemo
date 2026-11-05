"""Give target users every permission set, group and permission set licence the source user has. Removes nothing. Run from the project root.

Usage: python scripts/cabopol/copy_user_permissions.py <org alias> <source username> <target username> [<target username> ...]
"""
import json
import os
import subprocess
import sys
import tempfile

ORG, SOURCE = sys.argv[1:3]
TARGETS = sys.argv[3:]


def q(soql):
    proc = subprocess.run(["sf.cmd", "data", "query", "--query", soql, "--target-org", ORG, "--json"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200)
    out = json.loads(proc.stdout)
    assert out["status"] == 0, out.get("message")
    return out["result"]["records"]


def create(sobject, values):
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(values, f)
        name = f.name
    proc = subprocess.run(["sf.cmd", "api", "request", "rest", f"/services/data/v68.0/sobjects/{sobject}", "--method", "POST", "--body", f"@{name}", "--target-org", ORG],
                          capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200)
    os.unlink(name)
    try:
        result = json.loads(proc.stdout)
    except json.JSONDecodeError:
        return f"FAILED {proc.stdout[:200]} {proc.stderr[:200]}"
    return "assigned" if isinstance(result, dict) and result.get("success") else f"FAILED {json.dumps(result)[:260]}"


def assignments(username):
    rows = q("SELECT PermissionSetId, PermissionSetGroupId, PermissionSet.Name, PermissionSet.Label, PermissionSet.IsOwnedByProfile, PermissionSetGroup.DeveloperName "
             f"FROM PermissionSetAssignment WHERE Assignee.Username = '{username}'")
    sets, groups = {}, {}
    for r in rows:
        if r.get("PermissionSetGroupId"):
            groups[r["PermissionSetGroupId"]] = r["PermissionSetGroup"]["DeveloperName"]
        elif not r["PermissionSet"]["IsOwnedByProfile"]:
            sets[r["PermissionSetId"]] = r["PermissionSet"]["Name"]
    return sets, groups


def licences(username):
    return {r["PermissionSetLicenseId"]: r["PermissionSetLicense"]["DeveloperName"] for r in q(f"SELECT PermissionSetLicenseId, PermissionSetLicense.DeveloperName FROM PermissionSetLicenseAssign WHERE Assignee.Username = '{username}'")}


src_sets, src_groups = assignments(SOURCE)
src_lics = licences(SOURCE)
print(f"Source {SOURCE}\n  sets: {sorted(src_sets.values())}\n  groups: {sorted(src_groups.values())}\n  licences: {sorted(src_lics.values())}")
for target in TARGETS:
    user = q(f"SELECT Id, Name, IsActive FROM User WHERE Username = '{target}'")
    if len(user) != 1 or not user[0]["IsActive"]:
        print(f"\n{target}: not a single active user, skipped")
        continue
    uid = user[0]["Id"]
    print(f"\n{user[0]['Name']} ({target})")
    have = licences(target)
    for lic_id, lic in src_lics.items():
        if lic_id not in have:
            print(f"  licence {lic}: {create('PermissionSetLicenseAssign', {'AssigneeId': uid, 'PermissionSetLicenseId': lic_id})}")
    sets, groups = assignments(target)
    for ps_id, name in src_sets.items():
        if ps_id not in sets:
            print(f"  set {name}: {create('PermissionSetAssignment', {'AssigneeId': uid, 'PermissionSetId': ps_id})}")
    for group_id, name in src_groups.items():
        if group_id not in groups:
            print(f"  group {name}: {create('PermissionSetAssignment', {'AssigneeId': uid, 'PermissionSetGroupId': group_id})}")
    sets, groups = assignments(target)
    have = licences(target)
    print(f"  still missing: sets {sorted(n for i, n in src_sets.items() if i not in sets)} | groups {sorted(n for i, n in src_groups.items() if i not in groups)} | licences {sorted(n for i, n in src_lics.items() if i not in have)}")
