import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../data/models/training_teams_models.dart';
import 'training_teams_ui.dart';

/// Nog geen indeling: uitleg plus "Teams indelen" en "Sterktes".
///
/// Daan zegt het (stickervel, regel 6), de knoppen eronder, zonder kaart, zoals
/// een lege staat.
class TrainingDrawPrompt extends StatelessWidget {
  const TrainingDrawPrompt({
    super.key,
    required this.data,
    required this.onDraw,
    required this.onStrengths,
  });

  final TrainingTeams data;
  final VoidCallback? onDraw;
  final VoidCallback? onStrengths;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final present = data.teams.players.length;
    final mayAssign = data.teams.mayAssign;
    final message = !mayAssign
        ? l10n.trainingTeamsNotDrawnYet
        : present < 2
        ? l10n.trainingTeamsTooFew
        : l10n.trainingTeamsReadyToDraw(present);
    final buttons = Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        if (present >= 2)
          PrimaryButton(
            key: const ValueKey('training-open-setup'),
            label: l10n.trainingTeamsDraw,
            icon: const AppIcon(PhosphorIconsBold.shuffle, size: 16),
            onPressed: onDraw,
          ),
        SoftButton(
          key: const ValueKey('training-open-strengths'),
          label: l10n.trainingTeamsStrengths,
          icon: PhosphorIconsBold.slidersHorizontal,
          sticker: SoftSticker.secondary,
          onPressed: onStrengths,
        ),
      ],
    );
    return Padding(
      key: const ValueKey('training-draw-prompt'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: DaanBubble(
              presenter: Presenter.daanTrainer,
              key: const ValueKey('training-draw-daan'),
              text: message,
              size: 88,
            ),
          ),
          if (mayAssign && present > 0) ...[
            const SizedBox(height: 16),
            buttons,
          ],
        ],
      ),
    );
  }
}

/// De indeling: ploegen in een raster, de bank eronder en de acties.
/// Tik-om-te-ruilen zoals de PWA: eerste tik licht iemand op, tweede tik
/// wijst aan met wie hij ruilt; een kop (of de bank) verplaatst hem zonder
/// tegenpartij.
class TrainingBoardCard extends StatelessWidget {
  const TrainingBoardCard({
    super.key,
    required this.data,
    required this.picked,
    required this.busy,
    required this.onTapPlayer,
    required this.onMoveTo,
    required this.onRedraw,
    required this.onStrengths,
    required this.onSetup,
    required this.onCopy,
    required this.onClear,
  });

  final TrainingTeams data;
  final int? picked;
  final bool busy;
  final ValueChanged<TrainingTeamPlayer> onTapPlayer;
  final ValueChanged<String?> onMoveTo;
  final VoidCallback onRedraw;
  final VoidCallback onStrengths;
  final VoidCallback onSetup;
  final VoidCallback onCopy;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final mayAssign = data.teams.mayAssign;
    final sides = data.usedSides;
    final bench = data.teams.bench;
    final canTap = mayAssign && !busy;

    Widget header({
      required Key key,
      required Color dot,
      required String label,
      required int count,
      required String? target,
    }) {
      final active = canTap && picked != null;
      // Op de kaart van een ploeg inkt; op de bank de kleur van het thema.
      final t = AssistjeTokens.onFill(
        context,
        active || target == null ? null : dot,
      );
      // Het label in cond op de kaart van de ploeg; zodra er iemand opgelicht
      // is wordt het een witte sticker met schaduw: hier tikken verplaatst hem.
      // Even hoog, dus niets verspringt.
      final row = Row(
        children: [
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: trainingSmallHeading(context).copyWith(color: t.ink),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: DesignType.cond(
              fontSize: 12,
              color: t.muted,
              height: 1.2,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      );
      const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
      if (!active) {
        return ConstrainedBox(
          key: key,
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: padding,
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: row,
            ),
          ),
        );
      }
      return TrainingSticker(
        key: key,
        onTap: () => onMoveTo(target),
        radius: 10,
        minHeight: 36,
        padding: padding,
        child: row,
      );
    }

