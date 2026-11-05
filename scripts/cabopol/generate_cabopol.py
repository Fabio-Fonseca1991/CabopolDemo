"""Generate the Cabopol metadata into cabopol-app. Run from the project root. Touches no org."""
import os
import re
from xml.sax.saxutils import escape

SRC = os.path.join("force-app", "main", "default")
OUT = os.path.join("cabopol-app", "main", "default")
NS = 'xmlns="http://soap.sforce.com/2006/04/metadata"'
HEAD = '<?xml version="1.0" encoding="UTF-8"?>\n'


def esc(text):
    return escape(str(text), {'"': "&quot;", "'": "&apos;"})


def write(rel, body):
    path = os.path.join(OUT, *rel.split("/"))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(body)


# ---------------------------------------------------------------- Picklist vocabularies (from cabopol.com)
FAMILIES = [("Lacoflex", "Lacoflex"), ("Sofiplus", "Sofiplus"), ("Sofiprime", "Sofiprime"), ("Polyprime", "Polyprime"), ("Polyamis", "Polyamis")]
SECTORS = [("Cabos e Fios", "Cabos e Fios"), ("Injecao e Extrusao", "Injeção e Extrusão"), ("Calcado", "Calçado")]
APPLICATIONS = [
    ("Automovel", "Automóvel"), ("Bens de Consumo e Cuidados Pessoais", "Bens de Consumo & Cuidados Pessoais"),
    ("Brinquedos Desporto e Ferramentas", "Brinquedos, Desporto & Ferramentas"), ("Cabo Automovel", "Cabo Automóvel"),
    ("Construcao", "Construção"), ("Cuidados Pessoais e Medico", "Cuidados Pessoais & Médico"),
    ("Eletrico e Eletronica", "Elétrico & Eletrónica"), ("Eletrodomesticos e Utensilios de Cozinha", "Eletrodomésticos & Utensílios de Cozinha"),
    ("Energia", "Energia"), ("Exterior", "Exterior"), ("Industria", "Indústria"), ("Interior", "Interior"),
    ("Sob o Capo", "Sob o Capô"), ("Telecom", "Telecom"),
]
ECO = [("Reciclado", "Reciclado"), ("Biobased", "Biobased")]
CUSTOMER_TYPES = [
    ("Fabricante de Cabos", "Fabricante de Cabos"), ("Transformador", "Transformador"),
    ("Fabricante de Calcado", "Fabricante de Calçado"), ("Distribuidor", "Distribuidor"), ("Outro", "Outro"),
]
PAYMENT_TERMS = [("Pronto Pagamento", "Pronto Pagamento"), ("30 Dias", "30 Dias"), ("60 Dias", "60 Dias"), ("90 Dias", "90 Dias")]
YES_NO = [("Sim", "Sim"), ("Nao", "Não")]
POTENTIAL = [("Baixo", "Baixo"), ("Medio", "Médio"), ("Alto", "Alto"), ("Encomenda Confirmada", "Encomenda Confirmada")]
FOLLOW_UP = [("Agendar Nova Visita", "Agendar Nova Visita"), ("Enviar Proposta", "Enviar Proposta"),
             ("Enviar Ficha Tecnica", "Enviar Ficha Técnica"), ("Sem Seguimento", "Sem Seguimento")]
INVOICE_STATUS = [("Emitida", "Emitida"), ("Parcialmente Paga", "Parcialmente Paga"), ("Paga", "Paga"), ("Vencida", "Vencida"), ("Anulada", "Anulada")]
ENTRY_TYPE = [("Debito", "Débito"), ("Credito", "Crédito")]
ENTRY_STATUS = [("Em Aberto", "Em Aberto"), ("Regularizado", "Regularizado")]


# ---------------------------------------------------------------- Fields
def field(obj, name, label, ftype, desc, help_text, extra=""):
    required_tag = "" if ftype in ("Checkbox",) or "<required>" in extra else "    <required>false</required>\n"
    body = (f"{HEAD}<CustomField {NS}>\n    <fullName>{name}</fullName>\n    <description>{esc(desc)}</description>\n"
            f"    <inlineHelpText>{esc(help_text)}</inlineHelpText>\n    <label>{esc(label)}</label>\n{extra}{required_tag}"
            f"    <type>{ftype}</type>\n</CustomField>\n")
    write(f"objects/{obj}/fields/{name}.field-meta.xml", body)


def value_set(values):
    items = "".join(f"            <value>\n                <fullName>{esc(a)}</fullName>\n                <default>false</default>\n"
                    f"                <label>{esc(l)}</label>\n            </value>\n" for a, l in values)
    return ("    <valueSet>\n        <restricted>true</restricted>\n        <valueSetDefinition>\n            <sorted>false</sorted>\n"
            f"{items}        </valueSetDefinition>\n    </valueSet>\n")


def picklist(obj, name, label, values, desc, help_text):
    field(obj, name, label, "Picklist", desc, help_text, value_set(values))


def multi(obj, name, label, values, desc, help_text, lines=5):
    field(obj, name, label, "MultiselectPicklist", desc, help_text, f"{value_set(values)}    <visibleLines>{lines}</visibleLines>\n")


def text(obj, name, label, length, desc, help_text):
    field(obj, name, label, "Text", desc, help_text, f"    <length>{length}</length>\n    <unique>false</unique>\n    <externalId>false</externalId>\n")


def date(obj, name, label, desc, help_text):
    field(obj, name, label, "Date", desc, help_text)


def money(obj, name, label, desc, help_text):
    field(obj, name, label, "Currency", desc, help_text, "    <precision>16</precision>\n    <scale>2</scale>\n")


def lookup(obj, name, label, target, rel_label, rel_name, desc, help_text, required=False):
    constraint = "Restrict" if required else "SetNull"
    extra = (f"    <deleteConstraint>{constraint}</deleteConstraint>\n    <referenceTo>{target}</referenceTo>\n"
             f"    <relationshipLabel>{esc(rel_label)}</relationshipLabel>\n    <relationshipName>{rel_name}</relationshipName>\n"
             f"    <required>{'true' if required else 'false'}</required>\n")
    field(obj, name, label, "Lookup", desc, help_text, extra)


