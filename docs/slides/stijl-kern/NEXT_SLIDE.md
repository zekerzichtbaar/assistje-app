# Next slice — stijl-kern

Read `docs/slides/stijl-kern/OVERVIEW.md` first — it's the north star and guardrail.
(`docs/slides/stijl-kern/PROGRESS.md` does not exist yet; this is the first slice.)

## This slice — de klassieke tak opruimen
De app is altijd `AppDesign.next` (besluit 4 december 2026, zie
`docs/slides/nieuwe-stijl/OVERVIEW.md`). Toch zitten er nog ±83 bestanden met
`isNextOf`/`isNext`/`AppDesign.classic`-vertakkingen in `lib/`, plus de
`design:`-parameter in de testhelpers. Haal de klassieke tak overal weg, zodat fase 1
(fundament) maar één stijl hoeft aan te passen.

Dit is de opruimslice uit `docs/slides/nieuwe-stijl/NEXT_SLIDE.md`. Lees ook de "Bekende
gaten" onderaan `docs/slides/nieuwe-stijl/PROGRESS.md`, maar dicht in deze slice alleen wat
nodig is voor het opruimen.

## Scope boundaries
- Do: per feature de tests op `next` zetten, de klassieke tak verwijderen, de `next`-code
  als enige pad houden (zonder gedrag of vorm te veranderen). Tot slot `AppDesign`, de
  `design`-parameter van `TestBackend` en ongebruikte klassieke widgets weghalen.
  `Team.design` mag op het model blijven (de API levert het), maar niets in de UI leest het nog.
  Splits het werk per feature-map over parallelle subagents als dat helpt, met disjuncte mappen.
- Don't: nog geen visuele wijzigingen voor stijl-kern (crème grond, nieuwe tokens, Daan),
  geen donkere modus aanraken buiten het weghalen van de klassieke tak.
  Markeer `docs/slides/nieuwe-stijl` in PROGRESS als opgegaan in deze taak.

## Done when
- `grep -rn "isNextOf\|AppDesign.classic\|isNext\b" lib test` levert niets op.
- `flutter analyze` is schoon en `flutter test` is groen
  (`~/development/flutter/bin/flutter`).
- De app start in de simulator en ziet er hetzelfde uit als vóór de slice.

When finished, run `/handoff` to record progress and write the next slice.
