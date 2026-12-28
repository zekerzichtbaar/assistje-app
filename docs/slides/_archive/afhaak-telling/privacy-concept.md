# Concept: privacytekst, DPIA en store-labels voor de afhaak-telling

**Status: concept, nog niet nagekeken en niet live.** Niets hiervan staat al in de echte bestanden. De echte
privacyverklaring (vogels3 `resources/js/Pages/Legal/Privacy.tsx`), de DPIA (vogels3 `docs/privacy/dpia.md`), de
storedocs (assistje-app `docs/store/app-store.md`, `docs/store/google-play.md`) en het privacy-manifest
(`ios/Runner/PrivacyInfo.xcprivacy`) zijn **niet** gewijzigd. Pas ze pas aan na het nakijken, en zet ze tegelijk live
met de server- en appversie die de telling bevat.

Bronnen (stand 28 december 2026): vogels3 branch `afhaak-telling` (`app/Services/StepFlow.php`, `SignupFlow`,
`JoinFlow`, de migraties `2026_10_20_100000_create_signup_steps_table.php` en
`2026_12_28_100000_add_flow_and_platform_to_signup_steps_table.php`, `docs/api/v1/flow-steps.md`) en assistje-app
`lib/core/telemetry/flow_steps.dart`.

## 0. Wat de telling feitelijk doet (de basis voor alle teksten)

| Vraag | Antwoord |
| --- | --- |
| Wat wordt geteld | Hoe ver een bezoek komt in **zelf een team aanmelden** (geopend → sport → club → team → naam en e-mail → aangemaakt, plus "andere sport aangevraagd") en **meedoen via de teamlink** (link geopend → naam gekozen → adres ingevuld of overgeslagen → doet mee). Op het web en in de app. |
| Wat staat er per rij | `flow` (aanmelden/meedoen), `step`, `sport` (een van de vier, of leeg), `channel` (de al ingedeelde herkomst, bijv. "Instagram-advertentie", "Onbekend" of bij meedoen altijd "Teamlink"), `platform` (`web`/`ios`/`android`), `reached_at` (tijdstip), `session_hash`. |
| Wat staat er **niet** | Geen naam, e-mailadres, IP-adres, account/user_id, team, toestel-id, reclame-id, appversie, ruwe UTM-waarden of iets wat iemand intypt. |
| Wat houdt een bezoek samen | Een willekeurige bezoek-id. In de app: 32 willekeurige tekens per keer dat het scherm opent, alleen in het geheugen, weg als het scherm sluit, nergens bewaard en aan niets gekoppeld. Op het web: een willekeurige id in de bestaande (functionele) sessie. De server schrijft hem alleen weg als HMAC-SHA256 met de geheime app-sleutel; hij dient er alleen voor dat één bezoek een stap één keer telt. |
| Hoe lang | 400 dagen (`SignupStep::KEEP_DAYS`), daarna elke nacht weg via `model:prune` (04:20). |
| Wie ziet het | Alleen de beheerders in de eigen beheerconsole (`/admin/activatie`), als aantallen en percentages per stap, per sport, kanaal en platform. |
| Derden | Geen. Geen SDK, geen extern analysebedrijf; alles op de eigen server bij Hetzner (EU). |
| Wat de app verstuurt | `POST /api/v1/flow-steps` met `flow`, `step`, `visit`, `platform`, eventueel `sport` en (alleen bij aanmelden) de herkomst uit de winkellink. Zonder inlogtoken. Zoals elk verzoek komt het met een IP-adres binnen; dat gebruikt de server alleen kort voor de rate limit (120 per minuut, in de cache) en het wordt niet bij de telling opgeslagen. |
| Gevolg voor de gebruiker | Geen: de melding is fire-and-forget; mislukt hij, dan telt de stap gewoon niet. |

## 1. Privacyverklaring (`resources/js/Pages/Legal/Privacy.tsx`)

Vier plekken veranderen. De rest van de verklaring klopt nog (er komt geen cookie, geen derde partij en geen tracking
bij).

### 1a. Sectie 2 "Welke gegevens we verwerken" — laatste bullet vervangen

Nu: *"Een team aanmelden: … De stappen van het aanmeldformulier tellen we zonder naam, adres of IP-adres."*

Voorstel (de bullet "Een team aanmelden" ongewijzigd laten tot en met de zin over het kanaal, de laatste zin
weghalen) en daarna een **nieuwe bullet**:

