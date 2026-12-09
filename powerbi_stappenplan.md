# Opdracht: Power BI-dashboard bouwen voor het NMBS-project

Je bedient Power BI Desktop op mijn Windows-laptop. Bouw het dashboard op basis van het MySQL data warehouse `dwh` op `localhost`. Werk stap voor stap. Controleer na elke stap met een screenshot of het gelukt is voordat je verdergaat.

## Regels

- Typ **nooit** een wachtwoord. Vraagt Power BI om het MySQL-wachtwoord, stop dan. Zeg: "Vul je MySQL-wachtwoord in en klik Verbinden, zeg daarna 'klaar'." Ga pas verder als ik dat zeg.
- Wijzig niets in MySQL, MySQL Workbench of bestanden buiten Power BI. Opkuis van data gebeurt in SQL, niet in Power BI.
- Installeer of download niets. Vraagt Power BI om een connector of driver, stop dan en meld de exacte foutmelding.
- Power BI kan in het Nederlands of het Engels staan. De menunamen staan hieronder als `Nederlands / English`.
- Is iets onduidelijk, of ziet het scherm er anders uit dan beschreven? Stop dan en vraag het mij. Gok niet.
- Sla het bestand op na elk hoofdstuk (Ctrl+S).
- **Publiceer niets** naar Power BI Service.

## Visualisatieregels (gelden voor ELKE grafiek)

Deze regels komen uit de les datavisualisatie. Controleer ze bij elk visual.

**Wel doen:**
- Kies het type bij de data:
  - **lijn** voor tijd
  - **liggende staaf** voor categorieën met lange namen, zoals stations en lijnen
  - **kolom** voor korte categorieën
  - **spreidingsdiagram** voor een verband
  - **kaart** voor locatie
- Geef elk visual een **duidelijke titel met de eenheid**, bv. `Gemiddelde vertraging (min) per lijn – top 10`.
- **Sorteer categorieën van groot naar klein.** Een tijdsas (datum, uur) sorteer je **nooit** op waarde: die blijft chronologisch.
- Laat de **Y-as (of de waarde-as) expliciet bij 0 beginnen**. Ga naar opmaak → Y-as / X-as → Bereik / Range → Minimum = `0`.
- Gebruik **2 kleuren** in het hele rapport:
  - hoofdkleur NMBS-donkerblauw `#1F3A68`
  - accentkleur oranje `#E87722`, alleen om **één ding** te laten opvallen
- Zet de achtergrond op wit en alle titels in dezelfde kleur (`#1F3A68`).
- Zet **gegevenslabels aan** bij staaf- en kolomdiagrammen. Zet dan de waarde-as uit, want die toont dezelfde info nog eens.
- Lijnen staan op **Lineair / Linear**, niet op vloeiend. Een vloeiende lijn toont waarden die niet bestaan.
- Maak het rapport interactief met slicers als **vervolgkeuzelijst / dropdown**, Top N-filters, kruisfilteren en doorklikken.

**Niet doen:**
- Geen taart- of ringdiagram, geen treemap, geen 3D, geen gestapelde staven, geen infographics.
- Geen verticale of schuine aslabels. Worden labels schuin gezet, gebruik dan een liggende staaf of kortere labels (J, F, M of Q1–Q4, met het jaar in de titel).
- Geen rasterlijnen / gridlines. Zet ze uit en zet de subtitel uit.
- Geen legende als het niet nodig is. Bij 1 reeks zet je de legende uit.
- Geen lijn tussen categorieën. Een lijn suggereert een verband.
- Geen 2 metingen met een verschillende eenheid (minuten en %) in hetzelfde visual.
- Geen alfabetische volgorde, tenzij die iets betekent.
- Geen rood/groen samen, vanwege kleurenblindheid. Gebruik nooit meer dan 5 kleuren.

---

## Stap 1: Nieuw rapport en instellingen

1. Open **Power BI Desktop** via het Startmenu en kies **Leeg rapport / Blank report**.
2. Ga naar **Bestand / File** → **Opties en instellingen / Options and settings** → **Opties / Options**.
3. Klik links onder **HUIDIG BESTAND / CURRENT FILE** op **Gegevens laden / Data Load**. Vink deze 3 opties **uit**:
   - `Relaties uit gegevensbronnen importeren / Import relationships from data sources`
   - `Nieuwe relaties automatisch detecteren nadat de gegevens zijn geladen / Autodetect new relationships after data is loaded`
   - `Automatische datum/tijd / Auto date/time`
