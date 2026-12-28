# Google Play — store-gegevens Assistje

Alles wat je in de Play Console invult, afgeleid van wat de app (en de API van
vogels3) echt doet. Stand: december 2026, app 1.0.7 (privacyronde), `nl.assistje.app`.
Bouwen en tekenen: README → *Release (Android)*.

## Technische eisen (al geregeld in `android/`)

| Eis | Hoe |
| --- | --- |
| Target-API | `targetSdk = 36` (Android 16): verplicht voor nieuwe apps en updates sinds 31 aug 2026. `minSdk = 24`. |
| App Bundle | `flutter build appbundle --release --dart-define-from-file=env/prod.json` |
| Ondertekening | Uploadsleutel via `android/key.properties`; Play App Signing beheert de app-sleutel. |
| 16 KB-pagina's | Alle `.so`'s (libflutter, libapp, libdartjni, libdatastore_shared_counter) hebben LOAD-uitlijning ≥ 16 KB; `zipalign -c -P 16 -v 4` op de APK slaagt. |
| Edge-to-edge | Flutter tekent edge-to-edge; statusbalk-/navigatiebalkiconen volgen het app-thema (`systemBarsStyle` in `lib/app.dart`). |
| Voorspellend terug | `android:enableOnBackInvokedCallback="true"`. |
| Taal | Alleen `nl` (`localeFilters`, `res/xml/locales_config.xml`). |
| Back-up | Uit (`allowBackup=false` + `data_extraction_rules.xml`): het inlogtoken is versleuteld met een Keystore-sleutel die niet meegaat. |

### Toestemmingen in de release-manifest

