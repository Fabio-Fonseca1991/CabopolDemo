"""Load the fictitious Cabopol demo dataset. Run from the project root.

Usage: python scripts/cabopol/load_demo_data.py <org alias>
Needs openpyxl. Every created Id goes to data/cabopol-demo/manifest.json as it is created,
so scripts/cabopol/cleanup_demo_data.py can remove exactly these records.

Product names are from cabopol.com. Prices, codes, clients and values are fictitious.
Orders are never set to Activated and always have a Contract, so the active RC_ Order flows do not fire.
Accounts set analyticsdemo_batch_id__c, the field the SDO Case flows use to skip automation.
"""
import base64
import io
import json
import os
import subprocess
import sys
import tempfile

import openpyxl

ORG = sys.argv[1]
API = "/services/data/v68.0"
OUT_DIR = os.path.join("data", "cabopol-demo")
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
TAG = "CABDEMO"
USD_RATES = {"EUR": 0.85, "RSD": 100, "MAD": 9.0}
FROM_EUR = {"EUR": 1.0, "USD": 1 / 0.85, "RSD": 100 / 0.85, "MAD": 9.0 / 0.85}

os.makedirs(OUT_DIR, exist_ok=True)
if os.path.exists(MANIFEST):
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
    for start in range(0, len(records), 200):
        chunk = records[start:start + 200]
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
    import datetime
    return (datetime.date.fromisoformat(iso) + datetime.timedelta(days=days)).isoformat()


# Name, family, material and application follow cabopol.com. Price is illustrative EUR per kg.
PRODUCTS = {
    "POWER": ("Polyprime POWER", "Polyprime", "PVC. Energia: baixa tensão.", 1.85),
    "T2T3": ("Polyprime T2/T3", "Polyprime", "PVC. Cabo automóvel: T2, T3, JASO, CIVUS, dados, coaxial.", 2.30),
    "PDATA": ("Polyprime DATA", "Polyprime", "PVC. Telecom: dados, LAN.", 2.10),
    "FLEX": ("Polyprime FLEX", "Polyprime", "PVC. Calçado e bens de consumo: solas, injeção de sapatos e botas.", 2.05),
    "RIGID": ("Polyprime FLEX/RIGID", "Polyprime", "PVC. Indústria e construção: perfis de vedação, calhas para cabos.", 1.95),
    "RPVC": ("R-Polyprime", "Polyprime", "PVC reciclado. Construção e calçado.", 1.65),
    "HZ": ("Sofiplus HZ", "Sofiplus", "LSZH. Baixa tensão, CPR.", 3.20),
    "ONELS": ("Sofiplus ONE (LSZH)", "Sofiplus", "LSZH. Telecom: dados, fibra ótica, LAN.", 3.40),
    "ONESOL": ("Sofiplus ONE (HF/XLPO)", "Sofiplus", "HF, XLPO. Energia: solar, fotovoltaico.", 3.90),
    "SDATA": ("Sofiplus DATA", "Sofiplus", "PE, PP, XLPE. Cabo automóvel: coaxial, Ethernet, dados.", 3.10),
    "AT": ("Sofiplus AT", "Sofiplus", "PP, XLPO. Cabo automóvel: T3, T4, carregamento EV.", 4.10),
    "TEC": ("Lacoflex TEC", "Lacoflex", "TPE-S, TPU. Energia e cabo automóvel: robótica, resistente a óleo, carregamento EV.", 4.20),
    "SBS": ("Lacoflex SBS", "Lacoflex", "TPE-S. Calçado: injeção de sola.", 2.30),
    "SEBS": ("Lacoflex SEBS", "Lacoflex", "TPE-S. Automóvel, indústria, bens de consumo e calçado.", 3.10),
    "RTPE": ("R-Lacoflex", "Lacoflex", "TPE-S e TPE-O reciclados. Automóvel, bens de consumo, calçado.", 2.40),
    "BIO": ("BIO-Lacoflex", "Lacoflex", "TPE-S biobased. Bens de consumo e cuidados pessoais.", 4.60),
    "PPTEC": ("Sofiprime TEC", "Sofiprime", "PP. Automóvel (interior, exterior, sob o capô), indústria, bens de consumo.", 1.95),
    "RPP": ("R-Sofiprime", "Sofiprime", "PP reciclado. Automóvel, indústria, bens de consumo, eletrodomésticos.", 1.60),
    "PA": ("Polyamis", "Polyamis", "PA6, PA6.6. Automóvel, indústria, bens de consumo.", 3.70),
    "RPA": ("R-Polyamis", "Polyamis", "PA6, PA6.6 reciclados. Automóvel, construção, bens de consumo.", 3.10),
}
DEMO_NOTE = " Nome do catálogo público Cabopol; código e preço de demonstração, não oficiais."