4. Klik **OK**.
5. Ga naar **Weergave / View** → **Thema's / Themes** → **Huidig thema aanpassen / Customize current theme**:
   - Kleur 1: `#1F3A68`
   - Kleur 2: `#E87722`
   - Achtergrond: wit
   - Klik **Toepassen / Apply**.
6. Sla het bestand op als `C:\Users\Quinc\Documents\AP\BI\nmbs-project\NMBS_dashboard.pbix`.

## Stap 2: Verbinden met MySQL

1. Ga naar **Start / Home** → **Gegevens ophalen / Get data** → **Meer... / More...** → zoek `MySQL` → **MySQL-database / MySQL database** → **Verbinden / Connect**.
2. Vul in: Server `localhost`, Database `dwh`. Vraagt Power BI om de verbindingsmodus, kies dan **Importeren / Import**. Klik **OK**.
3. Verschijnt een aanmeldvenster? Kies dan links **Database** en vul bij gebruikersnaam `root` in. **Stop hier** en laat mij het wachtwoord invullen.
4. Verschijnt een fout over een ontbrekende connector, provider of `MySQL Connector/NET`? Stop dan en meld de fout.

## Stap 3: Tabellen kiezen en laden

1. Vink in **Navigator** precies deze 11 items aan:
   - `dwh.dim_date`
   - `dwh.dim_time`
   - `dwh.dim_stop`
   - `dwh.dim_route`
   - `dwh.dim_trip`
   - `dwh.dim_punctuality`
   - `dwh.fact_delay`
   - `dwh.fact_stop_times`
   - `dwh.fact_transfer`
   - `dwh.bridge_trip_date`
   - `dwh.vw_delay_laatste`
2. Vink `dwh.map_realtime_trip` **niet** aan.
3. Klik **Laden / Load**. `fact_delay` heeft ongeveer 1,8 miljoen rijen, dus wacht tot het laadvenster weg is.
4. Hernoem elke tabel in het paneel **Gegevens / Data**: dubbelklik op de naam en verwijder het voorvoegsel `dwh `. Voorbeeld: `dwh dim_date` wordt `dim_date`.
5. Controleer dat er 11 tabellen staan. Sla op.

## Stap 4: Relaties leggen (sterschema)

Alle relaties zijn **veel-op-een (dimensie → feit)**, met kruisfilterrichting **Enkel / Single**, nooit "Beide". Koppel altijd op een Key-kolom, nooit op een naam.

1. Ga naar **Modelweergave / Model view**, het derde pictogram links. Verwijder eventuele bestaande relatielijnen: klik op de lijn en druk op Delete.
2. Maak elke relatie hieronder via **Start / Home** → **Relaties beheren / Manage relationships** → **Nieuw / New**. Kies per relatie:
   - bovenaan de feitentabel met haar kolom
   - onderaan de dimensietabel met haar kolom
   - Kardinaliteit: `Veel-op-een (*:1) / Many to one`
   - Kruisfilterrichting: `Enkel / Single`
   - "Deze relatie actief maken": aangevinkt, tenzij er INACTIEF staat