text("Account", "NIF__c", "NIF", 20, "Tax number shown in the customer identification section of the Cabopol demo.", "Número de identificação fiscal do cliente. Na demonstração use apenas valores fictícios.")
picklist("Account", "Tipo_Cliente__c", "Tipo de Cliente", CUSTOMER_TYPES, "Customer role in the polymer value chain; illustrative values to confirm with Cabopol.", "Papel do cliente na cadeia de valor: fabricante de cabos, transformador, distribuidor, etc.")
picklist("Account", "Setor_Atividade__c", "Setor de Atividade", SECTORS, "Top-level sectors published on the Cabopol website.", "Setor principal em que o cliente utiliza compostos poliméricos.")
multi("Account", "Aplicacoes__c", "Aplicações", APPLICATIONS, "Application areas taken from the Cabopol website application filter.", "Selecione todas as aplicações relevantes para este cliente.", 6)
multi("Account", "Familias_Interesse__c", "Famílias de Interesse", FAMILIES, "Cabopol product families the customer is interested in.", "Famílias de compostos Cabopol de interesse para este cliente.")
multi("Account", "Solucoes_Eco__c", "Soluções Eco", ECO, "Sustainable compound lines published by Cabopol that interest the customer.", "Indique se o cliente procura compostos reciclados ou biobased.", 3)
picklist("Account", "Condicoes_Pagamento__c", "Condições de Pagamento", PAYMENT_TERMS, "Agreed payment terms, shown in the Financeiro area of the demo.", "Condições de pagamento acordadas com o cliente.")
field("Account", "RGPD_Consentimento__c", "RGPD", "Checkbox", "Records that the personal data collection declaration was obtained.", "Marque quando a declaração de recolha de dados pessoais tiver sido obtida.", "    <defaultValue>false</defaultValue>\n")
date("Account", "RGPD_Data__c", "Data RGPD", "Date the personal data collection declaration was obtained.", "Data em que a declaração de recolha de dados pessoais foi obtida.")
text("Account", "Numero_Cliente_PHC__c", "N.º Cliente PHC", 20, "Illustrative ERP reference only. There is no PHC integration in this demo.", "Referência ilustrativa do cliente no ERP. Não existe integração com o PHC nesta demonstração.")

picklist("Opportunity", "Decisor_Presente__c", "Decisor Presente?", YES_NO, "Visit report: whether the decision maker attended.", "Indique se o decisor esteve presente na visita.")
picklist("Opportunity", "Potencial_Venda__c", "Potencial de Venda", POTENTIAL, "Visit report: sales potential assessed by the commercial team.", "Avaliação do potencial de venda após a visita.")
multi("Opportunity", "Familias_Discutidas__c", "Famílias Discutidas", FAMILIES, "Visit report: Cabopol product families discussed.", "Famílias de compostos abordadas com o cliente.")
picklist("Opportunity", "Seguimento_Recomendado__c", "Seguimento Recomendado", FOLLOW_UP, "Visit report: recommended next action.", "Próxima ação recomendada após a visita.")


# ---------------------------------------------------------------- Finance objects
def custom_object(api, label, plural, name_label, desc, gender):
    write(f"objects/{api}/{api}.object-meta.xml",
          f"{HEAD}<CustomObject {NS}>\n    <deploymentStatus>Deployed</deploymentStatus>\n    <description>{esc(desc)}</description>\n"
          f"    <enableActivities>true</enableActivities>\n    <enableHistory>true</enableHistory>\n    <enableReports>true</enableReports>\n    <enableSearch>true</enableSearch>\n"
          f"    <label>{esc(label)}</label>\n    <nameField>\n        <label>{esc(name_label)}</label>\n        <type>Text</type>\n    </nameField>\n"
          f"    <pluralLabel>{esc(plural)}</pluralLabel>\n    <sharingModel>ReadWrite</sharingModel>\n    <visibility>Public</visibility>\n</CustomObject>\n")


custom_object("Fatura__c", "Fatura", "Faturas", "Número da Fatura",
              "The Fatura object holds fictitious invoices for the Cabopol demo, as a child of the customer and optionally of an order. It captures issue date, due date, status and value in the record currency. Commonly used for the customer finance view; it does not reflect real billing.", "Feminine")
lookup("Fatura__c", "Cliente__c", "Cliente", "Account", "Faturas", "Faturas", "Customer this fictitious invoice belongs to.", "Cliente a que esta fatura pertence.", required=True)
lookup("Fatura__c", "Encomenda__c", "Encomenda", "Order", "Faturas", "Faturas", "Optional source order for this fictitious invoice.", "Encomenda que originou esta fatura, se aplicável.")
date("Fatura__c", "Data_Emissao__c", "Data de Emissão", "Invoice issue date.", "Data de emissão da fatura.")
date("Fatura__c", "Data_Vencimento__c", "Data de Vencimento", "Invoice due date.", "Data limite de pagamento da fatura.")
picklist("Fatura__c", "Estado__c", "Estado", INVOICE_STATUS, "Illustrative invoice status.", "Estado atual da fatura.")
money("Fatura__c", "Valor__c", "Valor", "Invoice value in the record currency.", "Valor da fatura na moeda do registo.")

custom_object("Conta_Corrente__c", "Conta Corrente", "Contas Correntes", "Documento",
              "The Conta Corrente object holds fictitious statement entries for the Cabopol demo, as a child of the customer. It captures document date, due date, debit or credit type, status and value. Commonly used for the customer finance view; no balance is calculated.", "Feminine")
lookup("Conta_Corrente__c", "Cliente__c", "Cliente", "Account", "Contas Correntes", "Contas_Correntes", "Customer this fictitious statement entry belongs to.", "Cliente a que este movimento pertence.", required=True)
lookup("Conta_Corrente__c", "Fatura__c", "Fatura", "Fatura__c", "Movimentos", "Movimentos", "Optional invoice related to this entry.", "Fatura relacionada com este movimento, se aplicável.")
date("Conta_Corrente__c", "Data_Documento__c", "Data do Documento", "Entry document date.", "Data do documento.")
date("Conta_Corrente__c", "Data_Vencimento__c", "Data de Vencimento", "Entry due date.", "Data de vencimento do movimento.")
picklist("Conta_Corrente__c", "Tipo_Movimento__c", "Tipo de Movimento", ENTRY_TYPE, "Whether the entry is a debit or a credit.", "Indique se o movimento é um débito ou um crédito.")
picklist("Conta_Corrente__c", "Estado__c", "Estado", ENTRY_STATUS, "Whether the entry is open or settled.", "Estado de regularização do movimento.")
money("Conta_Corrente__c", "Valor__c", "Valor", "Entry value in the record currency.", "Valor do movimento na moeda do registo.")

for api, motif in [("Fatura__c", "Custom18: Form"), ("Conta_Corrente__c", "Custom16: Bank")]:
    write(f"tabs/{api}.tab-meta.xml", f"{HEAD}<CustomTab {NS}>\n    <customObject>true</customObject>\n    <motif>{motif}</motif>\n</CustomTab>\n")


# ---------------------------------------------------------------- Record types (copy an existing type, add new picklists)
def rt_values(picklist_name, values):
    items = "".join(f"        <values>\n            <fullName>{esc(a)}</fullName>\n            <default>false</default>\n        </values>\n" for a, _ in values)
    return f"    <picklistValues>\n        <picklist>{picklist_name}</picklist>\n{items}    </picklistValues>\n"


def record_type(obj, source, name, label, desc, picklists):
    text_src = open(os.path.join(SRC, "objects", obj, "recordTypes", f"{source}.recordType-meta.xml"), encoding="utf-8").read()
    text_src = re.sub(r"<fullName>[^<]*</fullName>", f"<fullName>{name}</fullName>", text_src, count=1)
    text_src = re.sub(r"<label>[^<]*</label>", f"<label>{esc(label)}</label>", text_src, count=1)
    text_src = re.sub(r"<description>[^<]*</description>\s*", "", text_src, count=1)
    text_src = text_src.replace("<label>", f"<description>{esc(desc)}</description>\n    <label>", 1)
    added = "".join(rt_values(p, v) for p, v in picklists)
    text_src = text_src.replace("</RecordType>", added + "</RecordType>")
    write(f"objects/{obj}/recordTypes/{name}.recordType-meta.xml", text_src)