CLIENTS = {
    "C1": {"Name": "Cabos Atlântico Demo, Lda.", "currency": "EUR", "BillingStreet": "Rua da Demonstração, 1", "BillingCity": "Aveiro", "BillingPostalCode": "3800-000", "BillingCountry": "Portugal",
           "Phone": "+351 000 000 001", "NIF__c": "DEMO-PT-0001", "Numero_Cliente_PHC__c": "DEMO-1001", "Tipo_Cliente__c": "Fabricante de Cabos", "Setor_Atividade__c": "Cabos e Fios",
           "Aplicacoes__c": "Energia;Telecom;Cabo Automovel", "Familias_Interesse__c": "Polyprime;Sofiplus", "Solucoes_Eco__c": "Reciclado", "Condicoes_Pagamento__c": "60 Dias", "CreditLimit__c": 150000},
    "C2": {"Name": "AutoDelovi Demo d.o.o.", "currency": "RSD", "BillingStreet": "Ulica Demo 1", "BillingCity": "Kragujevac", "BillingPostalCode": "34000", "BillingCountry": "Sérvia",
           "Phone": "+381 000 000 001", "NIF__c": "DEMO-RS-0001", "Numero_Cliente_PHC__c": "DEMO-1002", "Tipo_Cliente__c": "Transformador", "Setor_Atividade__c": "Injecao e Extrusao",
           "Aplicacoes__c": "Automovel;Sob o Capo;Interior", "Familias_Interesse__c": "Sofiprime;Polyamis", "Solucoes_Eco__c": "Reciclado", "Condicoes_Pagamento__c": "60 Dias", "CreditLimit__c": 30000000},
    "C3": {"Name": "Atlas Calçado Demo SARL", "currency": "MAD", "BillingStreet": "Rue de la Démonstration 1", "BillingCity": "Tânger", "BillingPostalCode": "90000", "BillingCountry": "Marrocos",
           "Phone": "+212 000 000 001", "NIF__c": "DEMO-MA-0001", "Numero_Cliente_PHC__c": "DEMO-1003", "Tipo_Cliente__c": "Fabricante de Calcado", "Setor_Atividade__c": "Calcado",
           "Aplicacoes__c": "Bens de Consumo e Cuidados Pessoais", "Familias_Interesse__c": "Lacoflex;Polyprime", "Solucoes_Eco__c": "Reciclado;Biobased", "Condicoes_Pagamento__c": "30 Dias", "CreditLimit__c": 1500000},
}
CONTACTS = [
    ("C1", "Marta", "Diretora de Compras", "Compras"), ("C1", "Rui", "Engenheiro de Processo", "Engenharia"),
    ("C2", "Jelena", "Responsável de Compras", "Compras"), ("C2", "Nikola", "Engenheiro de Qualidade", "Qualidade"),
    ("C3", "Salma", "Diretora de Produção", "Produção"), ("C3", "Youssef", "Responsável de Compras", "Compras"),
]
CONTRACTS = {"K1": ("C1", "EUR"), "K2": ("C1", "USD"), "K3": ("C2", "RSD"), "K4": ("C3", "MAD")}
# key: client, currency, name, stage, close date, lines (product, kg), visit report fields
DEALS = {
    "D1": ("C1", "EUR", "Polyprime POWER - Fornecimento 2025", "Closed Won", "2025-03-18", [("POWER", 40000)], ("Sim", "Encomenda Confirmada", "Polyprime", "Agendar Nova Visita")),
    "D2": ("C1", "EUR", "Sofiplus HZ e Polyprime DATA - Cabos CPR", "Closed Won", "2026-02-10", [("HZ", 18000), ("PDATA", 10000)], ("Sim", "Encomenda Confirmada", "Sofiplus;Polyprime", "Agendar Nova Visita")),
    "D3": ("C1", "USD", "Sofiplus ONE - Exportação Solar", "Closed Won", "2026-06-22", [("ONESOL", 12000)], ("Sim", "Encomenda Confirmada", "Sofiplus", "Sem Seguimento")),
    "D4": ("C1", "EUR", "Sofiplus AT - Cabo Automóvel EV", "Proposal/Quote", "2026-12-15", [("AT", 15000)], ("Sim", "Alto", "Sofiplus", "Enviar Proposta")),
    "D5": ("C2", "RSD", "Sofiprime TEC - Peças Interiores 2025", "Closed Won", "2025-09-12", [("PPTEC", 30000)], ("Sim", "Encomenda Confirmada", "Sofiprime", "Agendar Nova Visita")),
    "D6": ("C2", "RSD", "Polyamis e R-Sofiprime - Sob o Capô", "Closed Won", "2026-04-08", [("PA", 12000), ("RPP", 20000)], ("Sim", "Encomenda Confirmada", "Polyamis;Sofiprime", "Agendar Nova Visita")),
    "D7": ("C2", "RSD", "R-Polyamis - Projeto 2027", "Negotiation", "2027-01-30", [("RPA", 10000)], ("Nao", "Medio", "Polyamis", "Enviar Ficha Tecnica")),
    "D8": ("C3", "MAD", "Lacoflex SBS e Polyprime FLEX - Solas 2026", "Closed Won", "2026-09-02", [("SBS", 25000), ("FLEX", 10000)], ("Sim", "Encomenda Confirmada", "Lacoflex;Polyprime", "Agendar Nova Visita")),
    "D9": ("C3", "MAD", "R-Lacoflex - Coleção 2026", "Closed Lost", "2025-11-20", [("RTPE", 15000)], ("Nao", "Baixo", "Lacoflex", "Sem Seguimento")),
    "D10": ("C3", "MAD", "BIO-Lacoflex - Coleção 2027", "Qualification", "2027-02-28", [("BIO", 8000)], ("Nao", "Medio", "Lacoflex", "Agendar Nova Visita")),
}
# key: client, contract, deal or None, date, status
ORDERS = {
    "O1": ("C1", "K1", "D1", "2025-03-25", "Delivered"),
    "O2": ("C1", "K1", "D2", "2026-02-16", "Delivered"),
    "O3": ("C1", "K2", "D3", "2026-06-29", "Shipped"),
    "O4": ("C1", "K1", None, "2026-10-20", "Draft"),
    "O5": ("C2", "K3", "D5", "2025-09-20", "Delivered"),
    "O6": ("C2", "K3", "D6", "2026-04-15", "Delivered"),
    "O7": ("C3", "K4", "D8", "2026-09-09", "Shipped"),
}
DRAFT_LINES = {"O4": [("T2T3", 8000)]}
# order: invoice number, issue date, payment days, status, amount paid as a share of the total
INVOICES = {
    "O1": ("FT DEMO-2025-001", "2025-03-31", 60, "Paga", 1.0),
    "O2": ("FT DEMO-2026-002", "2026-02-28", 60, "Parcialmente Paga", 0.5),
    "O3": ("FT DEMO-2026-003", "2026-07-02", 60, "Paga", 1.0),
    "O5": ("FT DEMO-2025-004", "2025-09-30", 60, "Paga", 1.0),
    "O6": ("FT DEMO-2026-005", "2026-04-30", 60, "Vencida", 0.0),
    "O7": ("FT DEMO-2026-006", "2026-09-15", 60, "Emitida", 0.0),
}