| # | Van (veel-kant) | Naar (een-kant) | Actief |
|---|---|---|---|
| 1 | `fact_delay[DateKey]` | `dim_date[DateKey]` | ja |
| 2 | `fact_delay[TimeKey]` | `dim_time[TimeKey]` | ja |
| 3 | `fact_delay[StopKey]` | `dim_stop[StopKey]` | ja |
| 4 | `fact_delay[RouteKey]` | `dim_route[RouteKey]` | ja |
| 5 | `fact_delay[TripKey]` | `dim_trip[TripKey]` | ja |
| 6 | `fact_delay[PunctualityKey]` | `dim_punctuality[PunctualityKey]` | ja |
| 7 | `vw_delay_laatste[DateKey]` | `dim_date[DateKey]` | ja |
| 8 | `vw_delay_laatste[TimeKey]` | `dim_time[TimeKey]` | ja |
| 9 | `vw_delay_laatste[StopKey]` | `dim_stop[StopKey]` | ja |
| 10 | `vw_delay_laatste[RouteKey]` | `dim_route[RouteKey]` | ja |
| 11 | `vw_delay_laatste[TripKey]` | `dim_trip[TripKey]` | ja |
| 12 | `vw_delay_laatste[PunctualityKey]` | `dim_punctuality[PunctualityKey]` | ja |
| 13 | `fact_stop_times[TripKey]` | `dim_trip[TripKey]` | ja |
| 14 | `fact_stop_times[StopKey]` | `dim_stop[StopKey]` | ja |
| 15 | `fact_stop_times[RouteKey]` | `dim_route[RouteKey]` | ja |
| 16 | `fact_stop_times[ArrivalTimeKey]` | `dim_time[TimeKey]` | ja |
| 17 | `fact_stop_times[DepartureTimeKey]` | `dim_time[TimeKey]` | INACTIEF |
| 18 | `bridge_trip_date[TripKey]` | `dim_trip[TripKey]` | ja |
| 19 | `bridge_trip_date[DateKey]` | `dim_date[DateKey]` | ja |
| 20 | `fact_transfer[FromStopKey]` | `dim_stop[StopKey]` | ja |
| 21 | `fact_transfer[ToStopKey]` | `dim_stop[StopKey]` | INACTIEF |

3. Controleer in **Relaties beheren** dat er precies 21 relaties staan, allemaal "Enkel", en dat alleen nr. 17 en 21 inactief zijn.
4. Wil Power BI een relatie alleen als "veel-op-veel" maken? Stop dan en meld welke. Dat wijst op dubbele sleutels in de dimensie.
5. Sla op.

## Stap 5: Datumtabel, sortering, hiërarchie

1. Klik met de rechtermuisknop op `dim_date` → **Markeren als datumtabel / Mark as date table** → kolom `FullDate` → **OK**.
2. Ga naar **Tabelweergave / Table view** en stel de sortering in. Selecteer telkens de kolom → **Kolomhulpmiddelen / Column tools** → **Sorteren op kolom / Sort by column**:
   - `dim_date[MonthName]` sorteren op `Month`
   - `dim_date[DayName]` sorteren op `DayOfWeek`
   - `dim_punctuality[PunctualityName]` sorteren op `PunctualityKey`. Dat is een betekenisvolle volgorde, van Punctueel naar Geschrapt.
3. Klik met de rechtermuisknop op `dim_date[Year]` → **Hiërarchie maken / Create hierarchy**. Voeg daarna `Month`, `WeekOfYear` en `FullDate` in die volgorde toe. Noem de hiërarchie `Datumhiërarchie`.
4. Sla op.

## Stap 6: Metingen (DAX)

1. Ga naar **Start / Home** → **Gegevens invoeren / Enter data**, noem de tabel `_Metingen` en klik **Laden / Load**.
2. Maak elke meting hieronder: selecteer `_Metingen` → **Nieuwe meting / New measure**, plak de code exact en druk op Enter.

Vastgelegde projectregel voor de vertraging: gebruik de aankomstvertraging, of de vertrekvertraging als er geen aankomst is. Neem alleen haltes met `PunctualityKey` 1 t/m 4 mee, op de view `vw_delay_laatste`.

```DAX
Gem. vertraging (min) =
DIVIDE(
    CALCULATE(
        AVERAGEX(vw_delay_laatste, COALESCE(vw_delay_laatste[ArrivalDelaySec], vw_delay_laatste[DepartureDelaySec])),
        vw_delay_laatste[PunctualityKey] IN {1, 2, 3, 4}
    ),
    60
)
```

```DAX
% Punctueel =
DIVIDE(
    CALCULATE(COUNTROWS(vw_delay_laatste), vw_delay_laatste[PunctualityKey] = 1),
    CALCULATE(COUNTROWS(vw_delay_laatste), vw_delay_laatste[PunctualityKey] IN {1, 2, 3, 4})
)
```

```DAX
% Vertraagd = 1 - [% Punctueel]
```

```DAX
Aantal haltes met gegevens = CALCULATE(COUNTROWS(vw_delay_laatste), vw_delay_laatste[PunctualityKey] IN {1, 2, 3, 4})
```

```DAX
Aantal geschrapt = CALCULATE(COUNTROWS(vw_delay_laatste), vw_delay_laatste[PunctualityKey] = 6)
```

```DAX
Aantal per klasse = COUNTROWS(vw_delay_laatste)
```