record_type("Account", "Business_Account", "Cliente_Cabopol", "Cliente Cabopol", "Industrial B2B customer in the Cabopol demo.",
            [("Tipo_Cliente__c", CUSTOMER_TYPES), ("Setor_Atividade__c", SECTORS), ("Aplicacoes__c", APPLICATIONS),
             ("Familias_Interesse__c", FAMILIES), ("Solucoes_Eco__c", ECO), ("Condicoes_Pagamento__c", PAYMENT_TERMS)])
record_type("Opportunity", "SimpleOpportunity", "Negocio_Cabopol", "Negócio Cabopol", "Commercial deal in the Cabopol demo, using the existing sales stages.",
            [("Decisor_Presente__c", YES_NO), ("Potencial_Venda__c", POTENTIAL), ("Familias_Discutidas__c", FAMILIES), ("Seguimento_Recomendado__c", FOLLOW_UP)])

write("pathAssistants/Negocio_Cabopol.pathAssistant-meta.xml",
      f"{HEAD}<PathAssistant {NS}>\n    <active>true</active>\n    <entityName>Opportunity</entityName>\n    <fieldName>StageName</fieldName>\n"
      f"    <masterLabel>Negócio Cabopol</masterLabel>\n    <recordTypeName>Negocio_Cabopol</recordTypeName>\n</PathAssistant>\n")


# ---------------------------------------------------------------- Page layouts (New and Edit forms)
def copied_related_lists(sources):
    """Related lists on a layout control which single related lists a page can show, so copy them from existing layouts."""
    blocks = ""
    for source, names in sources:
        src_text = open(os.path.join(SRC, "layouts", f"{source}.layout-meta.xml"), encoding="utf-8").read()
        for name in names:
            match = re.search(rf"<relatedLists>(?:(?!</relatedLists>).)*?<relatedList>{name}</relatedList>\s*</relatedLists>", src_text, re.S)
            if not match:
                raise SystemExit(f"{name} not found in {source}")
            blocks += "    " + match.group(0).strip() + "\n"
    return blocks


def layout(file_name, sections, related=()):
    parts = []
    for label, columns in sections:
        cols = ""
        for column in columns:
            items = "".join(f"            <layoutItems>\n                <behavior>{b}</behavior>\n                <field>{f}</field>\n            </layoutItems>\n" for f, b in column)
            cols += f"        <layoutColumns>\n{items}        </layoutColumns>\n" if items else "        <layoutColumns/>\n"
        parts.append(f"    <layoutSections>\n        <customLabel>true</customLabel>\n        <detailHeading>true</detailHeading>\n        <editHeading>true</editHeading>\n"
                     f"        <label>{esc(label)}</label>\n{cols}        <style>TwoColumnsTopToBottom</style>\n    </layoutSections>\n")
    write(f"layouts/{file_name}.layout-meta.xml",
          f"{HEAD}<Layout {NS}>\n{''.join(parts)}{copied_related_lists(related)}    <showEmailCheckbox>false</showEmailCheckbox>\n    <showHighlightsPanel>false</showHighlightsPanel>\n"
          f"    <showInteractionLogPanel>false</showInteractionLogPanel>\n    <showRunAssignmentRulesCheckbox>false</showRunAssignmentRulesCheckbox>\n"
          f"    <showSubmitAndAttachButton>false</showSubmitAndAttachButton>\n</Layout>\n")


E, R = "Edit", "Required"
layout("Account-Cliente Cabopol", [
    ("Informações da Conta", [[("Name", R), ("NIF__c", E), ("Phone", E), ("Website", E)], [("OwnerId", E), ("Tipo_Cliente__c", E), ("ParentId", E)]]),
    ("Perfil Industrial", [[("Setor_Atividade__c", E), ("Aplicacoes__c", E)], [("Familias_Interesse__c", E), ("Solucoes_Eco__c", E)]]),
    ("Pagamento", [[("Condicoes_Pagamento__c", E), ("CreditLimit__c", E)], [("Credit_Balance__c", E)]]),
    ("Morada", [[("BillingAddress", E)], [("ShippingAddress", E)]]),
    ("Declaração para Recolha de Dados Pessoais", [[("RGPD_Consentimento__c", E)], [("RGPD_Data__c", E)]]),
    ("Referência ERP", [[("Numero_Cliente_PHC__c", E)], []]),
], related=[("Account-SDO - Account", ["RelatedCaseList", "RelatedFileList"])])
layout("Opportunity-Negocio Cabopol", [
    ("Informações do Negócio", [[("Name", R), ("AccountId", E), ("OwnerId", E), ("Description", E)], [("CloseDate", R), ("StageName", R), ("Probability", R), ("Amount", E), ("NextStep", E)]]),
    ("Relatório de Visita", [[("Decisor_Presente__c", E), ("Potencial_Venda__c", E)], [("Familias_Discutidas__c", E), ("Seguimento_Recomendado__c", E)]]),
], related=[("Opportunity-SDO - Opportunity", ["RelatedLineItemList", "RelatedFileList"]), ("Opportunity-Opportunity Layout", ["RelatedOpportunityHistoryList"])])
layout("Fatura__c-Fatura Layout", [
    ("Informações da Fatura", [[("Name", R), ("Cliente__c", R), ("Encomenda__c", E)], [("Data_Emissao__c", E), ("Data_Vencimento__c", E), ("Estado__c", E), ("Valor__c", E)]]),
], related=[("Opportunity-SDO - Opportunity", ["RelatedFileList"])])
layout("Conta_Corrente__c-Conta Corrente Layout", [
    ("Informações do Movimento", [[("Name", R), ("Cliente__c", R), ("Fatura__c", E)], [("Data_Documento__c", E), ("Data_Vencimento__c", E), ("Tipo_Movimento__c", E), ("Estado__c", E), ("Valor__c", E)]]),
], related=[("Opportunity-SDO - Opportunity", ["RelatedFileList"])])
write("profiles/Admin.profile-meta.xml",
      f"{HEAD}<Profile {NS}>\n    <custom>false</custom>\n"
      "    <layoutAssignments>\n        <layout>Account-Cliente Cabopol</layout>\n        <recordType>Account.Cliente_Cabopol</recordType>\n    </layoutAssignments>\n"
      "    <layoutAssignments>\n        <layout>Opportunity-Negocio Cabopol</layout>\n        <recordType>Opportunity.Negocio_Cabopol</recordType>\n    </layoutAssignments>\n"
      "</Profile>\n")


