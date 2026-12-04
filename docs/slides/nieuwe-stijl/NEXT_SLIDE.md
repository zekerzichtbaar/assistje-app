# Next slice — nieuwe-stijl

Read `docs/slides/nieuwe-stijl/OVERVIEW.md` and `PROGRESS.md` first.

## Eerst
Slice 1 is geschreven zonder Flutter op de machine. Draai vóór iets anders:
`dart run tool/l10n.dart`, `dart run build_runner build --delete-conflicting-outputs`
(hoort geen diff te geven op `team.*.dart`), `dart format --set-exit-if-changed .`,
`flutter analyze`, `flutter test`. Herstel wat faalt en zet het in PROGRESS.md.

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
