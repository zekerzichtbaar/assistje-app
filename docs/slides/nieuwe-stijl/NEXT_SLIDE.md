# Next slice — nieuwe-stijl

Read `docs/slides/nieuwe-stijl/OVERVIEW.md` and `PROGRESS.md` first.

## Eerst
CI is groen op slice 1. Draai op een machine met Flutter nog één keer
`dart run build_runner build --delete-conflicting-outputs`: dat hoort geen diff te geven
op de met de hand bijgewerkte `team.*.dart`.

## This slice
Wedstrijddetail + live in `next` (vogels3 `6c4c70f0`: `Pages/Player/EventDetail.tsx`,
`LiveReactions.tsx`, `MatchClockControls.tsx`, `ShootoutBoard.tsx`, `AddLiveEventSheet.tsx`,
`ScoreEditSheet.tsx`):
- hero-veld (hergebruik `B4MatchField` met `large`), `is_home` + `opponent_logo` op
  `AgendaEvent` en het event-detailmodel (codegen) en in het veld;
- tijdlijn zonder losse icoontjes: hele regel tikbaar → sheet met de gebeurtenis als kop,
  emoji in stickerstijl (gekozen = sticker), alleen voor de trainer "Verwijderen";
- "Assistje" i.p.v. "Voorzet" bij een doelpunt.

## Done when
- Widgettests voor tijdlijn-sheet (speler/trainer) en het hero-veld; klassiek ongewijzigd.
- `flutter analyze` schoon, `flutter test` groen.