# ---------------------------------------------------------------- Lightning pages
class Page:
    def __init__(self, name, label, sobject):
        self.name, self.label, self.sobject = name, label, sobject
        self.regions = []
        self.n = 0

    def uid(self, prefix):
        self.n += 1
        return f"{prefix}_{self.n}"

    def region(self, name, items, rtype="Facet"):
        body = "".join(f"        <itemInstances>\n{i}        </itemInstances>\n" for i in items)
        self.regions.append(f"    <flexiPageRegions>\n{body}        <name>{name}</name>\n        <type>{rtype}</type>\n    </flexiPageRegions>\n")
        return name

    def comp(self, component, props=None, ident=None):
        out = "            <componentInstance>\n"
        for key, value in (props or {}).items():
            out += f"                <componentInstanceProperties>\n                    <name>{key}</name>\n"
            if isinstance(value, list):
                out += "                    <valueList>\n" + "".join(f"                        <valueListItems>\n                            <value>{esc(v)}</value>\n                        </valueListItems>\n" for v in value) + "                    </valueList>\n"
            else:
                out += f"                    <value>{esc(value)}</value>\n"
            out += "                </componentInstanceProperties>\n"
        ident = ident or self.uid(component.replace(":", "_"))
        return out + f"                <componentName>{component}</componentName>\n                <identifier>{ident}</identifier>\n            </componentInstance>\n"

    def field_item(self, api, readonly=False):
        ident = self.uid(f"Record{re.sub(r'[^A-Za-z0-9]', '', api)}")
        behavior = "readonly" if readonly else "none"
        return (f"            <fieldInstance>\n                <fieldInstanceProperties>\n                    <name>uiBehavior</name>\n                    <value>{behavior}</value>\n"
                f"                </fieldInstanceProperties>\n                <fieldItem>Record.{api}</fieldItem>\n                <identifier>{ident}</identifier>\n            </fieldInstance>\n")

    def section(self, label, left, right=(), readonly=()):
        columns = []
        for fields in (left, right):
            facet = self.uid("Facet-col")
            if fields:
                self.region(facet, [self.field_item(f, f in readonly) for f in fields])
            else:
                self.regions.append(f"    <flexiPageRegions>\n        <name>{facet}</name>\n        <type>Facet</type>\n    </flexiPageRegions>\n")
            columns.append(self.comp("flexipage:column", {"body": facet}))
        cols = self.region(self.uid("Facet-cols"), columns)
        return self.comp("flexipage:fieldSection", {"columns": cols, "horizontalAlignment": "false", "label": label})

    def dyn_list(self, rel, parent, label, aliases, rows=5):
        return self.comp("lst:dynamicRelatedList", {
            "actionNames": ["New"], "maxRecordsToDisplay": str(rows), "parentFieldApiName": parent,
            "relatedListApiName": rel, "relatedListDisplayType": "ADVGRID", "relatedListFieldAliases": aliases,
            "relatedListLabel": label, "showActionBar": "true", "sortFieldAlias": "__DEFAULT__", "sortFieldOrder": "Default"})

    def single_list(self, rel, parent, rows=5):
        return self.comp("force:relatedListSingleContainer", {
            "parentFieldApiName": parent, "relatedListApiName": rel, "relatedListComponentOverride": "NONE",
            "rowsToDisplay": str(rows), "showActionBar": "true"})

    def rich(self, html):
        return self.comp("flexipage:richText", {"decorate": "true", "richTextValue": html})

    def tabs(self, region_name, region_type, tabs):
        tab_items = []
        for i, (title, content) in enumerate(tabs):
            body = self.region(self.uid("Facet-tab"), content)
            props = {"active": "true"} if i == 0 else {}
            props.update({"body": body, "title": title})
            tab_items.append(self.comp("flexipage:tab", props))
        facet = self.region(self.uid("Facet-tabs"), tab_items)
        return self.comp("flexipage:tabset", {"tabs": facet})

    def header(self, primary, secondary, actions):
        p = self.region("Facet-PrimaryFields", [self.field_item(primary)])
        s = self.region("Facet-SecondaryFields", [self.field_item(f) for f in secondary])
        self.region("header", [self.comp("record_flexipage:dynamicHighlights", {
            "actionNames": actions, "numVisibleActions": "3", "primaryField": p, "secondaryFields": s}, "record_flexipage_dynamicHighlights")], "Region")

    def save(self):
        write(f"flexipages/{self.name}.flexipage-meta.xml",
              f"{HEAD}<FlexiPage {NS}>\n{''.join(self.regions)}    <masterLabel>{esc(self.label)}</masterLabel>\n    <sobjectType>{self.sobject}</sobjectType>\n"
              "    <template>\n        <name>flexipage:recordHomeTemplateDesktop</name>\n    </template>\n    <type>RecordPage</type>\n</FlexiPage>\n")


ACTIVITY = "runtime_sales_activities:activityPanel"
FEED = "forceChatter:recordFeedContainer"
SYSTEM = ["CreatedById", "LastModifiedById"]
ORDER_COLS = ["ORDERS.ORDER_NUMBER", "ORDERS.STATUS", "ORDERS.EFFECTIVE_DATE", "ORDERS.TOTAL_AMOUNT"]
OPP_COLS = ["OPPORTUNITY.NAME", "OPPORTUNITY.STAGE_NAME", "OPPORTUNITY.AMOUNT", "OPPORTUNITY.CLOSE_DATE"]
CONTACT_COLS = ["FULL_NAME", "CONTACT.TITLE", "CONTACT.EMAIL", "CONTACT.PHONE1"]
QUOTE_COLS = ["QUOTE.QUOTENUMBER", "QUOTE.NAME", "QUOTE.EXPIRATIONDATE", "QUOTE.TOTALPRICE"]
CONTRACT_COLS = ["CONTRACT.CONTRACT_NUMBER", "CONTRACT.START_DATE", "CONTRACT.END_DATE", "CONTRACT.STATUS"]
FATURA_COLS = ["NAME", "Data_Emissao__c", "Data_Vencimento__c", "Estado__c", "Valor__c", "CURRENCY_ISO_CODE"]
CC_COLS = ["NAME", "Data_Documento__c", "Data_Vencimento__c", "Tipo_Movimento__c", "Valor__c", "CURRENCY_ISO_CODE"]
DEMO_BANNER = "<p><b>Dados fictícios de demonstração.</b> Sem integração com o PHC e sem valor contabilístico.</p>"

# Reports shown as charts on the Account page. Amounts convert to EUR at the demo rates, so the titles say so.
def report_chart_xml(chart_type, grouping, column, aggregate, title):
    aggregate_xml = f"            <aggregate>{aggregate}</aggregate>\n" if aggregate else ""
    return ("    <chart>\n        <backgroundColor1>#FFFFFF</backgroundColor1>\n        <backgroundColor2>#FFFFFF</backgroundColor2>\n        <backgroundFadeDir>Diagonal</backgroundFadeDir>\n"
            f"        <chartSummaries>\n{aggregate_xml}            <axisBinding>y</axisBinding>\n            <column>{column}</column>\n        </chartSummaries>\n"
            f"        <chartType>{chart_type}</chartType>\n        <enableHoverLabels>true</enableHoverLabels>\n        <expandOthers>true</expandOthers>\n        <groupingColumn>{grouping}</groupingColumn>\n"
            "        <location>CHART_TOP</location>\n        <showAxisLabels>true</showAxisLabels>\n        <showPercentage>false</showPercentage>\n        <showTotal>false</showTotal>\n        <showValues>true</showValues>\n"
            "        <size>Medium</size>\n        <summaryAxisRange>Auto</summaryAxisRange>\n        <textColor>#000000</textColor>\n        <textSize>12</textSize>\n"
            f"        <title>{esc(title)}</title>\n        <titleColor>#000000</titleColor>\n        <titleSize>14</titleSize>\n    </chart>\n")


