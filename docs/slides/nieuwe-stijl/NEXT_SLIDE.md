# Next slice — nieuwe-stijl

Read `docs/slides/nieuwe-stijl/OVERVIEW.md` and `PROGRESS.md` first.

## Eerst
Op een machine met Flutter: `dart run build_runner build --delete-conflicting-outputs`
(hoort geen diff te geven op de met de hand bijgewerkte freezed/json-bestanden: team, agenda,
event-detail, live) en de app op een iOS- en Android-toestel nalopen naast de webapp.

## This slice — opruimen
- Bekende gaten uit PROGRESS (slice 2) dichten.
- Per feature de tests naar `design: AppDesign.next` zetten en de klassieke tak weghalen;
  tot slot `AppDesign.classic` en de `design`-parameters in de testhelpers.

## Done when
- Geen `isNextOf`-vertakkingen meer; `flutter analyze` schoon, `flutter test` groen.
