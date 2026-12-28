import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/sticker_chevron.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/application/event_detail_controller.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../../team/application/sport_info.dart';
import '../../application/training_teams_controller.dart';
import '../../data/models/training_teams_models.dart';
import 'training_teams_ui.dart';

/// "Teams indelen": hoeveel ploegen en waarop verdeeld, met bij Speelsterkte
/// een regel naar de sterktes per speler. Geeft het gekozen aantal terug als
/// er op "Indelen" getikt is (anders `null`). De basis is een teaminstelling
/// en wordt meteen bewaard.
Future<int?> showTrainingSetupSheet(
  BuildContext context, {
  required EventKey eventKey,
  required int initialCount,
  required SportInfo sport,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<int>(
    context: context,
    title: l10n.trainingTeamsSetupTitle,
    scrollable: true,
    builder: (context) => _SetupSheet(
      eventKey: eventKey,
      initialCount: initialCount,
      sport: sport,
    ),
  );
}

class _SetupSheet extends ConsumerStatefulWidget {
  const _SetupSheet({
    required this.eventKey,
    required this.initialCount,
    required this.sport,
  });

  final EventKey eventKey;
  final int initialCount;
  final SportInfo sport;

  @override
  ConsumerState<_SetupSheet> createState() => _SetupSheetState();
}

class _SetupSheetState extends ConsumerState<_SetupSheet> {
  late int _count = widget.initialCount;

  Future<void> _setBasis(TrainingBasis basis) async {
    unawaited(Haptics.selection());
    final error = await ref
        .read(trainingTeamsControllerProvider(widget.eventKey).notifier)
        .setBasis(basis);
    if (error != null && mounted) showTrainingTeamsError(context, error);
  }

  /// De sterktes openen bovenop dit venster; terug is weer hier, bij Indelen.
  void _openStrengths() {
    unawaited(Haptics.light());
    unawaited(
      showTrainingStrengthSheet(
        context,
        eventKey: widget.eventKey,
        sport: widget.sport,
      ),
    );
  }

  /// In de taal van de sheets: labels cond 12 in inkt, het aantal en de basis
  /// gescheiden door een stippellijn, en Indelen van 52.
  Widget _boardSetup(
    BuildContext context,
    TrainingTeams data,
    int present,
    int maxTeams,
    List<TrainingBasis> bases,
  ) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final perMin = present ~/ _count;
    final perMax = (present / _count).ceil();
    return Column(
      key: const ValueKey('training-setup-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsFieldLabel(l10n.trainingTeamsTeamCount),
        Row(
          children: [
            for (var n = 2; n <= maxTeams; n++) ...[
              if (n > 2) const SizedBox(width: 8),
              Expanded(
                child: _CountButton(
                  key: ValueKey('training-setup-count-$n'),
                  label: '$n',
                  selected: _count == n,
                  onTap: n > present ? null : () => setState(() => _count = n),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.trainingTeamsPerTeam(present, perMin, perMax),
          key: const ValueKey('training-setup-per-team'),
          style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
        ),
        if (bases.length > 1) ...[
          const SizedBox(height: 16),
          const StickerDivider(),
          const SizedBox(height: 16),
          SettingsFieldLabel(l10n.trainingTeamsBasis),
          for (var i = 0; i < bases.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _BasisTile(
              key: ValueKey('training-basis-${bases[i].name}'),
              basis: bases[i],
              selected: data.teams.basis == bases[i],
              onTap: () => _setBasis(bases[i]),
            ),
            // De cijfers waar Speelsterkte op rekent, er direct onder.
            if (bases[i] == TrainingBasis.strength)
              _StrengthsRow(onTap: _openStrengths),
          ],
        ],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('training-setup-draw'),
          label: l10n.trainingTeamsDoDraw,
          onPressed: () => Navigator.of(context).pop(_count),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref
        .watch(trainingTeamsControllerProvider(widget.eventKey))
        .value;
    if (data == null) return const SizedBox.shrink();
    final present = data.teams.players.length;
    final maxTeams = data.maxTeams < 2 ? 2 : data.maxTeams;
    // Zonder trainingspunten verdeelt "klassement" op trouw komen: weg.
    final bases = [
      for (final b in TrainingBasis.values)
        if (b != TrainingBasis.points || data.teams.tracksPoints) b,
    ];

    return _boardSetup(context, data, present, maxTeams, bases);
  }
}

/// "Sterktes ›" onder de tegel Speelsterkte: opent de cijfers per speler.
/// Een gewone rij met het pijltje (hij opent iets), geen keuze-sticker.
class _StrengthsRow extends StatelessWidget {
  const _StrengthsRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        key: const ValueKey('training-setup-strengths'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                PhosphorIcon(
                  PhosphorIconsBold.slidersHorizontal,
                  size: 16,
                  color: t.ink,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.trainingTeamsStrengths,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: t.ink,
                        ),
                      ),
                      Text(
                        l10n.trainingTeamsStrengthsRowHint,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: t.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const StickerChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Een vinkje als sticker: een veldgroen rondje met inkrand.
class _GrassCheck extends StatelessWidget {
  const _GrassCheck({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AssistjeDesign.grass,
      shape: BoxShape.circle,
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: const PhosphorIcon(
      PhosphorIconsBold.check,
      size: 12,
      color: AssistjeDesign.ink,
    ),
  );
}

class _CountButton extends StatelessWidget {
  const _CountButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    // Een tikbare sticker met het cijfer in Archivo Black; het gekozen aantal
    // zon-geel (alleen de kleur verschilt).
    return Semantics(
      selected: selected,
      button: true,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: EventChoiceSticker(
          onTap: onTap,
          fill: selected ? AssistjeDesign.sun : null,
          radius: 12,
          lift: StickerLift.dot,
          alignment: Alignment.center,
          constraints: const BoxConstraints(minHeight: 44),
          child: Text(
            label,
            style: DesignType.wide(
              fontSize: 16,
              color: selected ? AssistjeDesign.ink : t.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _BasisTile extends StatelessWidget {
  const _BasisTile({
    super.key,
    required this.basis,
    required this.selected,
    required this.onTap,
  });

  final TrainingBasis basis;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final (label, hint) = basisCopy(l10n, basis);
    // Een tikbare witte sticker; de gekozen basis krijgt het veldgroene vinkje.
    return Semantics(
      selected: selected,
      button: true,
      child: EventChoiceSticker(
        onTap: onTap,
        lift: StickerLift.dot,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: t.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 10),
              const _GrassCheck(key: ValueKey('training-basis-check')),
            ],
          ],
        ),
      ),
    );
  }
}

/// De sterktecijfers (1–5), alleen voor wie indeelt. Leeg laten mag: dan
/// rekent de indeling met de historie (grijs ernaast).
Future<void> showTrainingStrengthSheet(
  BuildContext context, {
  required EventKey eventKey,
  required SportInfo sport,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<void>(
    context: context,
    title: l10n.trainingTeamsStrengthsTitle,
    scrollable: true,
    builder: (context) => _StrengthSheet(eventKey: eventKey, sport: sport),
  );
}

class _StrengthSheet extends ConsumerWidget {
  const _StrengthSheet({required this.eventKey, required this.sport});

  final EventKey eventKey;
  final SportInfo sport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final data = ref.watch(trainingTeamsControllerProvider(eventKey)).value;
    if (data == null) return const SizedBox.shrink();
    final tracksPoints = data.teams.tracksPoints;

    final players = data.teams.players;

    Future<void> set(TrainingTeamPlayer p, int n) async {
      unawaited(Haptics.light());
      final error = await ref
          .read(trainingTeamsControllerProvider(eventKey).notifier)
          .setStrength(p.id, p.strength == n ? null : n);
      if (error != null && context.mounted) {
        showTrainingTeamsError(context, error);
      }
    }

    return Column(
      key: const ValueKey('training-strength-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Daan legt het uit (stickervel, regel 6): een korte vette kop, de
        // uitleg gewoon eronder.
        SettingsDaan(
          title: l10n.trainingTeamsStrengthsHintTitle,
          text: tracksPoints
              ? l10n.trainingTeamsStrengthsHintPoints
              : l10n.trainingTeamsStrengthsHint,
          inSheet: true,
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < players.length; i++) ...[
          if (i > 0) const StickerDivider(),
          _strengthRow(context, l10n, t, players[i], tracksPoints, set),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _strengthRow(
    BuildContext context,
    AppLocalizations l10n,
    AssistjeTokens t,
    TrainingTeamPlayer p,
    bool tracksPoints,
    Future<void> Function(TrainingTeamPlayer p, int n) set,
  ) => Padding(
    key: ValueKey('training-strength-${p.id}'),
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                maxLines: fitLines(context, 2),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: t.ink,
                ),
              ),
              if (_subtitle(l10n, p, tracksPoints) case final sub?)
                Text(
                  sub,
                  maxLines: fitLines(context, 3),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: t.muted),
                ),
            ],
          ),
        ),
        for (var n = 1; n <= 5; n++) ...[
          const SizedBox(width: 4),
          _StrengthButton(
            key: ValueKey('training-strength-${p.id}-$n'),
            value: n,
            selected: p.strength == n,
            semanticLabel: l10n.trainingTeamsStrengthValue(n, p.name),
            onTap: () => set(p, n),
          ),
        ],
      ],
    ),
  );

  String? _subtitle(
    AppLocalizations l10n,
    TrainingTeamPlayer p,
    bool tracksPoints,
  ) {
    final parts = <String>[
      ?sport.positionLabel(p.position),
      // Also with a number of your own, or the rows below jump.
      if (tracksPoints && p.derived != null)
        l10n.trainingTeamsDerived(_formatDerived(p.derived!)),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String _formatDerived(double value) {
    final rounded = (value * 10).round() / 10;
    final text = rounded == rounded.roundToDouble()
        ? rounded.toInt().toString()
        : rounded.toStringAsFixed(1);
    return text.replaceAll('.', ',');
  }
}

class _StrengthButton extends StatelessWidget {
  const _StrengthButton({
    super.key,
    required this.value,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    // Een wit knopje van 44 met inkrand en schaduw; het gekozen cijfer
    // zon-geel.
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: EventChoiceSticker(
        onTap: onTap,
        fill: selected ? AssistjeDesign.sun : null,
        radius: 12,
        lift: StickerLift.dot,
        alignment: Alignment.center,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        child: Text(
          '$value',
          style: DesignType.wide(
            fontSize: 15,
            color: selected ? AssistjeDesign.ink : t.ink,
          ),
        ),
      ),
    );
  }
}
