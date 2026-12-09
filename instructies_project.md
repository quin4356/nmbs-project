# Projectopgave — Business Intelligence: NMBS/SNCB Punctualiteit & Netwerkanalyse

## Introductie

De NMBS/SNCB is de nationale spoorwegmaatschappij van België en vervoert dagelijks honderdduizenden reizigers over een fijnmazig netwerk van stations en spoorlijnen. Reizigers, pers en politiek kijken dagelijks kritisch naar de **punctualiteit** van de treinen: hoeveel treinen komen te laat aan, waar en wanneer? Toch zijn de antwoorden op deze vragen verspreid over grote, rauwe bestanden (het GTFS-statische netwerk) en realtime feeds (vertragingen), en ontbreekt het bedrijf aan één centraal overzicht.

Het doel van deze opdracht is om de beschikbare gegevens te analyseren en te visualiseren, zodat het management van de NMBS in één oogopslag ziet hoe het netwerk presteert. De gegevens bestaan uit twee delen:

1. **Statische (planning) data**: een volledige GTFS-dataset van het Belgische spoorwegnetwerk — alle ritten (trips), routes, dienstregelingen (`stop_times`), stations en platformen, kalenders en uitzonderingsdagen, vertaaltabellen en overstapmogelijkheden. Deze data beschrijft wat er *gepland* is.
2. **Realtime data (vertragingen)**: via de NMBS OpenData API (https://api-management-opendata-production.developer.azure-api.net/) kunnen de actuele vertragingen (`trip updates`) worden opgehaald. Deze data beschrijft wat er *echt* gebeurt. Door planning en realtime te koppelen ontstaat het echte inzicht: waar en wanneer wijkt de realiteit af van de planning?

Het management wil graag een duidelijk overzicht van hun activiteiten op 1 dashboard. De bedoeling is dat het dashboard in een paar minuten de informatie weergeeft waar het bedrijf nu dagen achter zoekt. Het dashboard moet minimaal antwoord geven op de volgende vragen:

**Punctualiteit (vertragingen)**
- Wat is de gemiddelde aankomstvertraging per dag / week / maand, en hoe evolueert die in de tijd?
- Hoeveel procent van de treinen is punctueel (punctueel betekent maximum 5 minuten vertraging)?
- Welke routes (lijnen) hebben gemiddeld de grootste vertragingen?
- Is er een verschil in vertraging tussen treinen die in de piekuren rijden en treinen die buiten de piek rijden?
- Op welke stations (of in welke regio) is de gemiddelde vertraging het grootst?

**Netwerk & reizigers**
- Hoeveel treinen rijden er per dag / week, en hoe verdeelt zich dat per uur van de dag?
- Wat zijn de drukste stations (meeste aankomsten/vertrekken, meeste overstappen)?
- Welke stations hebben het hoogste aantal rechtstreekse verbindingen (routes)?
- Hoe lang duurt de gemiddelde reis tussen de tien grootste stations? Wat is de langste rechtstreekse verbinding?
- Waar zijn de belangrijkste overstapknopen van het netwerk?

**Realtime vs. planning**
- Wat is het verschil tussen de geplande en de werkelijke aankomsttijd, op niveau van trein, station en tijdstip van de dag?
- Komen vertragingen vaker voor in de ochtend- of de avondpiek?
- Is er een verband tussen de grootte van een station (aantal treinen) en de kans op vertraging?

**Kwaliteit van de data (reflectie)**
- Er ontbreken waarden in sommige tabellen, en de realtime feed bevat momentopnames die alleen "live" geldig zijn. Beschrijf in je rapport hoe je hiermee bent omgegaan en welke beperkingen dat met zich meebrengt voor de interpretatie van het dashboard.


---

## Data

De statische data wordt voorzien in verschillende bestanden (GTFS-formaat): `agency`, `calendar`, `calendar_dates`, `feed_info`, `routes`, `stops`, `stop_times`, `transfers`, `translations`, `trips`. Opgelet, deze tabellen zijn per groep lichtjes verschillend! Je downloadt het ZIP-bestand dat overeenkomt met je groepsnummer.

De realtime vertragingen haal je **zelf op** via de NMBS OpenData API: https://api-management-opendata-production.developer.azure-api.net/. Je schrijft een script dat de feed (trip updates) op regelmatige momenten ophaalt en lokaal bewaart (bv. als CSV of JSON, zoals in `data/realtime/`), zodat er historiek kan worden opgebouwd om later te analyseren.

Belangrijk om te weten over de datasets:

- De GTFS-bestanden vormen één relationeel geheel dat via sleutels (`route_id`, `trip_id`, `stop_id`, `service_id`) aan elkaar hangt. Breng deze relaties in kaart vóór je begint met modelleren.

---

## Business & IT Requirements

De ICT-afdeling schrijft voor dat een centraal data warehouse dient te worden ontworpen dat als basis dient voor één of meerdere te ontwikkelen datamarts. Daarnaast moet de code om de data van de losse tabellen naar het data warehouse te brengen, vlot bruikbaar zijn met behulp van een handleiding (zelf te voorzien). Voorgaande houdt tevens in dat veel waarde wordt gehecht aan metadata en documentatie.

De dashboardoplossing dient web-enabled te worden ontwikkeld in PowerBI. Rapporten dienen dynamisch (doorklikbaar) te zijn.

Alle huidige ICT-standaarden van de NMBS dienen te worden gerespecteerd; de wijze van aanlevering van brondata, et cetera, is geen onderwerp van discussie of onderhandelbaar. Dit houdt in dat je oplossing overweg moet kunnen met toekomstige, gelijkaardige bestanden met gelijkaardige problemen (bv. een nieuw GTFS-feed-bestand of een nieuwe realtime-momentopname die moeten worden bijgeladen).

De NMBS heeft aangegeven dat binnen het DWH geen historiek van de *statische* planning bewaard hoeft te worden. Voor de *realtime* vertragingen is het wel noodzakelijk dat elke opgehaalde momentopname wordt bijgeladen, zodat er in de loop van de projectperiode een historiek van vertragingen ontstaat. Extra data (nieuwe GTFS-versies, nieuwe delay-momentopnames) moet makkelijk kunnen worden bijgeladen naargelang deze beschikbaar worden gesteld.

### Concrete stappen

1) Om de gegevens te analyseren en te visualiseren, moeten ze worden opgeschoond en voorbereid zijn om op te slaan in een database. Het instellen van duidelijke logische namen, datatypes, data cleansing en relaties tussen tabellen is hier een belangrijke stap. Pas zeker op met:
   - de GTFS-tijden (format `HH:MM:SS`, waarden boven 24:00:00);
   - de samengestelde ID's (bv. `gs:nmbssncb:...` voor stops, `gt:nmbssncb:...` voor trips) — beslis bewust welke je ontsleutelt en welke je als sleutel houdt;
   - lege velden en encodings in de realtime JSON.
