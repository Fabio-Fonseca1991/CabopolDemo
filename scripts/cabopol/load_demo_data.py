"""Load the fictitious Cabopol demo dataset. Run from the project root.

Usage: python scripts/cabopol/load_demo_data.py <org alias> [--plan]
--plan prints the generated dataset and its checks without touching the org.
Builds 15 clients, 5 per currency (EUR, RSD, MAD), with deals, orders and invoices for 2025 and for 2026 up to TODAY.
The same seed always gives the same data. Needs openpyxl. Every created Id goes to data/cabopol-demo/manifest.json as it is created,
so scripts/cabopol/cleanup_demo_data.py can remove exactly these records.

Product names are from cabopol.com. Prices, codes, clients and values are fictitious.
Orders are never set to Activated, so the active RC_ Order flows that create assets and billing do not fire.
Orders have no contract here. Run scripts/cabopol/build_contract_demo.py afterwards to add the contract deals.
Accounts set analyticsdemo_batch_id__c, the field the SDO Case flows use to skip automation.
"""
import base64
import collections
import datetime
import io
import json
import os
import random
import subprocess
import sys
import tempfile
import unicodedata

import openpyxl

ORG = sys.argv[1]
PLAN_ONLY = "--plan" in sys.argv
API = "/services/data/v68.0"
OUT_DIR = os.path.join("data", "cabopol-demo")
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
TAG = "CABDEMO"
TODAY = "2026-11-05"
SEED = 20261105
# Units per 1 EUR, the corporate currency.
CURRENCY_RATES = {"USD": 1 / 0.85, "RSD": 100 / 0.85, "MAD": 9.0 / 0.85}
FROM_EUR = {"EUR": 1.0, **CURRENCY_RATES}

os.makedirs(OUT_DIR, exist_ok=True)
if not PLAN_ONLY and os.path.exists(MANIFEST):
    sys.exit(f"{MANIFEST} already exists. Run the cleanup script first.")
created = []


def save_manifest():
    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(created, f, indent=1)