```tsx
<li>
    <strong>Hoe ver nieuwe gebruikers komen:</strong> als je een team aanmeldt of via een teamlink
    meedoet, op de website of in de app, tellen we welke stappen van dat formulier je bereikt
    (bijvoorbeeld &lsquo;club gekozen&rsquo; of &lsquo;naam gekozen&rsquo;), met de sport, het kanaal
    waarlangs je kwam en of het op het web, iOS of Android was. We bewaren daarbij geen naam,
    e-mailadres, IP-adres, account, team of toestel-id. Om een stap maar één keer te tellen
    krijgt elk bezoek een willekeurig nummer dat niets over jou zegt; we slaan het alleen
    versleuteld op, en de app bewaart het niet na het bezoek.
</li>
```

### 1b. Sectie 4 "Waarom we dat doen" — bullet "Verbeteren" vervangen

```tsx
<li>
    <strong>Verbeteren</strong> (welke kanalen nieuwe teams opleveren, hoeveel teams actief
    worden, en bij welke stap van aanmelden of meedoen mensen afhaken): ons gerechtvaardigd
    belang. Dat doen we met onze eigen database, zonder trackingscripts of analysediensten
    van derden. We kijken alleen naar aantallen, nooit naar wat één persoon doet; dat geldt
    ook voor jongeren onder de 16.
</li>
```

### 1c. Sectie 7 "Cookies en tracking" — één zin toevoegen aan het eind

```tsx
Ook de app bevat geen analyse- of advertentiesoftware van derden en gebruikt geen
reclame-id; de telling uit sectie 2 doen we zelf, zonder iets op je toestel te bewaren.
```

### 1d. Sectie 8 "Hoe lang we gegevens bewaren" — bullet vervangen

Nu: *"Stappen van het aanmeldformulier: 400 dagen."*

```tsx
<li>
    <strong>Tellingen van de stappen van aanmelden en meedoen:</strong> 400 dagen, daarna
    worden ze automatisch verwijderd.
</li>
```

### 1e. Mee te wijzigen

- `config/legal.php` → `privacy_updated_at` op de datum van livegang (nu `2026-12-09`).
- Docblock bovenaan `Privacy.tsx`: een punt 6 toevoegen, bijv. *"6. De afhaak-telling (`signup_steps`, StepFlow)
  staat op de store-labels als 'Productinteractie / App-interacties, niet gekoppeld, doel analytics'. Geen
  toestemmingsvraag: alleen aantallen, geen derde partij, niets op het toestel (keuze dec. 2026)."*
- Vraag voor jou: is dit een **grote wijziging** waarvoor gebruikers de verklaring opnieuw moeten accepteren (sectie
  11, `users.terms_version`)? Mijn inschatting: nee — er komt geen nieuwe categorie persoonsgegevens of partij bij,
  het verruimt een telling die er al stond. Dan volstaat de datum bijwerken.
- De samenvatting op de website (`https://assistje.nl/privacy`, CMS in `~/Sites/assistje`) heb ik niet kunnen lezen;
  kijk of daar "geen analytics" of iets vergelijkbaars staat dat niet meer klopt.

## 2. DPIA (`docs/privacy/dpia.md`)

Voorstel om in te voegen. "Stand" bovenaan bijwerken naar de datum van livegang.

### 2a. Onder "Wat er gebeurt" een bullet toevoegen

```markdown
- **Afhaak-telling (sinds <datum>):** per stap van aanmelden en meedoen (web en
  app) een rij in `signup_steps`: flow, stap, sport, kanaal, platform, tijdstip
  en een HMAC van een willekeurige bezoek-id. Geen naam, adres, IP, account,
  team of toestel. Doel: zien waar nieuwe gebruikers afhaken. Grondslag:
  gerechtvaardigd belang. Bewaard 400 dagen (`SignupStep::KEEP_DAYS`,
  `model:prune`). Alleen zichtbaar als aantallen in de beheerconsole.
```

En bij **Grondslag** "gerechtvaardigd belang (beveiliging, backups)" wijzigen in
"gerechtvaardigd belang (beveiliging, backups, tellingen voor verbetering)".

### 2b. Rijen voor de tabel "Risico's en maatregelen"

