import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/application/event_detail_controller.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../../team/application/sport_info.dart';
import '../../application/training_teams_controller.dart';
import '../../data/models/training_teams_models.dart';
import 'training_teams_ui.dart';

/// "Teams indelen": hoeveel ploegen en waarop verdeeld. Geeft het gekozen
/// aantal terug als er op "Indelen" getikt is (anders `null`). De basis is een
/// teaminstelling en wordt meteen bewaard.
Future<int?> showTrainingSetupSheet(
  BuildContext context, {
  required EventKey eventKey,
  required int initialCount,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<int>(
    context: context,
    title: l10n.trainingTeamsSetupTitle,
    scrollable: true,
    builder: (context) =>
        _SetupSheet(eventKey: eventKey, initialCount: initialCount),
  );
}

class _SetupSheet extends ConsumerStatefulWidget {
  const _SetupSheet({required this.eventKey, required this.initialCount});

  final EventKey eventKey;
  final int initialCount;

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

  /// Licht, in de taal van de sheets: labels cond 12 in inkt, het aantal en
  /// de basis gescheiden door een stippellijn, en Indelen van 52.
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
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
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
    final perMin = present ~/ _count;
    final perMax = (present / _count).ceil();
    if (!AssistjeDesign.of(context).dark) {
      return _boardSetup(context, data, present, maxTeams, bases);
    }

    return Column(
      key: const ValueKey('training-setup-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.trainingTeamsTeamCount,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: t.inkSoft,
          ),
        ),
        const SizedBox(height: 8),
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
        const SizedBox(height: 6),
        Text(
          l10n.trainingTeamsPerTeam(present, perMin, perMax),
          key: const ValueKey('training-setup-per-team'),
          style: TextStyle(fontSize: 12, color: t.muted),
        ),
        if (bases.length > 1) ...[
          const SizedBox(height: 20),
          Text(
            l10n.trainingTeamsBasis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: t.inkSoft,
            ),
          ),
          const SizedBox(height: 4),
          for (final basis in bases)
            _BasisTile(
              key: ValueKey('training-basis-${basis.name}'),
              basis: basis,
              selected: data.teams.basis == basis,
              onTap: () => _setBasis(basis),
            ),
        ],
        const SizedBox(height: 20),
        PrimaryButton(
          key: const ValueKey('training-setup-draw'),
          label: l10n.trainingTeamsDoDraw,
          expand: true,
          onPressed: () => Navigator.of(context).pop(_count),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Een vinkje als sticker (licht): een veldgroen rondje met inkrand.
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
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een tikbare sticker met het cijfer in Archivo Black; het
      // gekozen aantal zon-geel (alleen de kleur verschilt).
      return Semantics(
        selected: selected,
        button: true,
        enabled: onTap != null,
        child: Opacity(
          opacity: onTap == null ? 0.3 : 1,
          child: EventChoiceSticker(
            onTap: onTap,
            fill: selected ? AssistjeDesign.sun : Colors.white,
            radius: 12,
            lift: StickerLift.dot,
            alignment: Alignment.center,
            constraints: const BoxConstraints(minHeight: 44),
            child: Text(
              label,
              style: DesignType.wide(fontSize: 16, color: AssistjeDesign.ink),
            ),
          ),
        ),
      );
    }
    // Uitgeschakeld (te weinig spelers) meldt VoiceOver als "gedimd".
    return Semantics(
      selected: selected,
      button: true,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: Material(
          color: selected ? t.primary : t.sunken,
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 44,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: selected ? t.primaryContrast : t.inkSoft,
                  ),
                ),
              ),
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
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een tikbare witte sticker; de gekozen basis krijgt het
      // veldgroene vinkje.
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
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: AssistjeDesign.ink,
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
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? t.sunken : Colors.transparent,
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: t.ink,
                          ),
                        ),
                      ),
                      if (selected) ...[
                        const SizedBox(width: 8),
                        const PhosphorIcon(
                          PhosphorIconsBold.check,
                          key: ValueKey('training-basis-check'),
                          size: 15,
                          color: StatusColors.emerald600,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: t.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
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
    final dark = AssistjeDesign.of(context).dark;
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
        // Licht: Daan legt het uit (stickervel, regel 6).
        TrainingSheetHint(
          tracksPoints
              ? l10n.trainingTeamsStrengthsHintPoints
              : l10n.trainingTeamsStrengthsHint,
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < players.length; i++) ...[
          if (i > 0 && !dark) const StickerDivider(),
          _strengthRow(context, l10n, t, players[i], tracksPoints, dark, set),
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
    bool dark,
    Future<void> Function(TrainingTeamPlayer p, int n) set,
  ) => Padding(
    key: ValueKey('training-strength-${p.id}'),
    padding: EdgeInsets.symmetric(vertical: dark ? 6 : 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: dark ? 14 : 15,
                  fontWeight: dark ? FontWeight.w500 : FontWeight.w700,
                  color: t.ink,
                ),
              ),
              if (_subtitle(l10n, p, tracksPoints) case final sub?)
                Text(
                  sub,
                  maxLines: 1,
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
      if (tracksPoints && p.strength == null && p.derived != null)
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
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een wit knopje van 44 met inkrand en schaduw; het gekozen
      // cijfer zon-geel.
      return Semantics(
        container: true,
        button: true,
        selected: selected,
        label: semanticLabel,
        onTap: onTap,
        excludeSemantics: true,
        child: EventChoiceSticker(
          onTap: onTap,
          fill: selected ? AssistjeDesign.sun : Colors.white,
          radius: 12,
          lift: StickerLift.dot,
          alignment: Alignment.center,
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          child: Text(
            '$value',
            style: DesignType.wide(fontSize: 15, color: AssistjeDesign.ink),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? t.primary : t.sunken,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          // Tikvlak 44×44 pt (iOS-minimum).
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Text(
                '$value',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? t.primaryContrast : t.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