def rest(method, path, body=None):
    args = ["sf.cmd", "api", "request", "rest", API + path, "--method", method, "--target-org", ORG]
    name = None
    if body is not None:
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
            json.dump(body, f)
            name = f.name
        args += ["--body", f"@{name}"]
    proc = subprocess.run(args, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
    if name:
        os.unlink(name)
    try:
        return json.loads(proc.stdout) if proc.stdout.strip() else {}
    except json.JSONDecodeError:
        raise SystemExit(f"Bad response for {method} {path}: {proc.stdout[:400]} {proc.stderr[:400]}")


def query(soql):
    out = subprocess.run(["sf.cmd", "data", "query", "--query", soql, "--target-org", ORG, "--json"], capture_output=True,
                         text=True, encoding="utf-8", errors="replace", timeout=300)
    data = json.loads(out.stdout)
    if data.get("status") != 0:
        raise SystemExit(f"Query failed: {soql}: {data.get('message')}")
    return data["result"]["records"]


def insert(sobject, records):
    ids = []
    for start in range(0, len(records), 100):
        chunk = records[start:start + 100]
        body = {"allOrNone": True, "records": [{"attributes": {"type": sobject}, **r} for r in chunk]}
        results = rest("POST", "/composite/sobjects", body)
        if not isinstance(results, list):
            raise SystemExit(f"{sobject} insert failed: {json.dumps(results)[:900]}\nRun the cleanup script.")
        for rec, res in zip(chunk, results):
            if not res.get("success"):
                raise SystemExit(f"{sobject} insert failed: {res.get('errors')}\nrecord: {json.dumps(rec)[:500]}\nRun the cleanup script.")
            ids.append(res["id"])
            created.append({"type": sobject, "id": res["id"]})
        save_manifest()
    print(f"  {sobject}: {len(ids)}", flush=True)
    return ids


def price(eur, currency):
    return round(eur * FROM_EUR[currency], 2)


def days_after(iso, days):
    return (datetime.date.fromisoformat(iso) + datetime.timedelta(days=days)).isoformat()


# Name, family, material and application follow cabopol.com. Price is illustrative EUR per kg. Transportation is a list price only: deals calculate it from weight and location.
PRODUCTS = {
    "POWER": ("Polyprime POWER", "Polyprime", "PVC. Energy: low voltage.", 1.85),
    "T2T3": ("Polyprime T2/T3", "Polyprime", "PVC. Automotive cable: T2, T3, JASO, CIVUS, data, coaxial.", 2.30),
    "PDATA": ("Polyprime DATA", "Polyprime", "PVC. Telecom: data, LAN.", 2.10),
    "FLEX": ("Polyprime FLEX", "Polyprime", "PVC. Footwear and consumer goods: soles, shoe and boot injection.", 2.05),
    "RIGID": ("Polyprime FLEX/RIGID", "Polyprime", "PVC. Industry and construction: sealing profiles, cable trunking.", 1.95),
    "RPVC": ("R-Polyprime", "Polyprime", "Recycled PVC. Construction and footwear.", 1.65),
    "HZ": ("Sofiplus HZ", "Sofiplus", "LSZH. Low voltage, CPR.", 3.20),
    "ONELS": ("Sofiplus ONE (LSZH)", "Sofiplus", "LSZH. Telecom: data, optical fibre, LAN.", 3.40),
    "ONESOL": ("Sofiplus ONE (HF/XLPO)", "Sofiplus", "HF, XLPO. Energy: solar, photovoltaic.", 3.90),
    "SDATA": ("Sofiplus DATA", "Sofiplus", "PE, PP, XLPE. Automotive cable: coaxial, Ethernet, data.", 3.10),
    "AT": ("Sofiplus AT", "Sofiplus", "PP, XLPO. Automotive cable: T3, T4, EV charging.", 4.10),
    "TEC": ("Lacoflex TEC", "Lacoflex", "TPE-S, TPU. Energy and automotive cable: robotics, oil resistant, EV charging.", 4.20),
    "SBS": ("Lacoflex SBS", "Lacoflex", "TPE-S. Footwear: sole injection.", 2.30),
    "SEBS": ("Lacoflex SEBS", "Lacoflex", "TPE-S. Automotive, industry, consumer goods and footwear.", 3.10),
    "RTPE": ("R-Lacoflex", "Lacoflex", "Recycled TPE-S and TPE-O. Automotive, consumer goods, footwear.", 2.40),
    "BIO": ("BIO-Lacoflex", "Lacoflex", "Biobased TPE-S. Consumer goods and personal care.", 4.60),
    "PPTEC": ("Sofiprime TEC", "Sofiprime", "PP. Automotive (interior, exterior, under the hood), industry, consumer goods.", 1.95),
    "RPP": ("R-Sofiprime", "Sofiprime", "Recycled PP. Automotive, industry, consumer goods, home appliances.", 1.60),
    "PA": ("Polyamis", "Polyamis", "PA6, PA6.6. Automotive, industry, consumer goods.", 3.70),
    "RPA": ("R-Polyamis", "Polyamis", "Recycled PA6, PA6.6. Automotive, construction, consumer goods.", 3.10),
    "TRANSPORT": ("Transportation", "Service", "Delivery of the whole order, priced from its weight and the delivery location.", 300.00),
}
DEMO_NOTE = " Name from the public Cabopol catalogue; demo code and price, not official."
SERVICE_NOTE = " Demo price, not official."
SERVICE_UNITS = {"TRANSPORT": "Order"}

CABLES = ["POWER", "PDATA", "HZ", "T2T3", "ONELS"]
AUTO = ["PPTEC", "RPP", "PA", "RPA", "SEBS"]
SHOES = ["SBS", "FLEX", "RTPE", "SEBS", "BIO"]
ENERGY = ["POWER", "HZ", "ONESOL", "TEC"]
CONVERTER = ["RIGID", "RPVC", "PPTEC", "SEBS", "RPP"]
CABLE_FIELDS = {"Tipo_Cliente__c": "Fabricante de Cabos", "Setor_Atividade__c": "Cabos e Fios"}
AUTO_FIELDS = {"Tipo_Cliente__c": "Transformador", "Setor_Atividade__c": "Injecao e Extrusao"}
SHOE_FIELDS = {"Tipo_Cliente__c": "Fabricante de Calcado", "Setor_Atividade__c": "Calcado"}
ENERGY_FIELDS = {"Tipo_Cliente__c": "Distribuidor", "Setor_Atividade__c": "Cabos e Fios"}
PAYMENT_DAYS = {"30 Dias": 30, "60 Dias": 60, "90 Dias": 90}


def client(name, currency, street, city, postal, country, dial, nif, profile, products, apps, eco, terms, scale, contacts):
    return {"Name": name, "currency": currency, "BillingStreet": street, "BillingCity": city, "BillingPostalCode": postal, "BillingCountry": country,
            "dial": dial, "nif": nif, "fields": profile, "products": products, "Aplicacoes__c": apps, "Solucoes_Eco__c": eco, "Condicoes_Pagamento__c": terms,
            "scale": scale, "contacts": contacts}


CLIENTS = {
    "C1": client("Cabos Atlântico Demo, Lda.", "EUR", "Rua da Demonstração, 1", "Aveiro", "3800-000", "Portugal", "+351", "PT", CABLE_FIELDS, CABLES, "Energia;Telecom;Cabo Automovel", "Reciclado", "60 Dias", 1.3,
                 [("Marta", "Purchasing Director", "Purchasing"), ("Rui", "Process Engineer", "Engineering")]),
    "C2": client("AutoDelovi Demo d.o.o.", "RSD", "Ulica Demo 1", "Kragujevac", "34000", "Serbia", "+381", "RS", AUTO_FIELDS, AUTO, "Automovel;Sob o Capo;Interior", "Reciclado", "60 Dias", 1.2,
                 [("Jelena", "Purchasing Manager", "Purchasing"), ("Nikola", "Quality Engineer", "Quality")]),
    "C3": client("Atlas Calçado Demo SARL", "MAD", "Rue de la Démonstration 1", "Tangier", "90000", "Morocco", "+212", "MA", SHOE_FIELDS, SHOES, "Bens de Consumo e Cuidados Pessoais", "Reciclado;Biobased", "30 Dias", 1.1,
                 [("Salma", "Production Director", "Production"), ("Youssef", "Purchasing Manager", "Purchasing")]),
    "C4": client("Fios do Vouga Demo, S.A.", "EUR", "Avenida da Demonstração, 2", "Águeda", "3750-000", "Portugal", "+351", "PT", CABLE_FIELDS, CABLES, "Energia;Telecom", "Reciclado", "60 Dias", 0.9,
                 [("Inês", "Purchasing Director", "Purchasing"), ("Tiago", "Product Engineer", "Engineering")]),
    "C5": client("Injeção Lis Demo, Lda.", "EUR", "Rua Demo, 3", "Leiria", "2400-000", "Portugal", "+351", "PT", AUTO_FIELDS, CONVERTER, "Construcao;Industria", "Reciclado", "30 Dias", 0.7,
                 [("Sofia", "Purchasing Manager", "Purchasing"), ("Miguel", "Production Director", "Production")]),
    "C6": client("Solas do Ave Demo, Lda.", "EUR", "Travessa Demo, 4", "Felgueiras", "4610-000", "Portugal", "+351", "PT", SHOE_FIELDS, SHOES, "Bens de Consumo e Cuidados Pessoais", "Biobased", "60 Dias", 0.8,
                 [("Carla", "Purchasing Director", "Purchasing"), ("Bruno", "Quality Technician", "Quality")]),
    "C7": client("Componentes Rías Demo, S.L.", "EUR", "Calle Demostración 5", "Vigo", "36200", "Spain", "+34", "ES", AUTO_FIELDS, AUTO, "Automovel;Exterior;Interior", "Reciclado", "90 Dias", 1.5,
                 [("Lucía", "Purchasing Manager", "Purchasing"), ("Javier", "Process Engineer", "Engineering")]),
    "C8": client("Kablovi Morava Demo d.o.o.", "RSD", "Ulica Demo 2", "Niš", "18000", "Serbia", "+381", "RS", CABLE_FIELDS, CABLES, "Energia;Cabo Automovel", "Reciclado", "60 Dias", 1.0,
                 [("Milica", "Purchasing Manager", "Purchasing"), ("Stefan", "Product Engineer", "Engineering")]),
    "C9": client("Plastika Sava Demo d.o.o.", "RSD", "Ulica Demo 3", "Novi Sad", "21000", "Serbia", "+381", "RS", AUTO_FIELDS, CONVERTER, "Construcao;Industria", "Reciclado", "30 Dias", 0.6,
                 [("Dragana", "Purchasing Director", "Purchasing"), ("Marko", "Production Director", "Production")]),
    "C10": client("Obuća Zlatibor Demo d.o.o.", "RSD", "Ulica Demo 4", "Čačak", "32000", "Serbia", "+381", "RS", SHOE_FIELDS, SHOES, "Bens de Consumo e Cuidados Pessoais", "Reciclado", "60 Dias", 0.7,
                  [("Ivana", "Purchasing Manager", "Purchasing"), ("Luka", "Quality Technician", "Quality")]),
    "C11": client("Elektro Dunav Demo d.o.o.", "RSD", "Ulica Demo 5", "Belgrade", "11000", "Serbia", "+381", "RS", ENERGY_FIELDS, ENERGY, "Energia;Eletrico e Eletronica", "Reciclado", "90 Dias", 0.9,
                  [("Tamara", "Sales Director", "Sales"), ("Filip", "Purchasing Manager", "Purchasing")]),
    "C12": client("Câbles Maghreb Demo SARL", "MAD", "Rue de la Démonstration 2", "Casablanca", "20000", "Morocco", "+212", "MA", CABLE_FIELDS, CABLES, "Energia;Telecom", "Reciclado", "60 Dias", 1.4,
                  [("Fatima", "Purchasing Director", "Purchasing"), ("Karim", "Process Engineer", "Engineering")]),
    "C13": client("Composants Rif Demo SARL", "MAD", "Rue de la Démonstration 3", "Kénitra", "14000", "Morocco", "+212", "MA", AUTO_FIELDS, AUTO, "Automovel;Interior;Sob o Capo", "Reciclado", "60 Dias", 1.0,
                  [("Nadia", "Purchasing Manager", "Purchasing"), ("Omar", "Quality Engineer", "Quality")]),
    "C14": client("Plastiques Souss Demo SARL", "MAD", "Rue de la Démonstration 4", "Agadir", "80000", "Morocco", "+212", "MA", AUTO_FIELDS, CONVERTER, "Construcao;Eletrodomesticos e Utensilios de Cozinha", "Reciclado", "30 Dias", 0.6,
                  [("Leila", "Production Director", "Production"), ("Hassan", "Purchasing Manager", "Purchasing")]),
    "C15": client("Énergie Tensift Demo SARL", "MAD", "Rue de la Démonstration 5", "Marrakesh", "40000", "Morocco", "+212", "MA", ENERGY_FIELDS, ENERGY, "Energia;Eletrico e Eletronica", "Reciclado", "90 Dias", 0.8,
                  [("Amina", "Sales Director", "Sales"), ("Rachid", "Purchasing Manager", "Purchasing")]),
}
MONTH_NAMES = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


def won_months(year, number):
    """4 different months per client, spread evenly over the year. 2026 stops in October, because invoices follow the deal by 16 days."""
    span = 12 if year == 2025 else 10
    step = 5 if year == 2025 else 3
    return sorted((((number - 1) * 4 + k) * step % span) + 1 for k in range(4))


LOST_COUNTS = {2025: [1, 2, 0, 3, 1], 2026: [0, 1, 2, 1, 3]}
OPEN_STAGES = [("Qualification", ("Nao", "Medio", "Agendar Nova Visita")), ("Proposal/Quote", ("Sim", "Alto", "Enviar Proposta")), ("Negotiation", ("Nao", "Medio", "Enviar Ficha Tecnica"))]
OPEN_CLOSE_DATES = ["2026-12-15", "2027-01-20", "2027-02-18", "2027-03-16"]
rng = random.Random(SEED)
CONTRACTS, DEALS, ORDERS, DRAFT_LINES, INVOICES = {}, {}, {}, {}, {}


def families(lines):
    return ";".join(sorted({PRODUCTS[p][1] for p, _ in lines}))


def deal_label(lines):
    return " and ".join(PRODUCTS[p][0] for p, _ in lines)


def pick_lines(info, volume=1.0):
    """1 or 2 products. Quantities in whole tonnes, at least 2 t."""
    products = rng.sample(info["products"], 2 if rng.random() < 0.35 else 1)
    return [(p, max(2, round(rng.randint(5, 24) * info["scale"] * volume)) * 1000) for p in products]


def line_total(lines, currency):
    return round(sum(price(PRODUCTS[p][3], currency) * kg for p, kg in lines), 2)


for number, (key, info) in enumerate(CLIENTS.items(), 1):
    currency = info["currency"]
    terms = PAYMENT_DAYS[info["Condicoes_Pagamento__c"]]
    CONTRACTS[f"K{number}"] = (key, currency)
    volume_2026 = rng.uniform(0.85, 1.3)
    for year, volume in ((2025, 1.0), (2026, volume_2026)):
        for n, month in enumerate(won_months(year, number), 1):
            lines = pick_lines(info, volume)
            deal_currency, contract, label = currency, f"K{number}", None
            if key == "C1" and year == 2026 and n == 3:
                # One client with a second currency, to show amounts in two currencies are never summed.
                CONTRACTS["KU"] = (key, "USD")
                deal_currency, contract, lines, label = "USD", "KU", [("ONESOL", 12000)], "Sofiplus ONE - Solar Export"
            closed = f"{year}-{month:02d}-{rng.randint(3, 10):02d}"
            dkey = f"W{number}-{year}-{n}"
            DEALS[dkey] = (key, deal_currency, label or f"{deal_label(lines)} - Supply {MONTH_NAMES[month - 1]}/{year}", "Closed Won", closed, lines, ("Sim", "Encomenda Confirmada", families(lines), "Agendar Nova Visita"))
            okey = f"O{number}-{year}-{n}"
            ORDERS[okey] = (key, contract, dkey, days_after(closed, 6), "Delivered")
            issued = days_after(closed, 16)
            due = days_after(issued, terms)
            if year == 2025 or n <= 2 or deal_currency != currency:
                state, paid = "Paga", 1.0
            elif n == 4:
                state, paid = ("Emitida", 0.0) if due >= TODAY else ("Vencida", 0.0) if number % 2 else ("Paga", 1.0)
            else:
                state, paid = [("Vencida", 0.0), ("Parcialmente Paga", 0.5), ("Paga", 1.0)][number % 3]
                if state == "Vencida" and due >= TODAY:
                    state = "Emitida"
            INVOICES[okey] = (issued, terms, state, paid)
        for n in range(LOST_COUNTS[year][(number - 1) % 5]):
            lines = pick_lines(info, volume)
            month = rng.randint(1, 10 if year == 2026 else 12)
            DEALS[f"L{number}-{year}-{n + 1}"] = (key, currency, f"{deal_label(lines)} - Proposal {MONTH_NAMES[month - 1]}/{year}", "Closed Lost", f"{year}-{month:02d}-{rng.randint(12, 25):02d}", lines, ("Nao", "Baixo", families(lines), "Sem Seguimento"))
    for n in range(1 if number <= 3 else 2):
        lines = pick_lines(info)
        stage, (decider, potential, follow_up) = OPEN_STAGES[(number + n) % 3]
        DEALS[f"A{number}-{n + 1}"] = (key, currency, f"{deal_label(lines)} - Project {OPEN_CLOSE_DATES[(number + n) % 4][:4]}{' (phase ' + str(n + 1) + ')' if n else ''}", stage, OPEN_CLOSE_DATES[(number + n) % 4], lines, (decider, potential, families(lines), follow_up))
    if number % 5 == 1:
        okey = f"OD{number}"
        DRAFT_LINES[okey] = [(info["products"][0], 8000)]
        ORDERS[okey] = (key, f"K{number}", None, "2026-10-20", "Draft")

# Named open deals that the email template test and the demo script rely on.
DEALS["D4"] = ("C1", "EUR", "Sofiplus AT - EV Automotive Cable", "Proposal/Quote", "2026-12-15", [("AT", 15000)], ("Sim", "Alto", "Sofiplus", "Enviar Proposta"))
DEALS["D7"] = ("C2", "RSD", "R-Polyamis - Project 2027", "Negotiation", "2027-01-30", [("RPA", 10000)], ("Nao", "Medio", "Polyamis", "Enviar Ficha Tecnica"))
DEALS["D10"] = ("C3", "MAD", "BIO-Lacoflex - Collection 2027", "Qualification", "2027-02-28", [("BIO", 8000)], ("Nao", "Medio", "Lacoflex", "Agendar Nova Visita"))
# One open deal per currency sits in the stage where the customer tests the material.
for sample_deal in ("A6-1", "A9-1", "A15-1"):
    DEALS[sample_deal] = DEALS[sample_deal][:3] + ("Samples & Approval",) + DEALS[sample_deal][4:]
# Negotiation happens on the quote, so those deals sit at Proposal/Quote with the quote In Review.
# One per currency has its quote accepted and sits at Awaiting Delivery.
ORDER_DEALS = ("A4-2", "A10-2", "A14-1")
IN_REVIEW = {k for k, d in DEALS.items() if d[3] == "Negotiation"}
for review_deal in IN_REVIEW:
    DEALS[review_deal] = DEALS[review_deal][:3] + ("Awaiting Delivery" if review_deal in ORDER_DEALS else "Proposal/Quote",) + DEALS[review_deal][4:]

# Invoice numbers run in date order within each year.
counters = collections.Counter()
INVOICE_ROWS = []
for okey in sorted(INVOICES, key=lambda k: INVOICES[k][0]):
    issued, terms, state, paid = INVOICES[okey]
    year = issued[:4]
    counters[year] += 1
    client_key, contract, deal = ORDERS[okey][:3]
    currency = CONTRACTS[contract][1]
    INVOICE_ROWS.append({"order": okey, "number": f"INV DEMO-{year}-{counters[year]:03d}", "issued": issued, "days": terms, "state": state, "paid": paid, "client": client_key, "currency": currency,
                         "total": line_total(DEALS[deal][5], currency)})

OPEN_BALANCE = {key: 0 for key in CLIENTS}
for row in INVOICE_ROWS:
    if row["currency"] == CLIENTS[row["client"]]["currency"]:
        OPEN_BALANCE[row["client"]] = round(OPEN_BALANCE[row["client"]] + row["total"] * (1 - row["paid"]), 2)
# The credit limit always leaves room above the open balance.
for key, info in CLIENTS.items():
    info["CreditLimit__c"] = round(OPEN_BALANCE[key] * 2 + price(50000 * info["scale"], info["currency"]), -4)

if PLAN_ONLY:
    print("clients by currency:", dict(collections.Counter(c["currency"] for c in CLIENTS.values())))
    print("deals by stage:", dict(collections.Counter(d[3] for d in DEALS.values())))
    print("deals by close year:", dict(sorted(collections.Counter(d[4][:4] for d in DEALS.values()).items())))
    print("orders by status:", dict(collections.Counter(o[4] for o in ORDERS.values())))
    print("invoices by year and currency:", dict(sorted(collections.Counter((r["issued"][:4], r["currency"]) for r in INVOICE_ROWS).items())))
    print("invoices by state:", dict(collections.Counter(r["state"] for r in INVOICE_ROWS)))
    print("invoices per month:", dict(sorted(collections.Counter(r["issued"][:7] for r in INVOICE_ROWS).items())))
    problems = [r["number"] for r in INVOICE_ROWS if r["issued"] > TODAY]
    problems += [d[2] for d in DEALS.values() if d[3].startswith("Closed") and d[4] > TODAY]
    problems += [d[2] for d in DEALS.values() if not d[3].startswith("Closed") and d[4] <= TODAY]
    problems += [o for o, v in ORDERS.items() if v[3] > TODAY]
    problems += [r["number"] + " overdue state wrong" for r in INVOICE_ROWS if r["state"] == "Vencida" and days_after(r["issued"], r["days"]) >= TODAY]
    problems += [r["number"] + " open but not due, marked paid" for r in INVOICE_ROWS if r["state"] == "Emitida" and days_after(r["issued"], r["days"]) < TODAY]
    print("date and state problems:", problems or "none")
    print("names repeated within a client:", [n for n, c in collections.Counter((d[0], d[2]) for d in DEALS.values()).items() if c > 1] or "none")
    print("months repeated within a client:", [n for n in range(1, len(CLIENTS) + 1) for y in (2025, 2026) if len(set(won_months(y, n))) != 4] or "none")
    for key, info in CLIENTS.items():
        year_totals = collections.Counter()
        for r in INVOICE_ROWS:
            if r["client"] == key:
                year_totals[(r["issued"][:4], r["currency"])] += r["total"]
        closed = [d for d in DEALS.values() if d[0] == key and d[3].startswith("Closed")]
        print(f"  {key} {info['Name']} | {info['currency']} | invoiced {dict((k, round(v)) for k, v in sorted(year_totals.items()))} | open {OPEN_BALANCE[key]} | limit {info['CreditLimit__c']} | won {sum(d[3] == 'Closed Won' for d in closed)} of {len(closed)} closed")
    sys.exit(0)


def build_excel(deal_name, lines, currency):
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = "Quote"
    ws.append(["DEMO QUOTE - fictitious data, illustrative and unofficial prices"])
    ws.append(["Deal", deal_name])
    ws.append([])
    ws.append(["Product", "Quantity (kg)", f"Price ({currency}/kg)", f"Total ({currency})"])
    first = ws.max_row + 1
    for key, kg in lines:
        row = ws.max_row + 1
        ws.append([PRODUCTS[key][0], kg, price(PRODUCTS[key][3], currency), f"=B{row}*C{row}"])
    ws.append(["Total", None, None, f"=SUM(D{first}:D{ws.max_row})"])
    for col, width in zip("ABCD", (34, 18, 18, 16)):
        ws.column_dimensions[col].width = width
    buffer = io.BytesIO()
    wb.save(buffer)
    return buffer.getvalue()


print("Currencies", flush=True)
active = {r["IsoCode"] for r in query("SELECT IsoCode FROM CurrencyType WHERE IsActive = true")}
for iso, rate in CURRENCY_RATES.items():
    if iso not in active:
        result = rest("POST", "/sobjects/CurrencyType", {"IsoCode": iso, "ConversionRate": rate, "DecimalPlaces": 2, "IsActive": True})
        if not result.get("success") if isinstance(result, dict) else True:
            raise SystemExit(f"Currency {iso} failed: {json.dumps(result)[:400]}")
        print(f"  activated {iso} at {rate}", flush=True)
print("  active:", sorted(r["IsoCode"] for r in query("SELECT IsoCode FROM CurrencyType WHERE IsActive = true")), flush=True)

standard_book = query("SELECT Id FROM Pricebook2 WHERE IsStandard = true")[0]["Id"]
rt_account = query("SELECT Id FROM RecordType WHERE SobjectType = 'Account' AND DeveloperName = 'Cliente_Cabopol'")[0]["Id"]
rt_opp = query("SELECT Id FROM RecordType WHERE SobjectType = 'Opportunity' AND DeveloperName = 'Negocio_Cabopol'")[0]["Id"]
business_hours = query("SELECT Id FROM BusinessHours WHERE IsDefault = true")[0]["Id"]

print("Catalogue", flush=True)
keys = list(PRODUCTS)
product_ids = dict(zip(keys, insert("Product2", [
    {"Name": PRODUCTS[k][0], "ProductCode": f"DEMO-{k}", "Family": PRODUCTS[k][1], "Description": PRODUCTS[k][2] + (SERVICE_NOTE if k in SERVICE_UNITS else DEMO_NOTE), "QuantityUnitOfMeasure": SERVICE_UNITS.get(k, "kg"),
     "IsActive": True, "External_ID__c": f"{TAG}-PROD-{k}"} for k in keys])))
book = insert("Pricebook2", [{"Name": "Cabopol Demo 2026 - Illustrative Prices (not official)", "IsActive": True, "External_ID__c": f"{TAG}-PB",
                              "Description": "Fictitious demo prices: per kg for compounds, calculated per order for transportation. These are not Cabopol prices."}])[0]
currencies = ["EUR", "USD", "RSD", "MAD"]
insert("PricebookEntry", [{"Pricebook2Id": standard_book, "Product2Id": product_ids[k], "UnitPrice": price(PRODUCTS[k][3], c), "CurrencyIsoCode": c, "IsActive": True}
                          for k in keys for c in currencies])
pairs = [(k, c) for k in keys for c in currencies]
entry_ids = dict(zip(pairs, insert("PricebookEntry", [{"Pricebook2Id": book, "Product2Id": product_ids[k], "UnitPrice": price(PRODUCTS[k][3], c), "CurrencyIsoCode": c,
                                                       "IsActive": True, "UseStandardPrice": False} for k, c in pairs])))

print("Clients", flush=True)
ckeys = list(CLIENTS)
account_ids = dict(zip(ckeys, insert("Account", [
    {"RecordTypeId": rt_account, "CurrencyIsoCode": CLIENTS[k]["currency"], "Industry": "Manufacturing", "RGPD_Consentimento__c": True, "RGPD_Data__c": "2025-01-15",
     "External_ID__c": f"{TAG}-ACC-{k}", "analyticsdemo_batch_id__c": TAG, "Description": "Fictitious customer created for the Cabopol demo.",
     "Name": CLIENTS[k]["Name"], "BillingStreet": CLIENTS[k]["BillingStreet"], "BillingCity": CLIENTS[k]["BillingCity"], "BillingPostalCode": CLIENTS[k]["BillingPostalCode"], "BillingCountry": CLIENTS[k]["BillingCountry"],
     "Phone": f"{CLIENTS[k]['dial']} 000 000 {n:03d}", "NIF__c": f"DEMO-{CLIENTS[k]['nif']}-{n:04d}", "Numero_Cliente_PHC__c": f"DEMO-{1000 + n}",
     "Aplicacoes__c": CLIENTS[k]["Aplicacoes__c"], "Familias_Interesse__c": ";".join(sorted({PRODUCTS[p][1] for p in CLIENTS[k]["products"]})), "Solucoes_Eco__c": CLIENTS[k]["Solucoes_Eco__c"],
     "Condicoes_Pagamento__c": CLIENTS[k]["Condicoes_Pagamento__c"], "CreditLimit__c": CLIENTS[k]["CreditLimit__c"], **CLIENTS[k]["fields"]} for n, k in enumerate(ckeys, 1)])))


def ascii_name(text):
    return unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()


contact_rows = [(k, first, title, dep) for k in ckeys for first, title, dep in CLIENTS[k]["contacts"]]
contact_ids = insert("Contact", [
    {"AccountId": account_ids[c], "FirstName": first, "LastName": "Demo", "Title": title, "Department": dep, "CurrencyIsoCode": CLIENTS[c]["currency"],
     "Email": f"{ascii_name(first).lower()}.demo@example.com", "Phone": f"{CLIENTS[c]['dial']} 000 000 {ckeys.index(c) + 1:03d}", "External_ID__c": f"{TAG}-CON-{ascii_name(first)}"} for c, first, title, dep in contact_rows])
first_contact = {c: contact_ids[[row[0] for row in contact_rows].index(c)] for c in ckeys}

# CONTRACTS only carries each order's currency now. Contract deals are built by build_contract_demo.py.

print("Deals", flush=True)
dkeys = list(DEALS)
deal_ids = dict(zip(dkeys, insert("Opportunity", [
    {"RecordTypeId": rt_opp, "AccountId": account_ids[DEALS[k][0]], "CurrencyIsoCode": DEALS[k][1], "Name": DEALS[k][2], "StageName": DEALS[k][3], "CloseDate": DEALS[k][4],
     "Pricebook2Id": book, "Decisor_Presente__c": DEALS[k][6][0], "Potencial_Venda__c": DEALS[k][6][1], "Familias_Discutidas__c": DEALS[k][6][2],
     "Seguimento_Recomendado__c": DEALS[k][6][3], "Description": "Fictitious demo deal.", "External_ID__c": f"{TAG}-OPP-{k}"} for k in dkeys])))
insert("OpportunityLineItem", [
    {"OpportunityId": deal_ids[k], "PricebookEntryId": entry_ids[(p, DEALS[k][1])], "Quantity": kg, "UnitPrice": price(PRODUCTS[p][3], DEALS[k][1])}
    for k in dkeys for p, kg in DEALS[k][5]])

print("Quotes and Excel", flush=True)
quotes = {"D4": ("Quote Sofiplus AT - Demo", "Presented", "2026-12-31", "C1"), "D7": ("Quote R-Polyamis - Demo", "In Review", "2027-01-31", "C2")}
for k, d in DEALS.items():
    if k not in quotes and d[3] in ("Proposal/Quote", "Awaiting Delivery"):
        status = "Accepted" if k in ORDER_DEALS else "In Review" if k in IN_REVIEW else "Presented"
        quotes[k] = (f"Quote {deal_label(d[5])} - Demo", status, "2027-03-31", d[0])
qkeys = list(quotes)
quote_ids = dict(zip(qkeys, insert("Quote", [
    {"OpportunityId": deal_ids[k], "QuoteAccountId": account_ids[quotes[k][3]], "Pricebook2Id": book, "Name": quotes[k][0], "Status": quotes[k][1], "ExpirationDate": quotes[k][2],
     "ContactId": first_contact[quotes[k][3]]} for k in qkeys])))
insert("QuoteLineItem", [
    {"QuoteId": quote_ids[k], "PricebookEntryId": entry_ids[(p, DEALS[k][1])], "Product2Id": product_ids[p], "Quantity": kg, "UnitPrice": price(PRODUCTS[p][3], DEALS[k][1])}
    for k in qkeys for p, kg in DEALS[k][5]])
# One quote shows transportation, synced to its deal. Salesforce makes those lines, so they aren't in the manifest; they go with their parents.
transport_deal = next(k for k in qkeys if DEALS[k][0] == "C7")
rest("PATCH", f"/sobjects/Quote/{quote_ids[transport_deal]}", {"Transportation_Needed__c": "Yes"})
rest("PATCH", f"/sobjects/Opportunity/{deal_ids[transport_deal]}", {"SyncedQuoteId": quote_ids[transport_deal]})
excel = build_excel(DEALS["D4"][2], DEALS["D4"][5], DEALS["D4"][1])
excel_name = "Demo_Quote_Sofiplus_AT.xlsx"
with open(os.path.join(OUT_DIR, excel_name), "wb") as f:
    f.write(excel)
insert("ContentVersion", [{"Title": "Demo Quote Sofiplus AT", "PathOnClient": excel_name, "VersionData": base64.b64encode(excel).decode(), "FirstPublishLocationId": deal_ids["D4"]}])

print("Orders", flush=True)
okeys = list(ORDERS)
order_ids = dict(zip(okeys, insert("Order", [
    {"AccountId": account_ids[ORDERS[k][0]], "OpportunityId": deal_ids[ORDERS[k][2]] if ORDERS[k][2] else None,
     "EffectiveDate": ORDERS[k][3], "Status": ORDERS[k][4], "Pricebook2Id": book, "CurrencyIsoCode": CONTRACTS[ORDERS[k][1]][1],
     # Delivered orders shipped a day after the order date and arrived two days later.
     "Shipped_Date__c": days_after(ORDERS[k][3], 1) if ORDERS[k][4] == "Delivered" else None,
     "Delivered_Date__c": days_after(ORDERS[k][3], 3) if ORDERS[k][4] == "Delivered" else None,
     # Historical orders stand for orders sent by the order system, so they need no quote (validation rule Order_From_Quote).
     "Order_Source__c": "Integration",
     "Description": "Fictitious demo order.", "External_ID__c": f"{TAG}-ORD-{k}"} for k in okeys])))
order_lines, totals = [], {}
for k in okeys:
    currency = CONTRACTS[ORDERS[k][1]][1]
    lines = DEALS[ORDERS[k][2]][5] if ORDERS[k][2] else DRAFT_LINES[k]
    totals[k] = 0
    for p, kg in lines:
        unit = price(PRODUCTS[p][3], currency)
        totals[k] = round(totals[k] + unit * kg, 2)
        order_lines.append({"OrderId": order_ids[k], "PricebookEntryId": entry_ids[(p, currency)], "Quantity": kg, "UnitPrice": unit})
insert("OrderItem", order_lines)

print("Finance", flush=True)
for row in INVOICE_ROWS:
    assert row["total"] == totals[row["order"]], row
invoice_ids = insert("Fatura__c", [
    {"Name": r["number"], "Cliente__c": account_ids[r["client"]], "Encomenda__c": order_ids[r["order"]], "Data_Emissao__c": r["issued"],
     "Data_Vencimento__c": days_after(r["issued"], r["days"]), "Estado__c": r["state"], "Valor__c": r["total"], "CurrencyIsoCode": r["currency"]} for r in INVOICE_ROWS])
entries, n = [], 0
for invoice_id, r in zip(invoice_ids, INVOICE_ROWS):
    due = days_after(r["issued"], r["days"])
    n += 1
    entries.append({"Name": f"ST DEMO-{n:04d}", "Cliente__c": account_ids[r["client"]], "Fatura__c": invoice_id, "Data_Documento__c": r["issued"], "Data_Vencimento__c": due,
                    "Tipo_Movimento__c": "Debito", "Estado__c": "Regularizado" if r["paid"] == 1.0 else "Em Aberto", "Valor__c": r["total"], "CurrencyIsoCode": r["currency"]})
    if r["paid"] > 0:
        n += 1
        paid_on = min(due, TODAY) if r["paid"] == 1.0 else min(days_after(r["issued"], 20), TODAY)
        entries.append({"Name": f"ST DEMO-{n:04d}", "Cliente__c": account_ids[r["client"]], "Fatura__c": invoice_id, "Data_Documento__c": paid_on, "Data_Vencimento__c": paid_on,
                        "Tipo_Movimento__c": "Credito", "Estado__c": "Regularizado", "Valor__c": round(r["total"] * r["paid"], 2), "CurrencyIsoCode": r["currency"]})
insert("Conta_Corrente__c", entries)
for c in ckeys:
    result = rest("PATCH", f"/sobjects/Account/{account_ids[c]}", {"Credit_Balance__c": OPEN_BALANCE[c]})
    if result:
        raise SystemExit(f"Balance update failed: {json.dumps(result)[:400]}")

print("Service and activities", flush=True)
CASE_SUBJECTS = {"C1": ("Data sheet request - Sofiplus HZ", "New", "Medium"), "C2": ("Quality issue - Sofiprime TEC batch", "Working", "High"), "C3": ("Data sheet request - Lacoflex SBS", "Working", "Medium")}
insert("Case", [
    {"AccountId": account_ids[c], "ContactId": first_contact[c], "Subject": CASE_SUBJECTS.get(c, (f"Data sheet request - {PRODUCTS[CLIENTS[c]['products'][0]][0]}",))[0],
     "Status": CASE_SUBJECTS.get(c, ("", "New" if n % 2 else "Working"))[1], "Priority": CASE_SUBJECTS.get(c, ("", "", "Medium"))[2], "Origin": "Phone", "Type": "Product Support",
     "BusinessHoursId": business_hours, "Description": "Fictitious demo case.", "External_ID__c": f"{TAG}-CAS-{n}"} for n, c in enumerate(ckeys, 1)])
named_tasks = [("Follow up Sofiplus AT quote", "Not Started", "High", "2026-11-12", "D4", "C1"), ("Review the Excel quote", "In Progress", "Normal", "2026-11-20", "D4", "C1"),
               ("Send R-Polyamis data sheet", "Not Started", "Normal", "2026-11-18", "D7", "C2"), ("Schedule BIO-Lacoflex meeting", "Not Started", "Normal", "2026-11-25", "D10", "C3")]
other_tasks = [(f"Follow up {DEALS[k][2]}", "Not Started", "Normal", days_after(TODAY, 7 + 3 * n), k, DEALS[k][0]) for n, k in enumerate(k for k in dkeys if k.startswith("A"))]
insert("Task", [{"Subject": subject[:255], "Status": status, "Priority": priority, "ActivityDate": due, "WhatId": deal_ids[k], "WhoId": first_contact[c], "External_ID__c": f"{TAG}-TSK-{n}"}
                for n, (subject, status, priority, due, k, c) in enumerate(named_tasks + other_tasks, 1)])

save_manifest()
print("\nLoaded", len(created), "records. Manifest:", MANIFEST)
print("Accounts:", account_ids)
print("Order totals:", totals)
print("Open balances:", OPEN_BALANCE)