```DAX
Aantal ritten gepland = DISTINCTCOUNT(bridge_trip_date[TripKey])
```

```DAX
Geplande haltes = COUNTROWS(fact_stop_times)
```

```DAX
Aantal lijnen = DISTINCTCOUNT(fact_stop_times[RouteKey])
```

```DAX
Aantal overstappen = COUNTROWS(fact_transfer)
```

```DAX
% Geen gegevens =
DIVIDE(
    CALCULATE(COUNTROWS(fact_delay), fact_delay[PunctualityKey] = 5),
    COUNTROWS(fact_delay)
)
```

```DAX
Aantal snapshots = DISTINCTCOUNT(fact_delay[FeedTimestamp])
```

```DAX
Waarnemingen per klasse (alle) = COUNTROWS(fact_delay)
```

3. Stel het formaat in via **Meethulpmiddelen / Measure tools**:
   - alle metingen met `%`: **Percentage**, 1 decimaal
   - `Gem. vertraging (min)`: **Decimaal**, 1 decimaal
   - alle andere metingen: **Geheel getal** met scheidingsteken voor duizendtallen
4. Geeft een meting een foutmelding? Stop dan en meld de exacte tekst.
5. Sla op.

## Stap 7: Pagina 1 "Punctualiteit"

Boodschap van deze pagina: hoe punctueel is de NMBS, en waar en wanneer loopt het mis?

1. Hernoem de pagina naar `Punctualiteit`. Zet bovenaan een **Tekstvak** met de titel `NMBS – Punctualiteit`, in `#1F3A68`.
2. Plaats 3 **Kaart / Card**-visuals naast elkaar bovenaan:
   - `[% Punctueel]` met titel `Punctueel (≤ 5 min)`
   - `[Gem. vertraging (min)]` met titel `Gemiddelde vertraging (min)`
   - `[Aantal haltes met gegevens]` met titel `Haltes met realtime gegevens`
3. Maak een **Lijndiagram / Line chart**:
   - X-as: `dim_date[Datumhiërarchie]`
   - Y-as: `[Gem. vertraging (min)]`
   - Titel: `Gemiddelde vertraging (min) per dag`
   - Y-as minimum 0, geen rasterlijnen, geen legende, lijn Lineair
   - Met de drill-pijltjes kun je doorklikken van jaar naar maand, week en dag. Sorteer de X-as **niet** op waarde.
4. Maak een **Gegroepeerd staafdiagram (liggend) / Clustered bar chart**:
   - Y-as: `dim_route[RouteShortName]`
   - X-as: `[Gem. vertraging (min)]`
   - Filterpaneel van dit visual: `RouteShortName` → **Bovenste N / Top N** → 10, op `[Gem. vertraging (min)]` → **Filter toepassen**
   - Sorteren: `Gem. vertraging (min)`, aflopend
   - Titel: `Top 10 lijnen met de hoogste gemiddelde vertraging (min)`
   - Gegevenslabels aan, X-as uit, minimum 0, geen rasterlijnen
   - Kleur: alle balken `#1F3A68`, alleen de hoogste balk `#E87722` (opmaak → Balken → Kleuren → per categorie)
5. Maak een **Gegroepeerd staafdiagram (liggend)**:
   - Y-as: `dim_stop[StationName]`
   - X-as: `[Gem. vertraging (min)]`
   - Top N = 10 op `[Gem. vertraging (min)]`, aflopend gesorteerd
   - Titel: `Top 10 stations met de hoogste gemiddelde vertraging (min)`
   - Zelfde opmaak als hierboven
6. Maak een **Gegroepeerd kolomdiagram / Clustered column chart**:
   - X-as: `dim_time[PeriodName]`
   - Y-as: alleen `[% Vertraagd]`
   - Aflopend gesorteerd
   - Titel: `% vertraagde haltes (> 5 min): piek vs. daluren`
   - Gegevenslabels aan, Y-as minimum 0, geen rasterlijnen
7. Maak een **Gegroepeerd staafdiagram (liggend)**. Dit vervangt een taartdiagram.
   - Y-as: `dim_punctuality[PunctualityName]`
   - X-as: `[Aantal per klasse]`
   - Sorteren op `PunctualityName`, dus in de volgorde van de klassen
   - Titel: `Aantal haltes per punctualiteitsklasse`
   - Gegevenslabels aan, X-as uit