def report(name, label, description, report_type, columns, group_xml, chart_xml, time_xml, filter_xml="", aggregates_xml="", params_xml="", scoped=True):
    cols = "".join(
        f"    <columns>\n{'        <aggregateTypes>Sum</aggregateTypes>' + chr(10) if summed else ''}        <field>{field_name}</field>\n    </columns>\n" for field_name, summed in columns)
    write(f"reports/Cabopol_Demo/{name}.report-meta.xml",
          f"{HEAD}<Report {NS}>\n{aggregates_xml}{chart_xml}{cols}    <currency>EUR</currency>\n    <description>{esc(description)}</description>\n{filter_xml}    <format>Summary</format>\n{group_xml}"
          f"    <name>{esc(label)}</name>\n{params_xml}    <reportType>{report_type}</reportType>\n{'    <scope>organization</scope>' + chr(10) if scoped else ''}    <showDetails>true</showDetails>\n    <showGrandTotal>true</showGrandTotal>\n"
          f"    <showSubTotals>true</showSubTotals>\n{time_xml}</Report>\n")


def group_by(field_name, granularity="Day", sort_by=None, order="Desc"):
    if sort_by:
        return (f"    <groupingsDown>\n        <aggregateType>Sum</aggregateType>\n        <dateGranularity>Day</dateGranularity>\n        <field>{field_name}</field>\n        <sortByName>{sort_by}</sortByName>\n"
                f"        <sortOrder>{order}</sortOrder>\n        <sortType>Aggregate</sortType>\n    </groupingsDown>\n")
    return f"    <groupingsDown>\n        <dateGranularity>{granularity}</dateGranularity>\n        <field>{field_name}</field>\n        <sortOrder>{order}</sortOrder>\n    </groupingsDown>\n"


def time_filter(column, start=None, end=None):
    dates = f"        <endDate>{end}</endDate>\n" if end else ""
    interval = f"        <interval>INTERVAL_CUSTOM</interval>\n"
    begin = f"        <startDate>{start}</startDate>\n" if start else ""
    return f"    <timeFrameFilter>\n        <dateColumn>{column}</dateColumn>\n{dates}{interval}{begin}    </timeFrameFilter>\n"


def criteria(column, operator, value):
    return f"    <filter>\n        <criteriaItems>\n            <column>{column}</column>\n            <columnToColumn>false</columnToColumn>\n            <isUnlocked>true</isUnlocked>\n            <operator>{operator}</operator>\n            <value>{esc(value)}</value>\n        </criteriaItems>\n    </filter>\n"


def opp_params(state):
    return f"    <params>\n        <name>open</name>\n        <value>{state}</value>\n    </params>\n"


write("reports/Cabopol_Demo.reportFolder-meta.xml",
      f"{HEAD}<ReportFolder {NS}>\n    <folderShares>\n        <accessLevel>View</accessLevel>\n        <sharedTo>AllInternalUsers</sharedTo>\n        <sharedToType>Group</sharedToType>\n    </folderShares>\n    <name>Cabopol Demo</name>\n</ReportFolder>\n")
report("Cabopol_Taxa_Sucesso", "Cabopol - Taxa de Sucesso", "Won deals as a share of closed deals per year, current and 2 previous years. Shown on the Account page filtered by the open client.", "Opportunity",
       [("OPPORTUNITY_NAME", False), ("ACCOUNT_NAME", False), ("STAGE_NAME", False), ("AMOUNT.CONVERT", True), ("WON", False), ("CLOSED", False)],
       group_by("CLOSE_DATE", "Year"), report_chart_xml("HorizontalBar", "CLOSE_DATE", "FORMULA1", None, "Taxa de sucesso: últimos 3 anos"),
       time_filter("CLOSE_DATE", "2024-01-01", "2026-12-31"),
       aggregates_xml="    <aggregates>\n        <calculatedFormula>WON:SUM / CLOSED:SUM</calculatedFormula>\n        <datatype>percent</datatype>\n        <developerName>FORMULA1</developerName>\n        <isActive>true</isActive>\n"
                      "        <isCrossBlock>false</isCrossBlock>\n        <masterLabel>Taxa de Sucesso</masterLabel>\n        <scale>0</scale>\n    </aggregates>\n", params_xml=opp_params("closed"))
report("Cabopol_Faturacao_Ano", "Cabopol - Faturação por Ano", "Fictitious invoices per year, excluding cancelled ones, converted to EUR at the demo rates. Shown on the Account page filtered by the open client.", "CustomEntity$Fatura__c@Fatura__c.Cliente__c",
       [("CUST_NAME", False), ("FK_NAME", False), ("Fatura__c.Estado__c", False), ("Fatura__c.Valor__c.CONVERT", True)],
       group_by("Fatura__c.Data_Emissao__c", "Year", order="Asc"), report_chart_xml("VerticalColumn", "Fatura__c.Data_Emissao__c", "Fatura__c.Valor__c.CONVERT", "Sum", "Faturação por ano (EUR, convertido)"),
       time_filter("Fatura__c.Data_Emissao__c"), filter_xml=criteria("Fatura__c.Estado__c", "notEqual", "Anulada"))
report("Cabopol_Vendas_Produto", "Cabopol - Vendas por Produto", "Order product value by product for orders that are not in draft, converted to EUR at the demo rates. Shown on the Account page filtered by the open client.", "OrderItemList",
       [("ACCOUNT_NAME", False), ("ORDER_STATUS", False), ("ORDER_ITEM_QUANTITY", True), ("ORDER_ITEM_TOTALPRICE.CONVERT", True)],
       group_by("ORDER_ITEM_NAME", sort_by="ORDER_ITEM_TOTALPRICE.CONVERT"), report_chart_xml("HorizontalBar", "ORDER_ITEM_NAME", "ORDER_ITEM_TOTALPRICE.CONVERT", "Sum", "Vendas por produto (EUR, convertido)"),
       time_filter("ORDER_EFFECTIVE_DATE"), filter_xml=criteria("ORDER_STATUS", "notEqual", "Draft"), scoped=False)
report("Cabopol_Pipeline_Fase", "Cabopol - Negócios por Fase", "Open deal value by stage, converted to EUR at the demo rates. Shown on the Account page filtered by the open client.", "Opportunity",
       [("OPPORTUNITY_NAME", False), ("ACCOUNT_NAME", False), ("CLOSE_DATE", False), ("AMOUNT.CONVERT", True)],
       group_by("STAGE_NAME", order="Asc"), report_chart_xml("HorizontalBar", "STAGE_NAME", "AMOUNT.CONVERT", "Sum", "Negócios em aberto (EUR, convertido)"),
       time_filter("CLOSE_DATE"), params_xml=opp_params("open"))