def build_excel(deal_name, lines, currency):
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = "Orçamento"
    ws.append(["ORÇAMENTO DE DEMONSTRAÇÃO - dados fictícios, preços ilustrativos e não oficiais"])
    ws.append(["Negócio", deal_name])
    ws.append([])
    ws.append(["Produto", "Quantidade (kg)", f"Preço ({currency}/kg)", f"Total ({currency})"])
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
for iso, rate in USD_RATES.items():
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
    {"Name": PRODUCTS[k][0], "ProductCode": f"DEMO-{k}", "Family": PRODUCTS[k][1], "Description": PRODUCTS[k][2] + DEMO_NOTE, "QuantityUnitOfMeasure": "kg",
     "IsActive": True, "External_ID__c": f"{TAG}-PROD-{k}"} for k in keys])))
book = insert("Pricebook2", [{"Name": "Cabopol Demo 2026 - Preços Ilustrativos (não oficiais)", "IsActive": True, "External_ID__c": f"{TAG}-PB",
                              "Description": "Preços fictícios por kg para demonstração. Não são preços Cabopol."}])[0]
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
     "External_ID__c": f"{TAG}-ACC-{k}", "analyticsdemo_batch_id__c": TAG, "Description": "Cliente fictício criado para a demonstração Cabopol.",
     **{f: v for f, v in CLIENTS[k].items() if f != "currency"}} for k in ckeys])))
