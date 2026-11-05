"""Delete exactly the records listed in data/cabopol-demo/manifest.json, newest first. Run from the project root.

Usage: python scripts/cabopol/cleanup_demo_data.py <org alias>
It only touches Ids in the manifest. Activated currencies stay active; deactivate them in Setup if needed.
Uses the Composite API in a POST body, because "sf api request rest" rejects DELETE without a body entry.
"""
import json
import os
import subprocess
import sys
import tempfile

ORG = sys.argv[1]
MANIFEST = os.path.join("data", "cabopol-demo", "manifest.json")
API = "/services/data/v68.0"
BATCH = 25


def composite(requests):
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump({"allOrNone": False, "compositeRequest": requests}, f)
        name = f.name
    proc = subprocess.run(["sf.cmd", "api", "request", "rest", f"{API}/composite", "--method", "POST", "--body", f"@{name}", "--target-org", ORG],
                          capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
    os.unlink(name)
    if not proc.stdout.strip():
        sys.exit(f"Composite call failed, manifest kept: {proc.stderr[:400]}")
    return json.loads(proc.stdout)


def query(soql):
    proc = subprocess.run(["sf.cmd", "data", "query", "--query", soql, "--target-org", ORG, "--json"], capture_output=True,
                          text=True, encoding="utf-8", errors="replace", timeout=300)
    return json.loads(proc.stdout)["result"]["records"]


if not os.path.exists(MANIFEST):
    sys.exit("No manifest, nothing to remove.")
with open(MANIFEST, encoding="utf-8") as f:
    records = json.load(f)

ordered = []
for record in reversed(records):
    if record["type"] == "ContentVersion":
        rows = query(f"SELECT ContentDocumentId FROM ContentVersion WHERE Id = '{record['id']}'")
        ordered += [("ContentDocument", r["ContentDocumentId"]) for r in rows]
    else:
        ordered.append((record["type"], record["id"]))

deleted, failed = {}, []
for start in range(0, len(ordered), BATCH):
    chunk = ordered[start:start + BATCH]
    requests = [{"method": "DELETE", "url": f"{API}/sobjects/{t}/{i}", "referenceId": f"r{n}"} for n, (t, i) in enumerate(chunk)]
    response = composite(requests)
    results = response.get("compositeResponse") if isinstance(response, dict) else None
    if results is None:
        sys.exit(f"Unexpected response, manifest kept: {json.dumps(response)[:400]}")
    for (sobject, record_id), result in zip(chunk, results):
        # 404 means an earlier delete already cascaded to this record.
        if result["httpStatusCode"] in (200, 204, 404):
            deleted[sobject] = deleted.get(sobject, 0) + 1
        else:
            failed.append((sobject, record_id, result["body"]))

print("Removed:", deleted)
for item in failed[:10]:
    print("FAILED", json.dumps(item)[:300])
if failed:
    sys.exit(f"{len(failed)} records could not be deleted. The manifest was kept.")
os.remove(MANIFEST)
print("All demo records removed.")