8. Maak 2 **Slicers** met stijl **Vervolgkeuzelijst / Dropdown**:
   - `dim_date[FullDate]` (stijl **Tussen / Between** mag hier)
   - `dim_time[PeriodName]`
9. Schik alles in een rustig raster zonder overlap: kaarten boven, grafieken in 2 kolommen. Sla op.

## Stap 8: Pagina 2 "Netwerk"

Boodschap: hoe groot en druk is het netwerk, en waar zijn de knooppunten?

1. Voeg een nieuwe pagina toe met de naam `Netwerk`. Zet bovenaan een tekstvak met de titel `NMBS – Netwerk`.
2. Plaats 2 **Kaart / Card**-visuals:
   - `[Aantal ritten gepland]` met titel `Geplande ritten`
   - `[Aantal overstappen]` met titel `Overstapregels`
3. Maak een **Lijndiagram**:
   - X-as: `dim_date[FullDate]`
   - Y-as: `[Aantal ritten gepland]`
   - Titel: `Aantal geplande treinen per dag`
   - Minimum 0, Lineair, geen rasterlijnen
4. Maak een **Gegroepeerd kolomdiagram**:
   - X-as: `dim_time[Hour]`, met X-as-type **Categorisch / Categorical**, oplopend 0–23 (tijd, niet op waarde sorteren)
   - Y-as: `[Geplande haltes]`
   - Titel: `Geplande haltes per uur van de dag (0–23 u)`
   - Minimum 0, geen rasterlijnen
   - Staan de labels schuin? Maak het visual dan breder tot ze recht staan.
5. Maak een **Gegroepeerd staafdiagram (liggend)**:
   - Y-as: `dim_stop[StationName]`
   - X-as: `[Geplande haltes]`
   - Top N = 10, aflopend
   - Titel: `Top 10 drukste stations (aantal geplande haltes)`
6. Maak een **Gegroepeerd staafdiagram (liggend)**:
   - Y-as: `dim_stop[StationName]`
   - X-as: `[Aantal lijnen]`
   - Top N = 10, aflopend
   - Titel: `Top 10 stations met de meeste rechtstreekse lijnen`
7. Maak een **Gegroepeerd staafdiagram (liggend)**:
   - Y-as: `dim_stop[StationName]`
   - X-as: `[Aantal overstappen]`
   - Top N = 10, aflopend
   - Titel: `Top 10 overstapknopen (aantal overstapregels)`
8. Maak een **Kaart / Map**-visual. Bedoeld is de geografische kaart, niet het visual Card.
   - Breedtegraad / Latitude: `dim_stop[StopLat]` (Gemiddelde)
   - Lengtegraad / Longitude: `dim_stop[StopLon]` (Gemiddelde)
   - Belgrootte / Bubble size: `[Geplande haltes]`
   - Knopinfo / Tooltips: `dim_stop[StationName]`
   - Geen legende, 1 kleur `#1F3A68`
   - Titel: `Stations op de kaart (grootte = geplande haltes)`
   - Meldt Power BI dat kaartvisuals uitgeschakeld zijn? Sla dit visual over en meld het.
9. Opmaakregels van de staafdiagrammen: gegevenslabels aan, waarde-as uit, minimum 0, geen rasterlijnen, 1 kleur. Sla op.

## Stap 9: Pagina 3 "Realtime vs. planning"

Boodschap: wanneer op de dag wijkt de realiteit af van de planning, en hangt dat samen met de grootte van een station?

1. Voeg een nieuwe pagina toe met de naam `Realtime vs. planning` en een titel in een tekstvak.
2. Maak een **Lijndiagram**:
   - X-as: `dim_time[Hour]` (Categorisch, 0–23)
   - Y-as: `[Gem. vertraging (min)]`
   - Titel: `Gemiddelde vertraging (min) per uur van de dag`
   - Minimum 0, Lineair, geen rasterlijnen
3. Maak een **Gegroepeerd kolomdiagram**:
   - X-as: `dim_time[PeriodName]`
   - Y-as: `[Gem. vertraging (min)]`
   - Aflopend gesorteerd
   - Titel: `Gemiddelde vertraging (min): ochtendpiek, avondpiek, daluren`
   - Kleur: de hoogste kolom `#E87722`, de rest `#1F3A68`