```markdown
| Telling wordt toch tracking per persoon | Geen account, naam, adres, IP, team of toestel-id in de rij. De bezoek-id is willekeurig, per keer dat het scherm opent, staat in de app alleen in het geheugen en wordt alleen als HMAC (met de geheime app-sleutel) opgeslagen. Niet te koppelen aan een account of aan een volgend bezoek. De console toont alleen aantallen per stap. |
| Jongeren onder de 16 in de telling | Er wordt niets per persoon vastgelegd of getoond, alleen aantallen per stap; geen profilering. |
| Herleiden via het IP van het verzoek | Het IP wordt niet bij de telling opgeslagen; alleen de rate limiter gebruikt het, één minuut in de cache. *Controleren:* staat er een access-log aan (nginx/Forge), dan staat daar 14 dagen een regel "IP X deed een POST op /api/v1/flow-steps" (zonder body, dus zonder stap). Dat valt onder de bestaande logtermijn; desgewenst die route uitzonderen van de access-log. |
| Kleine aantallen in een segment (bijv. één sport via één kanaal) | Een rij bevat niets over wie het was; ook een segment van 1 zegt alleen "iemand kwam tot stap X". Alleen beheerders zien de console. |
| Valse of overmatige meldingen vertekenen de cijfers | Rate limit (120/min app, 60/min web), botfilter op User-Agent, alleen bekende stappen en waarden; een stap telt één keer per bezoek. Geen privacyrisico, wel een kwaliteitsrisico. |
| Telling laat de flow mislukken | De app wacht nooit op de melding; de server geeft altijd 204 en vangt fouten bij het wegschrijven af. |
| Gegevens blijven onnodig lang staan | 400 dagen, nachtelijk `model:prune`. Lang genoeg om seizoenen (aug/sep vs. jan) te vergelijken. |
```

### 2c. Conclusie aanvullen

```markdown
De afhaak-telling (dec. 2026) verandert die afweging niet: alleen aantallen,
zonder iets dat naar een persoon of toestel wijst, op de eigen server, zonder
derde partij en zonder iets op het toestel te bewaren. Een toestemmingsvraag is
daarom niet nodig (gerechtvaardigd belang). Wel staat de app nu niet meer op
"geen analytics" in de store-labels.
```

Ook de laatste zin van de bestaande conclusie ("… geen tracking of advertenties") blijft juist.

## 3. Store-labels

Nu staat overal "geen analytics": `docs/store/app-store.md` (*Niet verzameld: … gebruiksgegevens en analytics*),
`docs/store/google-play.md` (*Geen advertenties, analytics-SDK's of crashrapportage* en *App-info en -prestaties: niet
verzameld*) en het commentaar in `ios/Runner/PrivacyInfo.xcprivacy`. Met de telling verstuurt de app gegevens over
hoe iemand de app gebruikt naar onze server, die ze 400 dagen bewaart. Dat is in beide winkels "verzamelen".

### 3a. App Store Connect — App Privacy

| Vraag | Antwoord nu | Nieuw antwoord |
| --- | --- | --- |
| Verzamelt u gegevens? | Ja | Ja (ongewijzigd) |
| Gegevenstype erbij | — | **Gebruiksgegevens → Productinteractie** (*Usage Data → Product Interaction*): "app launches, taps, clicks, scrolling information … or other information about how the user interacts with the app" |
| Doel | — | **Analyse** (*Analytics*). Niet: app-functionaliteit, advertenties of personalisatie. |
| Gekoppeld aan de identiteit van de gebruiker? | — | **Nee** (*Data Not Linked to You*): geen account, geen toestel-id, de bezoek-id is willekeurig per bezoek en wordt niet aan iets gekoppeld. Apple eist daarvoor ook dat je het later niet alsnog koppelt; dat is zo. |
| Gebruikt om te volgen (tracking)? | Nee | **Nee**: niets wordt met gegevens van andere bedrijven gecombineerd of gedeeld. Geen ATT-vraag nodig. |
| Diagnostiek / andere gebruiksgegevens | Niet verzameld | Ongewijzigd niet verzameld. |

Op de productpagina komt er dan een tweede blok bij: *"Gegevens die niet aan jou zijn gekoppeld: Gebruiksgegevens"*.

