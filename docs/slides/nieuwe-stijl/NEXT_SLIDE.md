# Next slice — nieuwe-stijl

Read `docs/slides/nieuwe-stijl/OVERVIEW.md` first — it's the north star and guardrail.
(`docs/slides/nieuwe-stijl/PROGRESS.md` does not exist yet; this is the first slice.)

## This slice
Het fundament: de schakelaar en de basiswidgets, zodat elke volgende slice alleen nog
schermen hoeft om te bouwen.

1. `design` op het `Team`-model (`lib/core/session/models/team.dart`, `@Default('classic')`,
   codegen draaien) en een provider die de vormgeving van het **actieve** team geeft.
2. Een `ThemeExtension` voor de vormgeving (bijv. `AssistjeDesign` met `isNext` plus de
   stickertokens: inkt `#0c120d`, harde schaduw, ronding 12/20, gekozen-tinten), ingehangen
   in `app_theme.dart` naast `AssistjeTokens`. Plus een debug-override (alleen in debug)
   om `next` te forceren zolang de backend nog geen `design` levert.
3. Archivo Black en Archivo Narrow (600, 700) als OFL-assets in `assets/fonts/` en
   `pubspec.yaml`.
4. `next`-varianten van de basiswidgets, letterlijk naar de web-bron
   (`~/Sites/vogels3`, commit `6c4c70f0`): knoppen uit `resources/js/lib/buttonStyles.ts`
   + `Button.tsx`/`PrimaryButton.tsx` (in `lib/core/widgets/app_buttons.dart`), schakelaar
   (`Toggle.tsx`), segmenten (`TabPills.tsx`), ronde plusknop (`AddButton.tsx`), en een
   nieuwe instellingengroep/-rij (`SettingsGroup.tsx`).
5. Besluit over de icoonset (`Glyph.tsx`: SVG-assets of CustomPainter) en leg het vast
   in PROGRESS.md; bouw er nog niet alle iconen mee.

## Scope boundaries
- Do: model + provider + extensie + fonts + basiswidgets + tests voor beide vormgevingen.
- Don't: schermen ombouwen (agenda, wedstrijd, profiel, shell) — dat zijn de volgende
  slices. Niets aan `classic` veranderen.

## Done when
- `flutter analyze` schoon, `flutter test` groen.
- Widgettests tonen voor elke basiswidget het verschil classic ↔ next (rand, schaduw,
  ronding, kleuren), en dat een teamwissel de vormgeving omzet.
- Met de debug-override op `next` zie je op een bestaand scherm de nieuwe knoppen en
  schakelaars; met `classic` is niets veranderd.

When finished, run `/handoff` to record progress and write the next slice.
