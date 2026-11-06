# Transportation rates and sources

Sources checked on 2026-11-06.

**These are public benchmarks and estimates, not Cabopol tariffs or carrier quotes.** They are good enough to make a demo look realistic. Replace them with Cabopol's real carrier prices if it provides them, and never present them as official.

## How the price is worked out

`QuoteTransportationService` does this when a quote's Transportation Needed? is Yes:

1. **Weight:** add up the quote's products sold in kg. Other units don't count.
2. **Location:** take the quote's shipping address, then the customer's shipping address, then its billing address. Look for a rate for that city, and if there is none, the country average.
3. **Full truck price:** distance × rate per km, or the minimum charge if that is higher.
4. **Load:** each full 24,000 kg is one full truck. The rest costs 1.375 × its share of a truck, at least 33% of a truck and at most one truck.
5. **Currency:** convert from the rate's currency to the quote's, using the org's rates, and round to 2 decimals.

The line has quantity 1 and the whole charge as its price. The working goes in Transportation Calculation.

Example: 15,000 kg to Vigo. 355 km × EUR 1.80 = EUR 639 for a full truck. 15,000 kg is 62.5% of a truck, × 1.375 = 85.9%, so the charge is **EUR 549.14**.

The 24,000 kg, 1.375 and 33% are constants in the class. The product code `DEMO-TRANSPORT` is too.

## Rates

Stored in `Transportation_Rate__mdt`, 19 records. Each customer is assumed to be supplied from the nearest plant.

| Country | City | From | Distance (km) | Rate per km | Minimum | Full truck |
| --- | --- | --- | --- | --- | --- | --- |
| Portugal | *average* | Porto de Mós | 200 | EUR 1.67 | EUR 300 | EUR 334.00 |
| Portugal | Leiria | Porto de Mós | 25 | EUR 1.67 | EUR 300 | EUR 300.00 |
| Portugal | Águeda | Porto de Mós | 120 | EUR 1.67 | EUR 300 | EUR 300.00 |
| Portugal | Aveiro | Porto de Mós | 130 | EUR 1.67 | EUR 300 | EUR 300.00 |
| Portugal | Felgueiras | Porto de Mós | 245 | EUR 1.67 | EUR 300 | EUR 409.15 |
| Spain | *average* | Porto de Mós | 600 | EUR 1.80 | EUR 300 | EUR 1,080.00 |
| Spain | Vigo | Porto de Mós | 355 | EUR 1.80 | EUR 300 | EUR 639.00 |
| Serbia | *average* | Šimanovci | 200 | EUR 1.84 | EUR 300 | EUR 368.00 |
| Serbia | Belgrade | Šimanovci | 35 | EUR 1.84 | EUR 300 | EUR 300.00 |
| Serbia | Novi Sad | Šimanovci | 70 | EUR 1.84 | EUR 300 | EUR 300.00 |
| Serbia | Kragujevac | Šimanovci | 150 | EUR 1.84 | EUR 300 | EUR 300.00 |
| Serbia | Čačak | Šimanovci | 160 | EUR 1.84 | EUR 300 | EUR 300.00 |
| Serbia | Niš | Šimanovci | 265 | EUR 1.84 | EUR 300 | EUR 487.60 |
| Morocco | *average* | Tangier | 400 | MAD 9.20 | MAD 2,500 | MAD 3,680.00 |
| Morocco | Tangier | Tangier | 25 | MAD 9.20 | MAD 2,500 | MAD 2,500.00 |
| Morocco | Kénitra | Tangier | 210 | MAD 9.20 | MAD 2,500 | MAD 2,500.00 |
| Morocco | Casablanca | Tangier | 345 | MAD 9.20 | MAD 2,500 | MAD 3,174.00 |
| Morocco | Marrakesh | Tangier | 585 | MAD 9.20 | MAD 2,500 | MAD 5,382.00 |
| Morocco | Agadir | Tangier | 920 | MAD 9.20 | MAD 2,500 | MAD 8,464.00 |

Examples, in the rate's currency before conversion:

| Delivery to | 5 t | 15 t | 24 t | 40 t |
| --- | --- | --- | --- | --- |
| Aveiro | EUR 99.00 | EUR 257.81 | EUR 300.00 | EUR 575.00 |
| Vigo | EUR 210.87 | EUR 549.14 | EUR 639.00 | EUR 1,224.75 |
| Niš | EUR 160.91 | EUR 419.03 | EUR 487.60 | EUR 934.57 |
| Casablanca | MAD 1,047.42 | MAD 2,727.66 | MAD 3,174.00 | MAD 6,083.50 |
| Agadir | MAD 2,793.12 | MAD 7,273.75 | MAD 8,464.00 | MAD 16,222.67 |

## Where each figure comes from