**Valt het onder de uitzondering ("optionele openbaarmaking")?** Apple laat je gegevens weglaten als ze aan **alle**
voorwaarden voldoen: niet voor tracking, niet voor advertenties, zelden verzameld, níet de hoofdfunctie, **optioneel
voor de gebruiker én bij het verzamelen duidelijk in beeld met de naam van de gebruiker erbij** (bijv. een
feedbackformulier). De telling gebeurt automatisch en staat niet in beeld, dus die uitzondering geldt **niet**.
Advies: opgeven.

**Privacy-manifest** (`ios/Runner/PrivacyInfo.xcprivacy`) — tegelijk met het label aanpassen; voorstel voor een extra
item in `NSPrivacyCollectedDataTypes`:

```xml
<dict>
	<key>NSPrivacyCollectedDataType</key>
	<string>NSPrivacyCollectedDataTypeProductInteraction</string>
	<key>NSPrivacyCollectedDataTypeLinked</key>
	<false/>
	<key>NSPrivacyCollectedDataTypeTracking</key>
	<false/>
	<key>NSPrivacyCollectedDataTypePurposes</key>
	<array>
		<string>NSPrivacyCollectedDataTypePurposeAnalytics</string>
	</array>
</dict>
```

En het commentaar bovenin aanpassen naar: "geen analytics- of advertentie-SDK van derden; wel een eigen telling van
de stappen van aanmelden en meedoen (niet gekoppeld, geen tracking)". `NSPrivacyTracking` blijft `false`,
`NSPrivacyTrackingDomains` leeg.

Tekst voor `docs/store/app-store.md`, sectie *App-privacy*: na de tabel toevoegen

```markdown
**Niet gekoppeld aan de gebruiker** (doel *Analyse*, niet om te volgen):

| Apple-categorie | Type |
| --- | --- |
| Gebruiksgegevens | Productinteractie (welke stappen van aanmelden en meedoen een bezoek bereikt; eigen server, zonder account of toestel-id) |
```

en de zin *"Niet verzameld: …, diagnostiek, gebruiksgegevens en analytics."* wijzigen in *"Niet verzameld: locatie,
financiële info, browse- of zoekgeschiedenis, diagnostiek, en analytics-SDK's van derden."*

### 3b. Google Play Console — Data safety

| Vraag | Antwoord nu | Nieuw antwoord |
| --- | --- | --- |
| Verzamelt of deelt de app gegevens van de vereiste typen? | Ja | Ja (ongewijzigd) |
| Gegevenstype erbij | — | **App-activiteit → App-interacties** (*App activity → App interactions*: "information about how users interact with the app, e.g. the number of page visits or sections tapped") |
| Verzameld / gedeeld | — | **Verzameld**, **niet gedeeld** (er gaat niets naar een derde partij). |
| Wordt het tijdelijk verwerkt (*ephemeral*)? | — | **Nee** (400 dagen bewaard). |
| Verplicht of optioneel? | — | **Verplicht** (*required*): de gebruiker kan het niet uitzetten. Zie vraag U2 hieronder. |
| Doel | — | **Analyse** (*Analytics*). Niet: app-functionaliteit, advertenties, personalisatie, fraudepreventie. |
| Versleuteld onderweg | Ja | Ja (HTTPS). |
| Verwijderen op verzoek | Ja | Ongewijzigd ja voor het account. De tellingen zijn niet aan een account te koppelen en dus niet per persoon te verwijderen; ze verdwijnen na 400 dagen. |

Play heeft geen vraag "gekoppeld aan identiteit"; "niet gekoppeld" kan in de toelichting/privacyverklaring.
**Uitzondering?** Play kent een uitzondering voor **tijdelijke verwerking** (alleen in het geheugen, niet langer bewaard
dan het verzoek) — dat geldt hier niet. "Geanonimiseerde gegevens" zijn in Play een uitzondering op **delen**, niet op
**verzamelen**. Advies: opgeven.

Tekst voor `docs/store/google-play.md`, sectie *Data safety*:

- de regel *"**Geen** advertenties, analytics-SDK's of crashrapportage in de app."* →
  *"**Geen** advertenties, analytics-SDK's van derden of crashrapportage in de app. Wel een eigen telling van de
  stappen van aanmelden en meedoen (zie App-activiteit)."*
- een rij in de tabel:

```markdown
| App-activiteit | App-interacties | welke stappen van aanmelden en meedoen een bezoek bereikt, met sport, kanaal en platform; eigen server, zonder naam, adres, account of toestel-id; 400 dagen | Analyse |
```

