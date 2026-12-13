import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/widgets/settings_group.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/seasons_models.dart';
import 'seasons_ui.dart';

/// "Lopend seizoen": label, grenzen, aantal wedstrijden, stand en de
/// waarschuwing als de einddatum voorbij is.
///
/// Licht: het seizoen in Archivo Black 22 met de stand als labeltje, en
/// "Bewerken" als [StickerIconButton] van 44 rechts in de kaart; zo blijft
/// de sectiekop laag (geen knop van 48 in de kop). Donker: de tekstknop in
/// de kop, zoals altijd.
class CurrentSeasonCard extends StatelessWidget {
  const CurrentSeasonCard({
    super.key,
    required this.season,
    required this.onEdit,
  });

  final Season? season;

  /// `null` = alleen-lezen.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final s = season;
    final onEdit = s != null ? this.onEdit : null;
    return SettingsSection(
      key: const ValueKey('seasons-current-card'),
      title: l10n.seasonsCurrentTitle,
      trailing: dark && onEdit != null
          ? TextButton(
              key: const ValueKey('seasons-edit'),
              onPressed: onEdit,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(l10n.seasonsEdit),
            )
          : null,
      child: Padding(
        padding: dark
            ? const EdgeInsets.all(16)
            : EdgeInsets.fromLTRB(14, 14, onEdit != null ? 12 : 14, 14),
        child: s == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.seasonsNone,
                    key: const ValueKey('seasons-none'),
                    style: dark
                        ? TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: t.ink,
                          )
                        : SettingsRow.boardTitleStyle(t),
                  ),
                  SettingsHint(l10n.seasonsNoneHint),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (dark) ...[
                    Row(
                      children: [
                        Expanded(child: _label(t, s, dark: true)),
                        ?_tag(l10n, s),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: _range(l10n, t, s, dark: true),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Het labeltje direct achter het seizoen; bij
                              // grote tekst zakt het eronder.
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _label(t, s, dark: false),
                                  ?_tag(l10n, s),
                                ],
                              ),
                              const SizedBox(height: 4),
                              _range(l10n, t, s, dark: false),
                            ],
                          ),
                        ),
                        if (onEdit != null) ...[
                          const SizedBox(width: 12),
                          StickerIconButton(
                            tapKey: const ValueKey('seasons-edit'),
                            label: l10n.seasonsEdit,
                            icon: const Icon(
                              PhosphorIconsBold.pencilSimple,
                              size: 20,
                              color: AssistjeDesign.ink,
                            ),
                            onTap: onEdit,
                          ),
                        ],
                      ],
                    ),
                  if (s.expired) ...[
                    const SizedBox(height: 12),
                    SettingsNotice(
                      key: const ValueKey('seasons-expired'),
                      warning: true,
                      icon: PhosphorIconsDuotone.warning,
                      title: l10n.seasonsExpiredTitle,
                      text:
                          '${l10n.seasonsExpiredText(s.label)}\n\n'
                          '${l10n.seasonsExpiredHint}',
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  /// Het seizoen: licht Archivo Black 22 (een cijfer schreeuwt), donker
  /// 17/700.
  Widget _label(AssistjeTokens t, Season s, {required bool dark}) => Text(
    s.label,
    key: const ValueKey('seasons-label'),
    style: dark
        ? TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: t.ink)
        : DesignType.wide(fontSize: 22, height: 1.1, color: t.ink),
  );

  Widget _range(
    AppLocalizations l10n,
    AssistjeTokens t,
    Season s, {
    required bool dark,
  }) => Text(
    l10n.seasonsRange(
      formatSeasonDate(s.startsOn),
      formatSeasonDate(s.endsOn),
      s.matchCount,
    ),
    key: const ValueKey('seasons-range'),
    style: dark
        ? TextStyle(fontSize: 13, color: t.muted)
        : SettingsRow.boardDetailStyle(t),
  );

  Widget? _tag(AppLocalizations l10n, Season s) {
    if (s.expired) {
      return _StatusTag(
        key: const ValueKey('seasons-expired-pill'),
        label: l10n.seasonsExpiredPill,
        color: AssistjeDesign.peach,
      );
    }
    if (s.isActive) {
      return _StatusTag(
        key: const ValueKey('seasons-active-pill'),
        label: l10n.seasonsActive,
        color: AssistjeDesign.chosenPresent,
      );
    }
    return null;
  }
}