contact_ids = insert("Contact", [
    {"AccountId": account_ids[c], "FirstName": first, "LastName": "Demo", "Title": title, "Department": dep, "CurrencyIsoCode": CLIENTS[c]["currency"],
     "Email": f"{first.lower()}.demo@example.com", "Phone": CLIENTS[c]["Phone"], "External_ID__c": f"{TAG}-CON-{first}"} for c, first, title, dep in CONTACTS])
first_contact = {c: contact_ids[[x[0] for x in CONTACTS].index(c)] for c in ckeys}

print("Contracts", flush=True)
kkeys = list(CONTRACTS)
contract_ids = dict(zip(kkeys, insert("Contract", [
    {"AccountId": account_ids[CONTRACTS[k][0]], "CurrencyIsoCode": CONTRACTS[k][1], "Status": "Draft", "StartDate": "2025-01-01", "ContractTerm": 36,
     "Description": "Contrato fictício de demonstração.", "SpecialTerms": "Termos ilustrativos, sem valor comercial.", "External_ID__c": f"{TAG}-CTR-{k}"} for k in kkeys])))

print("Deals", flush=True)
dkeys = list(DEALS)
deal_ids = dict(zip(dkeys, insert("Opportunity", [
    {"RecordTypeId": rt_opp, "AccountId": account_ids[DEALS[k][0]], "CurrencyIsoCode": DEALS[k][1], "Name": DEALS[k][2], "StageName": DEALS[k][3], "CloseDate": DEALS[k][4],
     "Pricebook2Id": book, "Decisor_Presente__c": DEALS[k][6][0], "Potencial_Venda__c": DEALS[k][6][1], "Familias_Discutidas__c": DEALS[k][6][2],
     "Seguimento_Recomendado__c": DEALS[k][6][3], "Description": "Negócio fictício de demonstração.", "External_ID__c": f"{TAG}-OPP-{k}"} for k in dkeys])))
insert("OpportunityLineItem", [
    {"OpportunityId": deal_ids[k], "PricebookEntryId": entry_ids[(p, DEALS[k][1])], "Quantity": kg, "UnitPrice": price(PRODUCTS[p][3], DEALS[k][1])}
    for k in dkeys for p, kg in DEALS[k][5]])

print("Quotes and Excel", flush=True)
quotes = {"D4": ("Cotação Sofiplus AT - Demo", "Presented", "2026-12-31", "C1"), "D7": ("Cotação R-Polyamis - Demo", "In Review", "2027-01-31", "C2")}
qkeys = list(quotes)
quote_ids = dict(zip(qkeys, insert("Quote", [
    {"OpportunityId": deal_ids[k], "QuoteAccountId": account_ids[quotes[k][3]], "Pricebook2Id": book, "Name": quotes[k][0], "Status": quotes[k][1], "ExpirationDate": quotes[k][2],
     "ContactId": first_contact[quotes[k][3]]} for k in qkeys])))
insert("QuoteLineItem", [
    {"QuoteId": quote_ids[k], "PricebookEntryId": entry_ids[(p, DEALS[k][1])], "Product2Id": product_ids[p], "Quantity": kg, "UnitPrice": price(PRODUCTS[p][3], DEALS[k][1])}
    for k in qkeys for p, kg in DEALS[k][5]])
excel = build_excel(DEALS["D4"][2], DEALS["D4"][5], DEALS["D4"][1])
excel_name = "Orcamento_Demo_Sofiplus_AT.xlsx"
with open(os.path.join(OUT_DIR, excel_name), "wb") as f:
    f.write(excel)
insert("ContentVersion", [{"Title": "Orçamento Demo Sofiplus AT", "PathOnClient": excel_name, "VersionData": base64.b64encode(excel).decode(), "FirstPublishLocationId": deal_ids["D4"]}])

print("Orders", flush=True)
okeys = list(ORDERS)
order_ids = dict(zip(okeys, insert("Order", [
    {"AccountId": account_ids[ORDERS[k][0]], "ContractId": contract_ids[ORDERS[k][1]], "OpportunityId": deal_ids[ORDERS[k][2]] if ORDERS[k][2] else None,
     "EffectiveDate": ORDERS[k][3], "Status": ORDERS[k][4], "Pricebook2Id": book, "CurrencyIsoCode": CONTRACTS[ORDERS[k][1]][1],
     "Description": "Encomenda fictícia de demonstração.", "External_ID__c": f"{TAG}-ORD-{k}"} for k in okeys])))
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
ikeys = list(INVOICES)
invoice_ids = dict(zip(ikeys, insert("Fatura__c", [
    {"Name": INVOICES[k][0], "Cliente__c": account_ids[ORDERS[k][0]], "Encomenda__c": order_ids[k], "Data_Emissao__c": INVOICES[k][1],
     "Data_Vencimento__c": days_after(INVOICES[k][1], INVOICES[k][2]), "Estado__c": INVOICES[k][3], "Valor__c": totals[k], "CurrencyIsoCode": CONTRACTS[ORDERS[k][1]][1]} for k in ikeys])))