| Toestemming | Waarvoor | Bron |
| --- | --- | --- |
| `POST_NOTIFICATIONS` | pushmeldingen (gevraagd na inloggen) | app |
| `INTERNET`, `ACCESS_NETWORK_STATE` | API, FCM | firebase_messaging |
| `WAKE_LOCK`, `com.google.android.c2dm.permission.RECEIVE` | FCM-berichten ontvangen | firebase_messaging |
| `VIBRATE` | trillen bij een melding | flutter_local_notifications |
| `nl.assistje.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | interne beveiliging van broadcast-receivers (geen gebruikersvraag) | androidx.core |

Geen opslag-, foto-, camera-, locatie-, contacten- of wekker-toestemmingen:
foto's en bestanden kiezen loopt via de systeemkiezer (Photo Picker /
Storage Access Framework). De Play Console vraagt daarom geen
*Photo and video permissions*-verklaring.

## Data safety

Algemeen:

- **Versleuteld onderweg:** ja (alleen HTTPS naar `assistje.nl`, FCM via Google).
- **Gegevens verwijderen:** ja, de gebruiker kan zijn account verwijderen
  (zie *Accountverwijdering*).
- **Inzage en export:** op verzoek via mail@assistje.nl, als JSON-bestand
  (vogels3 `php artisan privacy:export`). Geen knop in de app.
- **Bewaartermijnen:** zie *Bewaartermijnen* hieronder; ze staan ook op de
  privacypagina.
- **Gedeeld met derden:** nee. Google (Firebase Cloud Messaging) is een
  dienstverlener die meldingen bezorgt; dat telt volgens Play niet als
  "delen".
- **Geen** advertenties, analytics-SDK's van derden of crashrapportage in de app.
  Wel een eigen telling van de stappen van aanmelden en meedoen (zie
  App-activiteit).

Verzameld (alles: *verplicht voor de app-functionaliteit*, *niet optioneel*
tenzij vermeld, niet gedeeld, niet voor advertenties):

| Play-categorie | Gegevenstype | Wat precies | Doel |
| --- | --- | --- | --- |
| Persoonlijke info | Naam | naam van gebruiker en spelers | App-functionaliteit, Accountbeheer |
| Persoonlijke info | E-mailadres | inloggen met code/magic link | Accountbeheer, Communicatie |
| Persoonlijke info | Overige info | geboortedatum (optioneel), rugnummer, positie | App-functionaliteit |
| Gezondheid en fitness | Gezondheidsinfo | blessure-status (alleen ja/nee, optioneel). De speler zet hem zelf; de trainer alleen voor een speler zonder account. Zichtbaar voor trainers en spelers van het team, niet voor toeschouwers | App-functionaliteit |
| Foto's en video's | Foto's | profielfoto, teamlogo, schermafbeeldingen bij feedback (optioneel) | App-functionaliteit, Ondersteuning (feedback) |
| Bestanden en documenten | Bestanden | geïmporteerd speelschema/CSV, scoutingrapport (optioneel, trainers) | App-functionaliteit |
| Berichten | Overige in-app-berichten | teamberichten, feedback aan Assistje | App-functionaliteit, Ondersteuning |
| App-activiteit | Overige door gebruiker gemaakte content | aanwezigheid, opstellingen, wedstrijdstatistieken, diensten, afwezigheid (reden en vakantienotitie alleen voor de trainer en jezelf), boetes en spaarpot-bedragen | App-functionaliteit |
| App-activiteit | App-interacties | welke stappen van aanmelden en meedoen een bezoek bereikt, met sport, kanaal en platform; eigen server, zonder naam, adres, account of toestel-id; 400 dagen | Analyse |
| App-info en -prestaties | — | niet verzameld | — |
| Apparaat- of andere ID's | Apparaat-ID's | FCM-pushtoken en apparaatnaam (bij inloggen, voor "ingelogde apparaten") | App-functionaliteit (meldingen), Accountbeheer |

Niet verzameld: locatie, financiële gegevens (boetes/spaarpot zijn
teamadministratie, er gaat geen betaling via de app), contacten, agenda van het
toestel, audio, webgeschiedenis, zoekgeschiedenis, gezondheidsdata van
sensoren.

Invullen in Play Console › Data safety voor **App-activiteit → App-interacties**
(afhaak-telling, besluit 28-12-2026: opgeven, verplicht):

- Verzameld: **ja**. Gedeeld: **nee** (er gaat niets naar een derde partij).
- Tijdelijk verwerkt (*ephemeral*): **nee** (400 dagen bewaard).
- Verplicht of optioneel: **verplicht** (*required*); er is geen schakelaar.
- Doel: alleen **Analyse** (*Analytics*). Niet: app-functionaliteit,
  advertenties, personalisatie, fraudepreventie.
- Versleuteld onderweg: ja (HTTPS). Verwijderen op verzoek: ongewijzigd ja voor
  het account; de tellingen zijn niet aan een account te koppelen en dus niet per
  persoon te verwijderen; ze verdwijnen na 400 dagen.
- Play vraagt niet naar "gekoppeld aan identiteit"; dat het niet gekoppeld is,
  staat in de privacyverklaring.

Let op bij wijzigingen: komt er analytics, crashrapportage of een nieuwe
toestemming bij, pas dan dit formulier én deze tabel aan, en
`ios/Runner/PrivacyInfo.xcprivacy` en het label in `app-store.md`.

**IP-adressen:** de server bewaart ze 14 dagen in zijn logs (beveiliging,
storingen); de app zelf verzamelt ze niet. Bewust niet in dit formulier
opgenomen (keuze dec. 2026, zie vogels3 `docs/privacy/dpia.md`).

### Toestemming en voorwaarden

- Een trainer verklaart bij team aanmaken, speler toevoegen en CSV-import dat hij
  toestemming heeft van de spelers, of bij spelers onder de 16 van hun ouders.
  vogels3 legt dat vast (`consent_records`: wie, wanneer, welke speler of hoeveel).
- Iedereen accepteert na inloggen eenmalig de voorwaarden en de privacyverklaring
  (`users.terms_version`), opnieuw bij een nieuwe versie.

## Bewaartermijnen

Bron: vogels3 `App\Support\Retention` en `routes/console.php` (`privacy:prune`).

| Gegevens | Termijn |
| --- | --- |
| Account, teamlidmaatschap | zolang het account bestaat |
| Spelersprofiel, aanwezigheid, statistieken, teamkas | zolang het team de app gebruikt (teamadministratie) |
| Verwijderde speler | na 30 dagen een neutrale naam ("Oud-speler"); geboortedatum, blessure en redenen weg |
| App-inlog (token) | vervalt na 90 dagen zonder gebruik |
| Websessie | 30 dagen |
| Inloglinks | een dag na verlopen weg; geen IP-adres meer |
| Meldingen in de app | gelezen na 14 dagen, ongelezen na 90 dagen |
| Feedback (met screenshot) | 12 maanden na het laatste bericht |
| Aanvragen via site/aanmelden | na 12 maanden zonder naam, adres en bericht |
| Tellingen van aanmelden en meedoen (`signup_steps`) | 400 dagen (`model:prune`) |
| Serverlogs | 14 dagen |
| Backups | ongeveer 4 maanden |

## Accountverwijdering

Play eist een pad **in de app** én een **webadres** waar je verwijdering kunt
aanvragen zonder de app.

- **In de app: bestaat.** Profiel → *Account* → *Verwijderen* (typen ter
  bevestiging) → `DELETE /api/v1/profile`. Account, foto, inlogsessies,
  apparaten en meldingen gaan direct weg. Het spelersprofiel blijft als
  teamadministratie bij het team (naam, rugnummer, aanwezigheid, statistieken),
  zonder geboortedatum, blessure, redenen en vakantienotities. Vermeld dat in het
  formulier als "sommige gegevens blijven bewaard": de naam is daarbij **niet**
  geanonimiseerd, dus schrijf dat er ook niet.
- **Web, zonder in te loggen:** `https://login.assistje.nl/account-verwijderen`
  (vogels3; ook genoemd in het privacybeleid). Die URL vul je in bij *Data safety → Gegevensverwijdering*.

## Privacybeleid

`https://login.assistje.nl/privacy` (vogels3, de volledige verklaring). In de
app: Profiel → Privacybeleid (`PrivacyLinkCard`, `LegalLinks.privacy`). Vul die
URL in bij de store-vermelding en bij *Data safety*. `https://assistje.nl/privacy`
op de site is een samenvatting die ernaar verwijst; die mag blijven bestaan,
maar de stores wijzen naar de volledige.