/// "Badges per periode": de drie standen.
class PeriodModeCard extends StatelessWidget {
  const PeriodModeCard({
    super.key,
    required this.mode,
    required this.modes,
    required this.onChanged,
  });

  final PeriodMode mode;
  final List<PeriodMode> modes;

  /// `null` = alleen-lezen.
  final ValueChanged<PeriodMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    // Volgorde van de PWA: uit, op wedstrijden, op datum.
    const order = [PeriodMode.off, PeriodMode.matches, PeriodMode.dates];
    return SettingsSection(
      key: const ValueKey('seasons-mode-card'),
      title: l10n.seasonsModeTitle,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.seasonsModeIntro,
              style: TextStyle(fontSize: 14, color: t.inkSoft),
            ),
            for (final m in order)
              if (modes.contains(m)) ...[
                const SizedBox(height: 8),
                SettingsOptionTile(
                  key: ValueKey('seasons-mode-${m.name}'),
                  title: switch (m) {
                    PeriodMode.off => l10n.seasonsModeOff,
                    PeriodMode.matches => l10n.seasonsModeMatches,
                    PeriodMode.dates => l10n.seasonsModeDates,
                  },
                  description: switch (m) {
                    PeriodMode.off => l10n.seasonsModeOffHint,
                    PeriodMode.matches => l10n.seasonsModeMatchesHint,
                    PeriodMode.dates => l10n.seasonsModeDatesHint,
                  },
                  selected: mode == m,
                  onTap: onChanged == null ? null : () => onChanged!(m),
                ),
              ],
            if (mode == PeriodMode.matches) ...[
              const SizedBox(height: 12),
              SettingsNotice(text: l10n.seasonsModeMatchesNote),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Verdeling" (modus `matches`): aantal blokken kiezen en een voorstel
/// laten maken.
class PeriodSplitCard extends StatelessWidget {
  const PeriodSplitCard({
    super.key,
    required this.season,
    required this.count,
    required this.onCount,
    required this.onGenerate,
    this.busy = false,
  });

  final Season? season;
  final int count;
  final ValueChanged<int> onCount;

  /// `null` = alleen-lezen.
  final VoidCallback? onGenerate;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final matches = season?.matchCount ?? 0;
    final perPeriod = matches > 0 ? (matches / count).ceil() : 0;
    return SettingsSection(
      key: const ValueKey('seasons-split-card'),
      title: l10n.seasonsSplitTitle,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              matches > 0
                  ? l10n.seasonsSplitText(
                      season?.label ?? '',
                      matches,
                      count,
                      perPeriod,
                    )
                  : l10n.seasonsSplitEmpty,
              key: const ValueKey('seasons-split-text'),
              style: TextStyle(fontSize: 14, color: t.inkSoft),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in const [2, 3, 4, 5])
                  StickerChoicePill(
                    key: ValueKey('seasons-count-$n'),
                    label: l10n.seasonsSplitCount(n),
                    selected: count == n,
                    onTap: onGenerate == null ? null : () => onCount(n),
                  ),
              ],
            ),
            if (onGenerate != null) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: PrimaryButton(
                  key: const ValueKey('seasons-generate'),
                  label: l10n.seasonsGenerate,
                  loading: busy,
                  onPressed: matches == 0 || busy ? null : onGenerate,
                ),
              ),
            ],
            SettingsHint(l10n.seasonsGenerateHint),
          ],
        ),
      ),
    );
  }
}

/// Acties op één periode.
enum PeriodAction { edit, close, reopen, delete }