entries, open_balance, n = [], {c: 0 for c in ckeys}, 0
for k in ikeys:
    number, issued, days, status, paid_share = INVOICES[k]
    client, currency = ORDERS[k][0], CONTRACTS[ORDERS[k][1]][1]
    settled = paid_share == 1.0
    n += 1
    entries.append({"Name": f"CC DEMO-{n:03d}", "Cliente__c": account_ids[client], "Fatura__c": invoice_ids[k], "Data_Documento__c": issued, "Data_Vencimento__c": days_after(issued, days),
                    "Tipo_Movimento__c": "Debito", "Estado__c": "Regularizado" if settled else "Em Aberto", "Valor__c": totals[k], "CurrencyIsoCode": currency})
    if paid_share > 0:
        n += 1
        entries.append({"Name": f"CC DEMO-{n:03d}", "Cliente__c": account_ids[client], "Fatura__c": invoice_ids[k], "Data_Documento__c": days_after(issued, days), "Data_Vencimento__c": days_after(issued, days),
                        "Tipo_Movimento__c": "Credito", "Estado__c": "Regularizado", "Valor__c": round(totals[k] * paid_share, 2), "CurrencyIsoCode": currency})
    open_balance[client] = round(open_balance[client] + totals[k] * (1 - paid_share), 2) if currency == CLIENTS[client]["currency"] else open_balance[client]
insert("Conta_Corrente__c", entries)
for c in ckeys:
    result = rest("PATCH", f"/sobjects/Account/{account_ids[c]}", {"Credit_Balance__c": open_balance[c]})
    if result:
        raise SystemExit(f"Balance update failed: {json.dumps(result)[:400]}")

print("Service and activities", flush=True)
insert("Case", [
    {"AccountId": account_ids["C1"], "ContactId": first_contact["C1"], "Subject": "Pedido de ficha técnica - Sofiplus HZ", "Status": "New", "Priority": "Medium", "Origin": "Phone", "Type": "Product Support",
     "BusinessHoursId": business_hours, "Description": "Caso fictício de demonstração.", "External_ID__c": f"{TAG}-CAS-1"},
    {"AccountId": account_ids["C2"], "ContactId": first_contact["C2"], "Subject": "Questão de qualidade - lote de Sofiprime TEC", "Status": "Working", "Priority": "High", "Origin": "Phone", "Type": "Product Support",
     "BusinessHoursId": business_hours, "Description": "Caso fictício de demonstração.", "External_ID__c": f"{TAG}-CAS-2"},
    {"AccountId": account_ids["C3"], "ContactId": first_contact["C3"], "Subject": "Pedido de ficha técnica - Lacoflex SBS", "Status": "Working", "Priority": "Medium", "Origin": "Phone", "Type": "Product Support",
     "BusinessHoursId": business_hours, "Description": "Caso fictício de demonstração.", "External_ID__c": f"{TAG}-CAS-3"},
])
insert("Task", [
    {"Subject": "Acompanhar cotação Sofiplus AT", "Status": "Not Started", "Priority": "High", "ActivityDate": "2026-11-12", "WhatId": deal_ids["D4"], "WhoId": first_contact["C1"], "External_ID__c": f"{TAG}-TSK-1"},
    {"Subject": "Rever orçamento em Excel", "Status": "In Progress", "Priority": "Normal", "ActivityDate": "2026-11-20", "WhatId": deal_ids["D4"], "WhoId": first_contact["C1"], "External_ID__c": f"{TAG}-TSK-2"},
    {"Subject": "Enviar ficha técnica de R-Polyamis", "Status": "Not Started", "Priority": "Normal", "ActivityDate": "2026-11-18", "WhatId": deal_ids["D7"], "WhoId": first_contact["C2"], "External_ID__c": f"{TAG}-TSK-3"},
    {"Subject": "Agendar reunião sobre BIO-Lacoflex", "Status": "Not Started", "Priority": "Normal", "ActivityDate": "2026-11-25", "WhatId": deal_ids["D10"], "WhoId": first_contact["C3"], "External_ID__c": f"{TAG}-TSK-4"},
])

save_manifest()
print("\nLoaded", len(created), "records. Manifest:", MANIFEST)
print("Accounts:", account_ids)
print("Order totals:", totals)
print("Open balances:", open_balance)