## Doelgroep en contentclassificatie

- **Doelgroep:** 13 jaar en ouder (aanvinken: 13–15, 16–17, 18+). De app is
  voor teams; jeugdteams worden beheerd door trainers/ouders. Kies **niet**
  "jonger dan 13": dan valt de app onder het Families-beleid (strengere eisen
  aan SDK's en advertenties) en zijn magic-link-mails aan kinderen lastig te
  verantwoorden. Spelers onder de 13 staan als speler in de app zonder eigen
  account (de trainer of een ouder beheert ze).
- **Spreekt de app kinderen aan?** Nee (zakelijke vormgeving, geen spel).
- **Contentclassificatie (IARC-vragenlijst):** categorie *Utility,
  Productivity, Communication or Other*. Geen geweld, seks, grof taalgebruik,
  gokken of drugs. **Wel**: gebruikers kunnen met elkaar communiceren
  (teamberichten, reacties op live-wedstrijden) → "Users can interact"; geen
  locatie delen; geen digitale aankopen. Verwacht resultaat: PEGI 3 / IARC 3+
  met de melding "Users interact".
- **Advertenties:** nee. **In-app-aankopen:** nee.
- **Nieuws-app:** nee. **Overheidsapp:** nee. **Gezondheidsapp:** nee (de
  blessure-status is een teamnotitie, geen medische functie).

## Store-vermelding (nl-NL)

**Naam (≤ 30):** Assistje

**Korte beschrijving (≤ 80):**

> De teamapp voor amateurteams: agenda, aanwezigheid, opstelling en meer.

**Volledige beschrijving (≤ 4000):**

> Assistje is de teamapp voor amateurteams. Trainers, spelers en ouders zien
> in één app wie er komt, wie er speelt en wie wat doet.
>
> **Agenda en aanwezigheid**
> Wedstrijden, trainingen en activiteiten op een rij. Meld je met één tik aan
> of af, en zie meteen wie er zijn. Vaste afwezigheid en vakanties geef je één
> keer door.
>
> **Opstelling en live wedstrijd**
> Zet de opstelling klaar op het veld, houd tijdens de wedstrijd de stand,
> doelpunten en wissels bij, ook bij verlenging en strafschoppen. Wie niet
> kan kijken volgt de wedstrijd live.
>
> **Diensten**
> Rijden, wassen, fluiten, bardienst: plan diensten en zie wie aan de beurt
> is.
>
> **Statistieken en ranglijsten**
> Doelpunten, assists, speelminuten, man van de wedstrijd en de stand in de
> poule.
>
> **Team regelen**
> Teamberichten, afspraken, boetepot en spaarpot, het rad voor eerlijke
> beurten, en uitnodigen via een teamlink.
>
> **Meldingen**
> Een seintje als er iets verandert, alleen voor wat jij belangrijk vindt.
>
> Inloggen gaat met je e-mailadres, zonder wachtwoord. Assistje werkt voor
> voetbal, hockey, volleybal en andere teamsporten.

(Pas de sportenlijst aan als die niet klopt; claim geen functies die de app
niet heeft.)

**Categorie:** Sport. **Tags:** teambeheer, sportclub.
**Contact:** e-mailadres en website (`https://assistje.nl`) verplicht.

## Graphics

| Wat | Eis | Bestand |
| --- | --- | --- |
| App-icoon | 512×512, 32-bit PNG, ≤ 1 MB | `docs/store/android/icon-512.png` |
| Feature graphic | 1024×500, JPEG of 24-bit PNG (geen alfa) | `docs/store/android/feature-graphic-1024x500.png` |
| Telefoon-screenshots | 2–8 stuks, 16:9 of 9:16, 320–3840 px; ≥ 4 van ≥ 1080 px voor aanbevelingen | `docs/store/android/phone/01…07-*.png` (7 × 1080×1920) |
| Tablet-screenshots (7"/10") | optioneel, alleen als je tablets wilt aanbevelen | — |

Alles wordt gegenereerd uit de echte app (Android-gedrag, demoteam). Zie
`docs/store/README.md` voor het opnieuw maken en de ontwerpkeuzes.

## Clubwapen als app-icoon

Het app-icoon wisselt automatisch naar het wapen van de club van het actieve
team: per club een uitgeschakelde `activity-alias` met het wapen in de build
(module `android/club_icons`, `tool/app_icons.dart`), waarvan
`AppIconChannel.kt` er één aanzet. Daar is geen toestemming of verklaring voor
nodig. Zie README → *App-iconen*.

## App Links

`assetlinks.json` (vogels3, `ANDROID_SHA256_FINGERPRINTS` in `.env`) moet de
SHA-256 van de **app-ondertekeningssleutel van Play** bevatten (Play Console →
*Testen en releasen → App-integriteit*), anders openen links naar
`assistje.nl` de browser i.p.v. de app. Voeg ook de uploadsleutel toe voor
interne test-builds.