2) Maak het juiste STER-schema. Denk goed na over je feitentabel(len): bv. één feitentabel voor geplande haltes (`stop_times`) en één voor waargenomen vertragingen, met gedeelde dimensies.
3) Transformeer de data naar een DWH-structuur volgens het gemaakte STER-schema.
4) In de vertragingsfeiten moeten enkele afgeleide kolommen worden berekend:
   a. De **effectieve aankomst- en vertrektijd** per stop (= geplande tijd + vertraging), gecorrigeerd voor doorloop boven middernacht.
   b. De **punctualiteitsstatus** per treinhalte (bv. punctueel / klein / gemiddeld / groot vertraging), volgens drempelwaarden die je zelf definieert en documenteert.
5) Maak een PowerBI-rapport om inzicht te geven in deze dataset (zie de vragen hierboven).

### Deliverables

1. **Blueprint** met voorgesteld technisch design — op te leveren 14 november.
2. **Technische oplossing** — op te leveren 19 december:
   - SQL scripts, ETL-oplossing (Python 3.12+), API-haalprogramma voor de realtime feeds, PowerBI dashboards en rapporten (evt. andere indien nodig);
        - de technologiekeuze ligt bij jullie, maar je moet een oplossing bekomen waarbij een eindgebruiker zonder code mee aan de slag kan - andere technologiestacks zijn toegestaan! 
   - Schema van de Data Warehouse-structuur;
   - Beknopte installatiehandleiding (hoe haal je realtime data op, hoe laad je alles in het DWH, hoe open je het dashboard);
   - Korte reflectie over datakwaliteit en de beperkingen van de realtime-momentopnames.