    Widget chip(TrainingTeamPlayer p, {required bool onBench}) {
      final selected = picked == p.id;
      // Elke speler een witte sticker met schaduw (tikbaar); de opgelichte
      // zon-geel. Wie niet mag indelen ziet ze plat.
      return TrainingSticker(
        key: ValueKey('training-player-${p.id}'),
        onTap: canTap ? () => onTapPlayer(p) : null,
        selected: selected,
        fill: selected ? AssistjeDesign.sun : null,
        child: Text(
          p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? AssistjeDesign.ink : t.ink,
          ),
        ),
      );
    }

    Widget column(String side) {
      final style = SideStyle.of(data.sideNumber(side));
      final members = data.teams.playersOf(side);
      // Elke ploeg een eigen kaart in haar stickerkleur, met inkrand en zonder
      // schaduw (de spelers erin zijn tikbaar).
      return Container(
        key: ValueKey('training-side-$side'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: style.sticker,
          borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header(
              key: ValueKey('training-side-header-$side'),
              dot: style.sticker,
              label: sideLabel(l10n, data, side),
              count: members.length,
              target: side,
            ),
            for (final p in members) ...[
              const SizedBox(height: 6),
              chip(p, onBench: false),
            ],
          ],
        ),
      );
    }

    // Twee kolommen naast elkaar, net als `grid-cols-2` in de PWA. Losse
    // ploegkaarten met 10 ertussen.
    final rows = <Widget>[];
    for (var i = 0; i < sides.length; i += 2) {
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: column(sides[i])),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < sides.length
                    ? column(sides[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    final Widget grid = Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            rows[i],
          ],
        ],
      ),
    );

    return TrainingCard(
      key: const ValueKey('training-board'),
      title: l10n.trainingTeamsLineup,
      glyph: GlyphName.shuffle,
      glyphSize: 24,
      children: [
        if (mayAssign)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              picked == null
                  ? l10n.trainingTeamsPickHint
                  : l10n.trainingTeamsPickedHint,
              key: const ValueKey('training-pick-hint'),
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          ),
        grid,
        const StickerDivider(),
        Padding(
          key: const ValueKey('training-bench'),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header(
                key: const ValueKey('training-bench-header'),
                dot: Colors.white,
                label: l10n.trainingTeamsBench,
                count: bench.length,
                target: null,
              ),
              const SizedBox(height: 8),
              if (bench.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    picked == null
                        ? l10n.trainingTeamsBenchEmpty
                        : l10n.trainingTeamsBenchTarget,
                    style: TextStyle(fontSize: 12, color: t.muted),
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final p in bench) chip(p, onBench: true)],
                ),
            ],
          ),
        ),
        const StickerDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (mayAssign) ...[
                SoftButton(
                  key: const ValueKey('training-redraw'),
                  label: l10n.trainingTeamsRedraw,
                  icon: PhosphorIconsBold.arrowsClockwise,
                  sticker: SoftSticker.secondary,
                  onPressed: busy ? null : onRedraw,
                ),
                SoftButton(
                  key: const ValueKey('training-open-strengths'),
                  label: l10n.trainingTeamsStrengths,
                  icon: PhosphorIconsBold.slidersHorizontal,
                  sticker: SoftSticker.secondary,
                  onPressed: onStrengths,
                ),
                SoftButton(
                  key: const ValueKey('training-open-setup'),
                  label: l10n.trainingTeamsSetup,
                  icon: PhosphorIconsBold.scales,
                  sticker: SoftSticker.secondary,
                  onPressed: busy ? null : onSetup,
                ),
              ],
              SoftButton(
                key: const ValueKey('training-copy'),
                label: l10n.trainingTeamsCopy,
                icon: PhosphorIconsBold.copy,
                sticker: SoftSticker.primary,
                onPressed: onCopy,
              ),
              // Wat je aanraakt is een sticker, ook Wissen.
              if (mayAssign)
                SoftButton(
                  key: const ValueKey('training-clear'),
                  label: l10n.trainingTeamsClear,
                  icon: PhosphorIconsBold.trash,
                  sticker: SoftSticker.secondary,
                  onPressed: busy ? null : onClear,
                )
              else if (mayAssign)
                TextButton(
                  key: const ValueKey('training-clear'),
                  onPressed: busy ? null : onClear,
                  style: TextButton.styleFrom(foregroundColor: t.muted),
                  child: Text(l10n.trainingTeamsClear),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// De uitslag per ploeg: snelknoppen ("Team 1 won", "Gelijkspel") en een
/// stepper per ploeg.
class TrainingResultCard extends StatelessWidget {
  const TrainingResultCard({
    super.key,
    required this.data,
    required this.onQuick,
    required this.onBump,
  });

  final TrainingTeams data;

  /// `null` = gelijkspel.
  final ValueChanged<String?> onQuick;
  final void Function(String side, int delta) onBump;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final sides = data.usedSides;
    final scores = data.teams.scores;
    final anyScored = sides.any(scores.containsKey);

    return TrainingCard(
      key: const ValueKey('training-result'),
      title: l10n.trainingTeamsResult,
      glyph: GlyphName.trophy,
      titleTrailing: !anyScored
          ? null
          : EventStickerTag(
              key: const ValueKey('training-result-saved'),
              label: l10n.trainingTeamsResultSaved,
              background: AssistjeDesign.chosenPresent,
              small: true,
            ),
      children: [
        const StickerDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final side in sides)
                SoftButton(
                  key: ValueKey('training-won-$side'),
                  label: l10n.trainingTeamsWon(sideLabel(l10n, data, side)),
                  background: SideStyle.of(
                    data.sideNumber(side),
                  ).softOn(context),
                  foreground: SideStyle.of(
                    data.sideNumber(side),
                  ).textOn(context),
                  onPressed: () => onQuick(side),
                ),
              SoftButton(
                key: const ValueKey('training-won-draw'),
                label: l10n.trainingTeamsDrawResult,
                onPressed: () => onQuick(null),
              ),
            ],
          ),
        ),
        const StickerDivider(),
        for (final side in sides) ...[
          Padding(
            key: ValueKey('training-score-$side'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                EventStickerDot(
                  color: SideStyle.of(data.sideNumber(side)).sticker,
                  size: 14,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    sideLabel(l10n, data, side),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                ),
                StepButton(
                  key: ValueKey('training-score-$side-down'),
                  icon: PhosphorIconsBold.minus,
                  semanticLabel: l10n.trainingTeamsPointDown(
                    sideLabel(l10n, data, side),
                  ),
                  onPressed: (scores[side] ?? 0) == 0
                      ? null
                      : () => onBump(side, -1),
                ),
                SizedBox(
                  width: 32,
                  child: _Figure(
                    '${scores[side] ?? '–'}',
                    textKey: ValueKey('training-score-$side-value'),
                    darkStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                    boardStyle: DesignType.wide(fontSize: 16, color: t.ink),
                  ),
                ),
                StepButton(
                  key: ValueKey('training-score-$side-up'),
                  icon: PhosphorIconsBold.plus,
                  semanticLabel: l10n.trainingTeamsPointUp(
                    sideLabel(l10n, data, side),
                  ),
                  onPressed: (scores[side] ?? 0) >= maxTeamPoints
                      ? null
                      : () => onBump(side, 1),
                ),
              ],
            ),
          ),
          const StickerDivider(),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Text(
            l10n.trainingTeamsResultHint,
            style: TextStyle(fontSize: 12, color: t.muted),
          ),
        ),
      ],
    );
  }
}