| Figure | Basis | Confidence |
| --- | --- | --- |
| Portugal, EUR 1.67/km | Spain's cost observatory, general cargo articulated truck, per loaded km, costs to 31 July 2026. Guitrans and Diario de Transporte both quote 1.67, and Dashdoc tabulates 1.6753. No official Portuguese figure was found | Medium |
| Spain, EUR 1.80/km | The same observatory, international general cargo, EUR 1.8045 per loaded km, as tabulated by Dashdoc | Medium |
| Serbia, EUR 1.84/km | Pure Freight Lines: Belgrade to Subotica, about EUR 350 for about 190 km. A US freight broker's ballpark, with no method given | Low |
| Morocco, MAD 9.20/km | FreshTrack's 2026 "indicative" full-truck lanes, midpoints: Casablanca-Tangier, 345 km, MAD 3,000-5,000; Casablanca-Marrakesh-Agadir, 575 km, MAD 3,500-6,000; Agadir-Casablanca, 600 km, MAD 4,000-6,500. That is MAD 14,000 over 1,520 km, or 9.21. FreshTrack gives no method | Low |
| Minimum EUR 300, Serbia | Pure Freight Lines: EUR 300-600 for up to 200 km, low end | Low |
| Minimum EUR 300, Portugal and Spain | Borrowed from the Serbian source. **An assumption** | Low |
| Minimum MAD 2,500 | FreshTrack: Casablanca-Marrakesh MAD 2,500-4,500, low end | Low |
| Factor 1.375 | Calcargo: above 10 of 13.6 loading metres a full truck is almost always cheaper, so a part load reaches the truck price near 73% of a truck. 13.6 / 10 is 1.36, and the code uses 1.375 | Low |
| Minimum 33% of a truck | **An assumption.** It first came from a search summary of a Trans-Road figure (part load EUR 0.35-0.90/km against EUR 1.10-1.90/km), but that page refused to load, so it couldn't be verified | Low |
| 24,000 kg payload | A common articulated truck payload. Not taken from a source | Medium |
| Distances | Rounded estimates, not measured on a route planner. Country averages are judgement calls | Low |
| Plant at Porto de Mós | Chemeurope company listing. Treated as the plant, though the listing gives the company's address | Medium |
| Plant at Tangier | Plasteurope teaser, 2017 | Medium |
| Plant at Šimanovci | From a search summary of a 2017 trade report. The Plasteurope article is paywalled, so it wasn't confirmed on the page | Low |

### Sanity checks

- MAD 3,174 to Casablanca sits inside FreshTrack's MAD 3,000-5,000.
- MAD 8,464 to Agadir sits inside its MAD 7,000-11,000, although that range is for refrigerated trucks.
- EUR 1.67, 1.80 and 1.84 per km sit inside CO3's general European range of EUR 1.10-1.90 for full trucks, which is a vendor estimate.

### Known weaknesses

- **The observatory figures are hauliers' costs, not prices.** They include no margin, so a real quote is probably higher.
- **The whole quote is priced as one delivery.** A 58 t deal delivered over several months would really cost more.
- Other things that change real prices, such as tolls, ferries, return loads and spot rates, are not modelled.

### A corrected figure

Spain was first set at EUR 1.71/km, from a search summary. Reading the pages showed that figure on none that could be opened, so it was replaced with EUR 1.8045. The rule that came out of this is in [org-change-rules.md](org-change-rules.md): check figures against the source page.

## Sources

| Source | Date | What was used |
| --- | --- | --- |
| [Guitrans: Observatorios de transporte, Q2 2026](https://www.guitrans.eus/2026/09/17/observatorios-de-transporte-2-trimestre-2026/) | 17 Sep 2026 | EUR 1.42/km run, 1.67/km loaded |
| [Diario de Transporte](https://www.diariodetransporte.com/carretera/mercancias/aunque-suben-los-costes-ha-aumentado-el-transporte-de-mercancias-por-carretera-en-el-2o-semestre-de-2026/) | 16 Sep 2026 | The same figures |
| [Dashdoc: Observatorio de costes](https://www.dashdoc.com/es/blog/observatorio-costes-transporte-mercancias) | 2 Oct 2026 | Domestic 1.4240 and 1.6753; international 1.6240 and 1.8045 |
| [Pure Freight Lines: FTL costs in Serbia](https://www.purefreightlines.com/post/discover-the-costs-of-ftl-shipping-in-serbia-a-comprehensive-ftl-shipping-cost-analysis) | No year; site footer 2025 | Price bands and the Belgrade-Subotica example |
| [FreshTrack: Road transport in Morocco 2026](https://www.freshtrack.ma/en/blog/road-transport-morocco) | 15 May 2026 | Indicative lane prices |
| [Calcargo: FTL vs LTL](https://calcargo.pages.dev/en/blog/ftl-vs-ltl-when-is-full-truck-worth-it) | 3 Apr 2026 | Loading metres where a full truck wins |
| [CO3: Road freight cost per km in Europe](https://co3.io/news/road-freight-cost-per-km-europe) | 14 Jul 2026 | European range, as a sanity check |
| [Chemeurope: Cabopol listing](https://www.chemeurope.com/en/companies/1047666/cabopol-s-a.html) | Undated | Porto de Mós address |
| [Plasteurope: new factories in Serbia and Morocco](https://plasteurope.com/news/detail.asp?id=237509) | 1 Aug 2017 | Tangier; the rest is paywalled |

## Changing a rate

- **In Setup:** Custom Metadata Types, Transportation Rate, Manage Records. Then retrieve it into the project.
- **In the project:** edit `cabopol-app/main/default/customMetadata/Transportation_Rate.*.md-meta.xml` and deploy.
- **New country:** add a record with a blank City. That is the country average. Country and city must match the address text. Case doesn't matter, but accents do.
- **Update the tables above when you do.**

A new rate does not change existing lines. A line recalculates only when the weight or the quote's delivery address changes, or when `QuoteTransportationService.synchronize` runs for that quote.