def report_charts(page, items):
    return [page.comp("flexipage:reportChart", {"cacheAge": "60", "reportFilter": column, "reportName": name, "showRefreshButton": "true"}) for name, column in items]


# Account
p = Page("Cabopol_Account_360", "Cabopol - Cliente 360", "Account")
p.header("Name", ["OwnerId", "Tipo_Cliente__c", "Setor_Atividade__c", "Phone"], ["Edit", "Global.NewContact", "Global.NewOpportunity", "Global.NewTask", "ChangeOwnerOne"])
main = p.tabs("main", "Region", [
    ("Visão 360.º", [p.comp("cabopolAccountInsights", {}, "c_cabopolAccountInsights"),
                     p.section("Informações da Conta", ["Name", "NIF__c", "Phone", "Website"], ["OwnerId", "Tipo_Cliente__c", "BillingAddress", "ParentId"]),
                     p.section("Perfil Industrial", ["Setor_Atividade__c", "Aplicacoes__c"], ["Familias_Interesse__c", "Solucoes_Eco__c"])]),
    ("Comercial", [p.dyn_list("Quotes", "Account.Id", "Cotações", QUOTE_COLS), p.dyn_list("Contracts", "Account.Id", "Contratos", CONTRACT_COLS)]),
    ("Financeiro", [p.rich(DEMO_BANNER),
                    p.section("Pagamento", ["Condicoes_Pagamento__c", "CreditLimit__c"], ["Credit_Balance__c", "Credit_Remaining__c"], readonly=["Credit_Remaining__c"]),
                    p.dyn_list("Faturas__r", "Account.Id", "Faturas", FATURA_COLS),
                    p.dyn_list("Contas_Correntes__r", "Account.Id", "Contas Correntes", CC_COLS)]),
    ("Serviço", [p.single_list("Cases", "Account.Id")]),
    ("Relatórios", report_charts(p, [("Cabopol_Taxa_Sucesso", "ACCOUNT_ID"), ("Cabopol_Faturacao_Ano", "FK_ACC_ID"), ("Cabopol_Vendas_Produto", "ACCOUNT_ID"), ("Cabopol_Pipeline_Fase", "ACCOUNT_ID")])),
    ("Standard.Tab.activity", [p.comp(ACTIVITY, {"showLegacyActivityComposer": "false"})]),
    ("Standard.Tab.collaborate", [p.comp(FEED)]),
    ("Standard.Tab.detail", [p.section("Morada de Entrega", ["ShippingAddress"], []),
                             p.section("Declaração para Recolha de Dados Pessoais", ["RGPD_Consentimento__c"], ["RGPD_Data__c"]),
                             p.section("Referência ERP (ilustrativa)", ["Numero_Cliente_PHC__c"], []),
                             p.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
])
p.region("main", [main], "Region")
p.region("sidebar", [p.dyn_list("Orders", "Account.Id", "Encomendas", ORDER_COLS),
                     p.dyn_list("Faturas__r", "Account.Id", "Faturas", FATURA_COLS),
                     p.dyn_list("Opportunities", "Account.Id", "Negócios", OPP_COLS),
                     p.dyn_list("Contacts", "Account.Id", "Contactos", CONTACT_COLS)], "Region")
p.save()

# Opportunity
p = Page("Cabopol_Opportunity", "Cabopol - Negócio", "Opportunity")
p.header("Name", ["AccountId", "StageName", "Amount", "CloseDate", "OwnerId"], ["Edit", "Global.NewContact", "Global.NewTask", "ChangeOwnerOne"])
path = p.comp("runtime_sales_pathassistant:pathAssistant", {"hideUpdateButton": "false", "variant": "linear"}, "runtime_sales_pathassistant_pathAssistant")
main = p.tabs("main", "Region", [
    ("Resumo", [p.section("Informações do Negócio", ["Name", "AccountId", "OwnerId", "Description"], ["StageName", "CloseDate", "Amount", "NextStep"]),
                p.section("Relatório de Visita", ["Decisor_Presente__c", "Potencial_Venda__c"], ["Familias_Discutidas__c", "Seguimento_Recomendado__c"])]),
    ("Produtos & Cotações", [p.single_list("OpportunityLineItems", "Opportunity.Id"), p.dyn_list("Quotes", "Opportunity.Id", "Cotações", QUOTE_COLS)]),
    ("Standard.Tab.activity", [p.comp(ACTIVITY, {"showLegacyActivityComposer": "false"})]),
    ("Standard.Tab.collaborate", [p.comp(FEED)]),
    ("Standard.Tab.detail", [p.section("Detalhes", ["Type", "LeadSource", "Probability"], ["CurrencyIsoCode", "RecordTypeId"], readonly=["RecordTypeId"]),
                             p.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
])
p.region("main", [path, main], "Region")
# Files shows on Cabopol deals; existing SDO deals only have Notes & Attachments on their layout, so each record shows one of the two.
p.region("sidebar", [p.single_list("AttachedContentDocuments", "Opportunity.Id"),
                     p.single_list("CombinedAttachments", "Opportunity.Id"),
                     p.dyn_list("Orders", "Opportunity.Id", "Encomendas", ORDER_COLS),
                     p.single_list("OpportunityHistories", "Opportunity.Id")], "Region")
p.save()


def simple_page(name, label, obj, primary, secondary, tabs, sidebar, actions=("Edit", "ChangeOwnerOne")):
    page = Page(name, label, obj)
    page.header(primary, secondary, list(actions))
    built = page.tabs("main", "Region", [(t, c(page)) for t, c in tabs])
    page.region("main", [built], "Region")
    page.region("sidebar", [s(page) for s in sidebar], "Region")
    page.save()


def activity(pg):
    return [pg.comp(ACTIVITY, {"showLegacyActivityComposer": "false"})]


simple_page("Cabopol_Contact", "Cabopol - Contacto", "Contact", "Name", ["AccountId", "Title", "Email", "Phone"], [
    ("Resumo", lambda g: [g.section("Dados Profissionais", ["Name", "AccountId", "Title"], ["Department", "ReportsToId", "OwnerId"]),
                          g.section("Contactos", ["Email", "Phone"], ["MobilePhone", "MailingAddress"])]),
    ("Standard.Tab.activity", activity),
    ("Standard.Tab.detail", lambda g: [g.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
], [lambda g: g.single_list("Cases", "Contact.Id"), lambda g: g.single_list("AttachedContentDocuments", "Contact.Id")], ("Edit", "Global.NewTask", "ChangeOwnerOne"))

simple_page("Cabopol_Quote", "Cabopol - Cotação", "Quote", "Name", ["QuoteNumber", "Status", "OpportunityId", "GrandTotal"], [
    ("Resumo", lambda g: [g.section("Dados Comerciais", ["Name", "QuoteNumber", "OpportunityId", "AccountId", "ContactId"], ["Status", "ExpirationDate", "CurrencyIsoCode", "Discount", "GrandTotal"], readonly=["QuoteNumber", "AccountId", "GrandTotal"])]),
    ("Produtos", lambda g: [g.single_list("QuoteLineItems", "Quote.Id", 10)]),
    ("Documentos", lambda g: [g.single_list("QuoteDocuments", "Quote.Id")]),
    ("Standard.Tab.detail", lambda g: [g.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
], [lambda g: g.single_list("CombinedAttachments", "Quote.Id")], ("Edit",))

simple_page("Cabopol_Order", "Cabopol - Encomenda", "Order", "OrderNumber", ["AccountId", "Status", "EffectiveDate", "TotalAmount"], [
    ("Resumo", lambda g: [g.section("Informação Geral", ["OrderNumber", "AccountId", "OwnerId", "Status"], ["EffectiveDate", "TotalAmount", "CurrencyIsoCode", "Pricebook2Id"], readonly=["OrderNumber", "TotalAmount"]),
                          g.section("Relacionados", ["ContractId"], ["OpportunityId"])]),
    ("Produtos", lambda g: [g.single_list("OrderItems", "Order.Id", 10)]),
    ("Standard.Tab.detail", lambda g: [g.section("Observações", ["Description"], []), g.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
], [lambda g: g.dyn_list("Faturas__r", "Order.Id", "Faturas", FATURA_COLS), lambda g: g.single_list("CombinedAttachments", "Order.Id")], ("Edit", "ChangeOwnerOne"))

simple_page("Cabopol_Case", "Cabopol - Caso", "Case", "CaseNumber", ["Subject", "Status", "Priority", "OwnerId"], [
    ("Resumo", lambda g: [g.section("Cliente", ["AccountId"], ["ContactId"]),
                          g.section("Pedido", ["Subject", "Type", "Origin"], ["Status", "Priority", "OwnerId"]),
                          g.section("Descrição", ["Description"], [])]),
    ("Standard.Tab.activity", activity),
    ("Standard.Tab.detail", lambda g: [g.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
], [lambda g: g.single_list("AttachedContentDocuments", "Case.Id")], ("Edit", "ChangeOwnerOne"))

simple_page("Cabopol_Contract", "Cabopol - Contrato", "Contract", "ContractNumber", ["AccountId", "Status", "StartDate", "EndDate"], [
    ("Resumo", lambda g: [g.section("Vigência", ["ContractNumber", "AccountId", "Status"], ["StartDate", "ContractTerm", "EndDate"], readonly=["ContractNumber", "EndDate"]),
                          g.section("Condições", ["Description"], ["SpecialTerms"])]),
    ("Documentos", lambda g: [g.single_list("CombinedAttachments", "Contract.Id")]),
    ("Standard.Tab.detail", lambda g: [g.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
], [lambda g: g.dyn_list("Orders", "Contract.Id", "Encomendas", ORDER_COLS)], ("Edit", "ChangeOwnerOne"))

simple_page("Cabopol_Fatura", "Cabopol - Fatura", "Fatura__c", "Name", ["Cliente__c", "Estado__c", "Data_Vencimento__c", "Valor__c"], [
    ("Standard.Tab.detail", lambda g: [g.rich(DEMO_BANNER),
                                       g.section("Informações da Fatura", ["Name", "Cliente__c", "Encomenda__c"], ["Data_Emissao__c", "Data_Vencimento__c", "Estado__c", "Valor__c", "CurrencyIsoCode"]),
                                       g.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
], [lambda g: g.dyn_list("Movimentos__r", "Fatura__c.Id", "Movimentos", CC_COLS), lambda g: g.single_list("AttachedContentDocuments", "Fatura__c.Id")], ("Edit", "ChangeOwnerOne"))

simple_page("Cabopol_Conta_Corrente", "Cabopol - Conta Corrente", "Conta_Corrente__c", "Name", ["Cliente__c", "Tipo_Movimento__c", "Estado__c", "Valor__c"], [
    ("Standard.Tab.detail", lambda g: [g.rich(DEMO_BANNER),
                                       g.section("Informações do Movimento", ["Name", "Cliente__c", "Fatura__c"], ["Data_Documento__c", "Data_Vencimento__c", "Tipo_Movimento__c", "Estado__c", "Valor__c", "CurrencyIsoCode"]),
                                       g.section("Informação do Sistema", ["CreatedById"], ["LastModifiedById"], readonly=SYSTEM)]),
], [lambda g: g.single_list("AttachedContentDocuments", "Conta_Corrente__c.Id")], ("Edit", "ChangeOwnerOne"))


# ---------------------------------------------------------------- App
PAGES = [("Account", "Cabopol_Account_360"), ("Opportunity", "Cabopol_Opportunity"), ("Contact", "Cabopol_Contact"), ("Quote", "Cabopol_Quote"),
         ("Order", "Cabopol_Order"), ("Case", "Cabopol_Case"), ("Contract", "Cabopol_Contract"), ("Fatura__c", "Cabopol_Fatura"), ("Conta_Corrente__c", "Cabopol_Conta_Corrente")]
overrides = "".join(
    f"    <actionOverrides>\n        <actionName>View</actionName>\n        <comment>Cabopol demo page, assigned to this app only.</comment>\n        <content>{page}</content>\n"
    f"        <formFactor>{ff}</formFactor>\n        <skipRecordTypeSelect>false</skipRecordTypeSelect>\n        <type>Flexipage</type>\n        <pageOrSobjectType>{obj}</pageOrSobjectType>\n    </actionOverrides>\n"
    for obj, page in PAGES for ff in ("Large", "Small"))
TABS = ["standard-home", "standard-Lead", "standard-Account", "standard-Contact", "standard-Opportunity", "standard-Quote", "standard-Event", "standard-Order",
        "standard-Product2", "Fatura__c", "Conta_Corrente__c", "standard-Contract", "standard-Case", "standard-Task", "standard-Pricebook2", "standard-Feed", "standard-report", "standard-Dashboard"]
tab_xml = "".join(f"    <tabs>{t}</tabs>\n" for t in TABS)
write("applications/Cabopol.app-meta.xml",
      f"{HEAD}<CustomApplication {NS}>\n{overrides}    <brand>\n        <headerColor>#22283D</headerColor>\n        <shouldOverrideOrgTheme>true</shouldOverrideOrgTheme>\n    </brand>\n"
      "    <description>Demonstração Cabopol: visão 360.º do cliente industrial B2B.</description>\n    <formFactors>Small</formFactors>\n    <formFactors>Large</formFactors>\n"
      "    <isNavAutoTempTabsDisabled>false</isNavAutoTempTabsDisabled>\n    <isNavPersonalizationDisabled>false</isNavPersonalizationDisabled>\n    <isNavTabPersistenceDisabled>false</isNavTabPersistenceDisabled>\n"
      f"    <label>Cabopol</label>\n    <navType>Standard</navType>\n{tab_xml}    <uiType>Lightning</uiType>\n</CustomApplication>\n")


# ---------------------------------------------------------------- Translations (pt_PT only)
OBJECT_NAMES = {
    "Account": ("Cliente", "Clientes", "Masculine"), "Opportunity": ("Negócio", "Negócios", "Masculine"), "Contact": ("Contacto", "Contactos", "Masculine"),
    "Quote": ("Cotação", "Cotações", "Feminine"), "Order": ("Encomenda", "Encomendas", "Feminine"), "Case": ("Caso", "Casos", "Masculine"),
    "Contract": ("Contrato", "Contratos", "Masculine"), "Product2": ("Produto", "Produtos", "Masculine"), "Pricebook2": ("Tabela de Preços", "Tabelas de Preços", "Feminine"),
}
for obj, (one, many, gender) in OBJECT_NAMES.items():
    write(f"objectTranslations/{obj}-pt_PT/{obj}-pt_PT.objectTranslation-meta.xml",
          f"{HEAD}<CustomObjectTranslation {NS}>\n    <caseValues>\n        <plural>false</plural>\n        <value>{esc(one)}</value>\n    </caseValues>\n"
          f"    <caseValues>\n        <plural>true</plural>\n        <value>{esc(many)}</value>\n    </caseValues>\n    <gender>{gender}</gender>\n</CustomObjectTranslation>\n")
for api, label in [("CreditLimit__c", "Plafond Atribuído"), ("Credit_Balance__c", "Saldo"), ("Credit_Remaining__c", "Plafond Disponível")]:
    write(f"objectTranslations/Account-pt_PT/{api}.fieldTranslation-meta.xml",
          f"{HEAD}<CustomFieldTranslation {NS}>\n    <label>{esc(label)}</label>\n    <name>{api}</name>\n</CustomFieldTranslation>\n")


def value_translation(name, pairs):
    items = "".join(f"    <valueTranslation>\n        <masterLabel>{esc(a)}</masterLabel>\n        <translation>{esc(b)}</translation>\n    </valueTranslation>\n" for a, b in pairs)
    write(f"standardValueSetTranslations/{name}-pt_PT.standardValueSetTranslation-meta.xml", f"{HEAD}<StandardValueSetTranslation {NS}>\n{items}</StandardValueSetTranslation>\n")


value_translation("OpportunityStage", [("Qualification", "Qualificação"), ("Discovery", "Descoberta"), ("Proposal/Quote", "Proposta/Cotação"), ("Negotiation", "Negociação"), ("Closed Won", "Fechado Ganho"), ("Closed Lost", "Fechado Perdido")])
value_translation("OrderStatus", [("Draft", "Rascunho"), ("Activated", "Ativada"), ("Shipped", "Expedida"), ("Delivered", "Entregue")])
value_translation("TaskStatus", [("Not Started", "Não Iniciada"), ("In Progress", "Em Curso"), ("Completed", "Concluída"), ("On Hold", "Em Espera")])
value_translation("TaskPriority", [("High", "Alta"), ("Normal", "Normal")])
value_translation("CaseStatus", [("New", "Novo"), ("Working", "Em Curso"), ("Waiting on Customer", "A Aguardar Cliente"), ("Reply Received", "Resposta Recebida"), ("Escalated", "Escalado"), ("Closed", "Fechado")])
value_translation("CasePriority", [("Critical", "Crítica"), ("High", "Alta"), ("Medium", "Média"), ("Low", "Baixa")])
value_translation("QuoteStatus", [("Draft", "Rascunho"), ("Needs Review", "A Rever"), ("In Review", "Em Revisão"), ("Approved", "Aprovada"), ("Rejected", "Rejeitada"), ("Presented", "Apresentada"), ("Accepted", "Aceite"), ("Denied", "Recusada")])
value_translation("ContractStatus", [("In Approval Process", "Em Aprovação"), ("Activated", "Ativado"), ("Draft", "Rascunho"), ("Rejected", "Rejeitado"), ("Negotiating", "Em Negociação"), ("Awaiting Signature", "A Aguardar Assinatura"), ("Signature Declined", "Assinatura Recusada"), ("Signed", "Assinado"), ("Canceled", "Cancelado"), ("Contract Expired", "Expirado"), ("Contract Terminated", "Terminado")])


# ---------------------------------------------------------------- Permission set
field_perms = []
for obj, editable, readonly in [
    ("Account", ["NIF__c", "Tipo_Cliente__c", "Setor_Atividade__c", "Aplicacoes__c", "Familias_Interesse__c", "Solucoes_Eco__c", "Condicoes_Pagamento__c", "RGPD_Consentimento__c", "RGPD_Data__c", "Numero_Cliente_PHC__c", "CreditLimit__c", "Credit_Balance__c"], ["Credit_Remaining__c"]),
    ("Opportunity", ["Decisor_Presente__c", "Potencial_Venda__c", "Familias_Discutidas__c", "Seguimento_Recomendado__c"], []),
    ("Order", ["OpportunityId"], []),
    ("Fatura__c", ["Encomenda__c", "Data_Emissao__c", "Data_Vencimento__c", "Estado__c", "Valor__c"], []),
    ("Conta_Corrente__c", ["Fatura__c", "Data_Documento__c", "Data_Vencimento__c", "Tipo_Movimento__c", "Estado__c", "Valor__c"], []),
]:
    field_perms += [(f"{obj}.{f}", True) for f in editable] + [(f"{obj}.{f}", False) for f in readonly]
perm_fields = "".join(f"    <fieldPermissions>\n        <editable>{'true' if e else 'false'}</editable>\n        <field>{f}</field>\n        <readable>true</readable>\n    </fieldPermissions>\n" for f, e in field_perms)
perm_objects = "".join(
    f"    <objectPermissions>\n        <allowCreate>true</allowCreate>\n        <allowDelete>true</allowDelete>\n        <allowEdit>true</allowEdit>\n        <allowRead>true</allowRead>\n"
    f"        <modifyAllRecords>false</modifyAllRecords>\n        <object>{o}</object>\n        <viewAllFields>false</viewAllFields>\n        <viewAllRecords>false</viewAllRecords>\n    </objectPermissions>\n" for o in ("Conta_Corrente__c", "Fatura__c"))
write("permissionsets/Cabopol_Demo.permissionset-meta.xml",
      f"{HEAD}<PermissionSet {NS}>\n    <applicationVisibilities>\n        <application>Cabopol</application>\n        <visible>true</visible>\n    </applicationVisibilities>\n"
      f"    <description>Access to the Cabopol demo app, its new fields, finance objects and record types.</description>\n{perm_fields}    <hasActivationRequired>false</hasActivationRequired>\n"
      f"    <label>Cabopol Demo</label>\n{perm_objects}"
      "    <recordTypeVisibilities>\n        <recordType>Account.Cliente_Cabopol</recordType>\n        <visible>true</visible>\n    </recordTypeVisibilities>\n"
      "    <recordTypeVisibilities>\n        <recordType>Opportunity.Negocio_Cabopol</recordType>\n        <visible>true</visible>\n    </recordTypeVisibilities>\n"
      "    <tabSettings>\n        <tab>Conta_Corrente__c</tab>\n        <visibility>Visible</visibility>\n    </tabSettings>\n"
      "    <tabSettings>\n        <tab>Fatura__c</tab>\n        <visibility>Visible</visibility>\n    </tabSettings>\n</PermissionSet>\n")

print("generated")