/// De puntenlijst: iedereen gelijk, punten per speler bijstellen, uit de
/// punten halen, en wie niet meetelt terugzetten.
class TrainingScoringCard extends StatelessWidget {
  const TrainingScoringCard({
    super.key,
    required this.data,
    required this.busy,
    required this.onDrawPoints,
    required this.onBumpPlayer,
    required this.onExclude,
    required this.onInclude,
  });

  final TrainingTeams data;
  final bool busy;
  final VoidCallback onDrawPoints;
  final void Function(ScoringRow row, int delta) onBumpPlayer;
  final ValueChanged<ScoringRow> onExclude;
  final ValueChanged<ScoringOption> onInclude;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final scoring = data.scoring;
    final available = data.scoringAvailable;

    return TrainingCard(
      key: const ValueKey('training-scoring'),
      title: l10n.trainingTeamsPoints,
      glyph: GlyphName.chart,
      children: [
        if (scoring.isNotEmpty) ...[
          const StickerDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SoftButton(
                key: const ValueKey('training-draw-points'),
                label: l10n.trainingTeamsEveryoneDraw,
                icon: PhosphorIconsDuotone.handshake,
                glyph: GlyphName.handshake,
                sticker: SoftSticker.secondary,
                onPressed: busy ? null : onDrawPoints,
              ),
            ),
          ),
        ],
        const StickerDivider(),
        if (scoring.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Text(
              l10n.trainingTeamsNobodyPresent,
              key: const ValueKey('training-scoring-empty'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
          )
        else
          for (var i = 0; i < scoring.length; i++) ...[
            if (i > 0) const StickerDivider(),
            _ScoringTile(
              key: ValueKey('training-scoring-${scoring[i].id}'),
              row: scoring[i],
              busy: busy,
              onBump: (delta) => onBumpPlayer(scoring[i], delta),
              onExclude: () => onExclude(scoring[i]),
            ),
          ],
        if (available.isNotEmpty) ...[
          const StickerDivider(),
          Padding(
            key: const ValueKey('training-not-counted'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.trainingTeamsNotCounted.toUpperCase(),
                  style: trainingSmallHeading(context),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.trainingTeamsNotCountedHint,
                  style: TextStyle(fontSize: 12, color: t.muted),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final option in available)
                      TrainingSticker(
                        key: ValueKey('training-include-${option.id}'),
                        onTap: busy ? null : () => onInclude(option),
                        child: Text(
                          option.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: t.ink,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ScoringTile extends StatelessWidget {
  const _ScoringTile({
    super.key,
    required this.row,
    required this.busy,
    required this.onBump,
    required this.onExclude,
  });

  final ScoringRow row;
  final bool busy;
  final ValueChanged<int> onBump;
  final VoidCallback onExclude;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final scored = row.scored ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      child: Row(
        children: [
          AppAvatar(name: row.name, imageUrl: row.avatarUrl, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                Text(
                  row.scored == null
                      ? l10n.trainingTeamsNoResultYet
                      : l10n.trainingTeamsScored(row.scored!),
                  style: TextStyle(fontSize: 12, color: t.muted),
                ),
              ],
            ),
          ),
          StepButton(
            key: ValueKey('training-scoring-${row.id}-down'),
            icon: PhosphorIconsBold.minus,
            semanticLabel: l10n.trainingTeamsPointDown(row.name),
            onPressed: busy || scored == 0 ? null : () => onBump(-1),
          ),
          SizedBox(
            width: 44,
            child: _Figure(
              l10n.trainingTeamsPointsShort(row.points),
              textKey: ValueKey('training-scoring-${row.id}-points'),
              darkStyle: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: t.ink,
              ),
              boardStyle: DesignType.cond(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: t.ink,
              ),
            ),
          ),
          StepButton(
            key: ValueKey('training-scoring-${row.id}-up'),
            icon: PhosphorIconsBold.plus,
            semanticLabel: l10n.trainingTeamsPointUp(row.name),
            onPressed: busy || scored >= maxTeamPoints ? null : () => onBump(1),
          ),
          const SizedBox(width: 4),
          StickerIconButton(
            label: l10n.trainingTeamsExclude(row.name),
            tapKey: ValueKey('training-exclude-${row.id}'),
            haptic: false,
            onTap: busy ? null : onExclude,
            icon: PhosphorIcon(PhosphorIconsBold.trash, size: 18, color: t.ink),
          ),
        ],
      ),
    );
  }
}

/// Een cijfer in een vaste breedte. [boardStyle] (Archivo) dat krimpt in plaats
/// van breekt.
class _Figure extends StatelessWidget {
  const _Figure(
    this.text, {
    required this.textKey,
    required this.darkStyle,
    required this.boardStyle,
  });

  final String text;
  final Key textKey;
  final TextStyle darkStyle;
  final TextStyle boardStyle;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      key: textKey,
      textAlign: TextAlign.center,
      maxLines: 1,
      style: boardStyle.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    return FittedBox(fit: BoxFit.scaleDown, child: label);
  }
}