- in de tabel *Bewaartermijnen*: een regel *"Tellingen van aanmelden en meedoen (`signup_steps`) | 400 dagen
  (`model:prune`)"* (staat er nu niet; ook de bestaande webtelling ontbrak daar).
- de zin *"Let op bij wijzigingen: komt er analytics, …"* laten staan; hij is precies voor dit geval.

### 3c. Onzekerheden — vragen voor jou

- **U1. Opgeven of weglaten?** Mijn advies is opgeven in beide winkels (zie de afwegingen hierboven). Weglaten met
  het argument "anoniem" kan bij een review of klacht als onjuist label worden gezien; opgeven als "niet gekoppeld,
  analyse" kost alleen een extra regel op de productpagina.
- **U2. Optioneel maken?** In Play kun je "optioneel" alleen kiezen als de gebruiker het kan weigeren. Er is (bewust,
  Non-goal) geen schakelaar; dus "verplicht". Wil je later een schakelaar "Help Assistje verbeteren" in het profiel,
  dan kan het label naar "optioneel" — maar dan moet de app de keuze bewaren, en de telling zit juist vóór er een
  account is.
- **U3. Valt het onder de cookiebepaling (Telecommunicatiewet 11.7a)?** De app slaat niets op het toestel op en leest
  er niets uit (de bezoek-id bestaat alleen in het geheugen); op het web komt er geen cookie bij (de id staat in de
  bestaande, noodzakelijke sessie). Mijn inschatting: geen toestemming nodig, en analytische metingen met weinig
  privacy-impact zijn in Nederland sowieso vrijgesteld. Graag laten nakijken.
- **U4. Herkomst bij aanmelden in de app.** De app stuurt de herkomst uit de winkellink (Play Install Referrer / de
  link waarmee de app opende) mee; de server bewaart alleen het ingedeelde kanaal (bijv. "Instagram-advertentie"),
  niet de ruwe waarden. Dat gebeurde al bij `POST /signup` en staat al in de verklaring ("via welk kanaal"); het is
  geen reclame-id. Wel goed om te weten bij het label.
- **U5. Access-log op de server.** Zie de DPIA-rij "Herleiden via het IP van het verzoek": controleren of nginx een
  access-log bijhoudt voor dit domein.

## 4. Checklist voor jou

1. **Nakijken** (eventueel door een jurist/privacykenner): sectie 1 (teksten), 2 (DPIA) en 3 (labels), plus de vragen
   U1–U5.
2. **Plakken in vogels3** (branch `afhaak-telling` of later): `Privacy.tsx` (1a–1d en het docblock), `config/legal.php`
   `privacy_updated_at`, `docs/privacy/dpia.md` (2a–2c). Daarna `npx tsc --noEmit` en `npm run build`.
3. **Plakken in assistje-app**: `ios/Runner/PrivacyInfo.xcprivacy` (3a), `docs/store/app-store.md` (3a),
   `docs/store/google-play.md` (3b).
4. **Website-samenvatting** `assistje.nl/privacy` nalopen op "geen analytics".
5. **Server live**: vogels3 `afhaak-telling` committen, mergen en deployen; de migratie
   `2026_12_28_100000_add_flow_and_platform_to_signup_steps_table` draait mee. Daarna `/admin/activatie` bekijken en
   één keer aanmelden en meedoen op het web doorlopen.
6. **Privacyverklaring live** tegelijk met (of vóór) de server: de webtelling van meedoen begint direct na de deploy.
7. **Store-labels bijwerken** in App Store Connect (App Privacy) en Play Console (Data safety) **vóór of tegelijk met**
   het indienen van de appversie met de telling. Apple's label hoort bij de app, niet bij één versie: pas het aan
   zodra de versie met de telling naar review gaat. Play controleert het formulier bij het indienen.
8. **App live**: assistje-app `app-improvements` committen, bouwen (TestFlight / Play intern), op een toestel één keer
   aanmelden en meedoen doorlopen en in `/admin/activatie` kijken of de rijen "App (iOS)" en "App (Android)" vullen.