4. Maak een **Spreidingsdiagram / Scatter chart**:
   - Waarden / Values: `dim_stop[StationName]`
   - X-as: `[Geplande haltes]`
   - Y-as: `[% Vertraagd]`
   - Titel: `Stationsgrootte (geplande haltes) vs. % vertraagde haltes`
   - Beide assen minimum 0, geen legende
   - Opmaak → **Trendlijn / Trend line** aan, als die optie bestaat
5. Maak een **Tabel / Table**-visual met de kolommen:
   - `dim_trip[TripShortName]` met kolomnaam `Trein`
   - `dim_stop[StationName]` met kolomnaam `Station`
   - `vw_delay_laatste[EffectiveArrival]` met kolomnaam `Werkelijke aankomst`
   - `vw_delay_laatste[ArrivalDelaySec]`, op **Niet samenvatten / Don't summarize**, met kolomnaam `Vertraging (s)`
   - `dim_punctuality[PunctualityName]` met kolomnaam `Klasse`
   - Titel: `Gepland vs. werkelijk per trein en station`
   - Sortering: `Vertraging (s)` aflopend
6. Kopieer de 2 slicers van pagina 1 (Ctrl+C) en plak ze hier (Ctrl+V). Kies **Synchroniseren / Sync** als Power BI dat vraagt.
7. Sla op.

## Stap 10: Pagina 4 "Datakwaliteit"

Boodschap: hoe betrouwbaar zijn de cijfers? Geen harde conclusies uit kleine of scheve steekproeven.

1. Voeg een nieuwe pagina toe met de naam `Datakwaliteit` en een titel.
2. Plaats 2 **Kaart / Card**-visuals:
   - `[% Geen gegevens]` met titel `Waarnemingen zonder realtime gegevens`
   - `[Aantal snapshots]` met titel `Aantal opgehaalde momentopnames`
3. Maak een **Gegroepeerd staafdiagram (liggend)**. Dit vervangt een ringdiagram.
   - Y-as: `dim_punctuality[PunctualityName]`, gesorteerd op klasse
   - X-as: `[Waarnemingen per klasse (alle)]`
   - Titel: `Alle waarnemingen per klasse, inclusief 'Geen gegevens'`
   - Kleur: `Geen gegevens` in `#E87722`, de rest `#1F3A68`
4. Voeg een **Tekstvak** toe met deze tekst:
   > Punctualiteit is berekend op de laatste waarneming per halte met gegevens (view vw_delay_laatste): aankomstvertraging, anders vertrekvertraging. Punctueel = maximaal 5 minuten vertraging; te vroeg telt als punctueel. Haltes zonder realtime gegevens tellen niet mee. Realtime ritten die niet in de GTFS-planning voorkomen, staan niet in het dashboard. De data beslaat alleen de periodes waarin de laptop momentopnames ophaalde: trek geen harde conclusies voor de lange termijn.
5. Sla op.

## Stap 11: Doorklikbaar maken en controleren

1. Test het kruisfilteren: klik op pagina 1 op een balk in "Top 10 stations". De andere visuals op die pagina moeten mee filteren.
2. Stel een drill-through in:
   - Ga naar pagina `Realtime vs. planning`.
   - Sleep `dim_stop[StationName]` naar het vak **Detailanalyse / Drill through** van het visualisatiepaneel.
3. Test de drill-through: ga naar pagina 1, klik met de rechtermuisknop op een station → **Detailanalyse / Drill through** → `Realtime vs. planning`. De pagina toont dan alleen dat station. Ga terug met de terugknop.
4. Loop alle visuals na met de visualisatieregels bovenaan dit document:
   - titel met eenheid
   - as vanaf 0
   - gesorteerd, tijdsassen chronologisch
   - geen schuine labels
   - geen rasterlijnen
   - maximaal 2 kleuren
   - geen taart- of ringdiagrammen
   - geen legende bij 1 reeks

   Herstel wat niet klopt.
5. Klik **Start / Home** → **Vernieuwen / Refresh** en wacht tot het klaar is. Sla op (Ctrl+S).
6. Maak van elke pagina een screenshot en geef mij een korte samenvatting:
   - welke visuals gelukt zijn
   - welke overgeslagen zijn en waarom
   - de waarden van `% Punctueel`, `Gem. vertraging (min)` en `Aantal snapshots`
   - welke visualisatieregels je niet kon toepassen