/// "Periodes": de lijst, met per periode een menu en (op datum) een knop
/// om er een toe te voegen.
class PeriodsCard extends StatelessWidget {
  const PeriodsCard({
    super.key,
    required this.mode,
    required this.periods,
    required this.onAction,
    required this.onAdd,
  });

  final PeriodMode mode;
  final List<SeasonPeriod> periods;

  /// `null` = alleen-lezen.
  final void Function(SeasonPeriod period, PeriodAction action)? onAction;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return SettingsSection(
      key: const ValueKey('seasons-periods-card'),
      title: l10n.seasonsPeriodsTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (periods.isEmpty)
            Padding(
              key: const ValueKey('seasons-periods-empty'),
              padding: const EdgeInsets.all(16),
              child: Text(
                mode == PeriodMode.matches
                    ? l10n.seasonsPeriodsEmptyMatches
                    : l10n.seasonsPeriodsEmptyDates,
                style: TextStyle(fontSize: 14, color: t.muted),
              ),
            ),
          for (var i = 0; i < periods.length; i++) ...[
            if (i > 0) const StickerDivider(),
            _PeriodTile(period: periods[i], onAction: onAction),
          ],
          if (mode == PeriodMode.dates && onAdd != null) ...[
            const StickerDivider(),
            Padding(
              padding: dark
                  ? const EdgeInsets.fromLTRB(8, 4, 8, 4)
                  : const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: dark
                    ? TextButton.icon(
                        key: const ValueKey('seasons-period-add'),
                        onPressed: onAdd,
                        icon: const PhosphorIcon(
                          PhosphorIconsBold.plus,
                          size: 16,
                        ),
                        label: Text(l10n.seasonsPeriodAdd),
                      )
                    // Licht: een witte stickerknop (tikbaar = schaduw).
                    : SecondaryButton(
                        key: const ValueKey('seasons-period-add'),
                        icon: const Icon(PhosphorIconsBold.plus, size: 16),
                        label: l10n.seasonsPeriodAdd,
                        onPressed: onAdd,
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodTile extends StatelessWidget {
  const _PeriodTile({required this.period, required this.onAction});

  final SeasonPeriod period;
  final void Function(SeasonPeriod period, PeriodAction action)? onAction;

  Future<void> _menu(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final p = period;
    final actions = p.isClosed
        ? const [PeriodAction.reopen]
        : const [PeriodAction.edit, PeriodAction.close, PeriodAction.delete];
    String label(PeriodAction a) => switch (a) {
      PeriodAction.edit => l10n.seasonsPeriodEdit,
      PeriodAction.close => l10n.seasonsPeriodClose,
      PeriodAction.reopen => l10n.seasonsPeriodReopen,
      PeriodAction.delete => l10n.seasonsPeriodDelete,
    };
    final a = await showAppActionSheet<PeriodAction>(
      context: context,
      title: p.name,
      actions: [
        for (final a in actions)
          AppAction(
            key: ValueKey('seasons-period-${a.name}-${p.id}'),
            value: a,
            label: label(a),
            destructive: a == PeriodAction.delete,
          ),
      ],
    );
    if (a != null) onAction!(p, a);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final p = period;
    final end = p.endsOn == null
        ? l10n.seasonsPeriodOpenEnd
        : formatSeasonDate(p.endsOn);
    final parts = [
      '${formatSeasonDate(p.startsOn)} – $end',
      if (p.targetMatches case final target? when target > 0)
        l10n.seasonsPeriodTarget(target),
      if (p.isClosed)
        l10n.seasonsPeriodAwards(p.awardCount)
      else
        l10n.seasonsPeriodPlayed(p.playedMatches),
    ];

    final Widget? menu;
    if (onAction == null) {
      menu = null;
    } else if (dark) {
      menu = IconButton(
        key: ValueKey('seasons-period-menu-${p.id}'),
        tooltip: l10n.seasonsPeriodActions(p.name),
        icon: PhosphorIcon(
          PhosphorIconsBold.dotsThree,
          size: 20,
          color: t.muted,
        ),
        onPressed: () => _menu(context),
      );
    } else {
      // Licht: de icoonknop van de borden (44, schaduw 3).
      menu = StickerIconButton(
        tapKey: ValueKey('seasons-period-menu-${p.id}'),
        label: l10n.seasonsPeriodActions(p.name),
        icon: const Icon(
          PhosphorIconsBold.dotsThree,
          size: 20,
          color: AssistjeDesign.ink,
        ),
        onTap: () => _menu(context),
      );
    }

    return InkWell(
      key: ValueKey('seasons-period-${p.id}'),
      onTap: onAction == null || p.isClosed
          ? null
          : () => onAction!(p, PeriodAction.edit),
      child: Padding(
        // Licht: de rij van het bord Profiel (12/14); met de knop 10 rechts.
        padding: dark
            ? const EdgeInsets.fromLTRB(16, 10, 4, 10)
            : EdgeInsets.fromLTRB(14, 12, menu == null ? 14 : 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          p.name,
                          overflow: TextOverflow.ellipsis,
                          style: dark
                              ? TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: t.ink,
                                )
                              : SettingsRow.boardTitleStyle(
                                  t,
                                ).copyWith(fontSize: 15),
                        ),
                      ),
                      if (p.isClosed) ...[
                        const SizedBox(width: 8),
                        _StatusTag(
                          key: ValueKey('seasons-period-closed-${p.id}'),
                          label: l10n.seasonsPeriodClosedPill,
                          color: Colors.white,
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: dark ? 2 : 1),
                  Text(
                    parts.join(' · '),
                    style: dark
                        ? TextStyle(fontSize: 12, color: t.muted)
                        : SettingsRow.boardDetailStyle(t),
                  ),
                ],
              ),
            ),
            if (menu != null) ...[
              if (!dark) const SizedBox(width: 12),
              menu,
            ] else if (dark)
              const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}

/// "Seizoen afsluiten": afsluiten, en het laatst gesloten seizoen weer
/// openen.
class SeasonAdminCard extends StatelessWidget {
  const SeasonAdminCard({
    super.key,
    required this.season,
    required this.closedSeason,
    required this.onClose,
    required this.onReopen,
    this.busy = false,
  });

  final Season? season;
  final ClosedSeason? closedSeason;

  /// `null` = alleen-lezen.
  final VoidCallback? onClose;
  final VoidCallback? onReopen;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final closed = closedSeason;
    return SettingsSection(
      key: const ValueKey('seasons-admin-card'),
      title: l10n.seasonsAdminTitle,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.seasonsAdminText,
              style: TextStyle(fontSize: 14, color: t.inkSoft),
            ),
            if (onClose != null && season != null) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                // `btn('primary', 'md')`.
                child: PrimaryButton(
                  key: const ValueKey('seasons-close'),
                  label: l10n.seasonsCloseButton,
                  loading: busy,
                  onPressed: busy ? null : onClose,
                ),
              ),
            ],
            if (closed != null) ...[
              const SizedBox(height: 16),
              const StickerDivider(),
              const SizedBox(height: 16),
              Text(
                l10n.seasonsLastClosed(closed.label),
                key: const ValueKey('seasons-last-closed'),
                style: TextStyle(fontSize: 14, color: t.inkSoft),
              ),
              if (onReopen != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SecondaryButton(
                    key: const ValueKey('seasons-reopen'),
                    label: l10n.seasonsReopenButton(closed.label),
                    onPressed: busy ? null : onReopen,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Een statuslabel, geen knop. Licht: een [SettingsTag] in de tint van de
/// stand (cond 11, inkrand); donker het oppervlak met een haarlijn, zoals
/// altijd.
class _StatusTag extends StatelessWidget {
  const _StatusTag({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) {
      return SettingsTag(label, fill: color);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
        border: Border.all(
          color: t.lineSoft,
          width: 1.5,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      child: Text(
        label.toUpperCase(),
        style: DesignType.cond(
          fontSize: 12,
          height: 1.1,
          letterSpacing: 0.6,
          color: t.ink,
        ),
      ),
    );
  }
}