## 5. Besluiten en uitzoekwerk (28-12-2026)
- **U1:** opgeven in beide winkels, als "analyse, niet gekoppeld aan de gebruiker" (besluit gebruiker).
- **U2:** geen schakelaar; label "verplicht" (besluit gebruiker).
- **U3 (uitgezocht, geen juridisch advies):** de AP schrijft dat voor analytische cookies geen toestemming nodig is als je ze
  alleen gebruikt om bezoekers te tellen, de gegevens niet gebruikt om bezoekers anders te behandelen, en ze niet koppelt aan
  advertentiediensten. Bezoekers moeten wel geïnformeerd worden en bezwaar kunnen maken. De telling voldoet daaraan: alleen
  aantallen per stap, geen advertentiediensten, niets op het toestel bewaard, uitleg in de privacyverklaring (sectie 1).
  **Toevoegen aan de privacytekst:** een zin dat je bezwaar kunt maken via het contactadres, met de uitleg dat er niets per
  persoon bewaard wordt. Bronnen: AP-pagina "Cookies" (vraag over analytische cookies), art. 11.7a Telecommunicatiewet.
- **U5 (gecontroleerd in Forge, 28-12):** de nginx-config van assistje.nl (algemeen en domein) bevat geen `access_log`-regel,
  en het serverbrede "Nginx Access"-log in Forge › Observe › Logs is leeg, ook direct na een testverzoek naar https://assistje.nl/
  (200). Conclusie: er wordt voor deze site geen access-log met IP-adressen bijgehouden (Forge-standaard `access_log off`).
  Nginx Error en het Laravel-log kunnen bij fouten wel een IP bevatten; dat is los van de telling. Niets gewijzigd in Forge.

## 6. Verwerkt (28-12)
Teksten uit sectie 1–3 en de besluiten uit sectie 5 staan nu in de echte bestanden (niet gecommit, niet live).

**vogels3** (branch `afhaak-telling`):
- `resources/js/Pages/Legal/Privacy.tsx`: 1a (laatste zin weg, nieuwe bullet), 1b (plus de bezwaarzin uit U3: bezwaar via
  het contactadres; er wordt niets per persoon bewaard, dus tellingen zijn niet aan iemand te koppelen of los te
  verwijderen en verdwijnen na 400 dagen), 1c, 1d en punt 6 in het docblock.
- `config/legal.php`: `privacy_updated_at` → `2026-12-28`. `terms_version` ongewijzigd (geen grote wijziging, zie 1e).
- `docs/privacy/dpia.md`: stand 28 december 2026, 2a, 2b (de IP-rij met de uitkomst van U5 in plaats van "controleren";
  de bewaarrij heet "Tellingen blijven onnodig lang staan" omdat "Gegevens …" al bestond) en 2c.
- Gecontroleerd: `npx tsc --noEmit` en `npm run build` (0); in een schone worktree `AccountDeletionTest`, `RobotsTagTest`,
  `ConsentAndTermsTest` (met `SignupTest` voor de helper): 41 geslaagd (0).

**assistje-app** (branch `app-improvements`):
- `ios/Runner/PrivacyInfo.xcprivacy`: item Productinteractie (niet gekoppeld, geen tracking, doel Analytics) en het
  commentaar bovenin. `plutil -lint`: OK.
- `docs/store/app-store.md`: blok "Niet gekoppeld aan de gebruiker", de invulantwoorden uit 3a en de zin "Niet verzameld".
- `docs/store/google-play.md`: regel over analytics-SDK's, rij App-activiteit › App-interacties, de invulantwoorden uit 3b
  en de regel in *Bewaartermijnen*.
- Geen Android-bestand nodig: Data safety bestaat alleen in de Play Console.

**Nog handmatig:**
1. **App Store Connect › App Privacy** (vóór of tegelijk met het indienen van de versie met de telling): gegevenstype
   *Gebruiksgegevens → Productinteractie* toevoegen, doel alleen *Analyse*, *niet gekoppeld*, *niet om te volgen*.
   Daarna publiceren.
2. **Play Console › Data safety** (bij het indienen van de versie met de telling): *App-activiteit → App-interacties*,
   verzameld, niet gedeeld, niet tijdelijk, verplicht, doel *Analyse*. Opslaan en ter beoordeling indienen.
3. De samenvatting op `https://assistje.nl/privacy` (CMS in `~/Sites/assistje`) nalopen op "geen analytics".
4. De privacyverklaring gaat live met de server-deploy van `afhaak-telling` (checklist punt 5–6); de app-wijzigingen
   met de appversie die de telling bevat (punt 7–8).
