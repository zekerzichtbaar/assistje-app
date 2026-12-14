import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/widgets/settings_group.dart';
import '../../data/models/settings_models.dart';
import 'settings_ui.dart';

/// `2026-08-01` → `1 aug.` (`DATE_FMT` in SeasonTab.tsx); `?` als leeg.
String formatSettingsDate(String? iso) {
  if (iso == null || iso.isEmpty) return '?';
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  return DateFormat('d MMM', 'nl').format(date);
}

/// Seizoen en periodes, alleen-lezen: wijzigen gebeurt op `/seasons`
/// (de PWA-tab Seizoen).
class SettingsSeasonTab extends StatelessWidget {
  const SettingsSeasonTab({
    super.key,
    required this.period,
    required this.onOpenSeasons,
  });

  final PeriodSettings period;
  final VoidCallback onOpenSeasons;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final p = period;
    final label = p.seasonLabel;

    final modeText = switch (p.mode) {
      'off' => l10n.settingsPeriodModeOff,
      'dates' => l10n.settingsPeriodModeDates,
      'matches' => l10n.settingsPeriodModeMatches,
      _ => p.mode,
    };

    final cards = <Widget>[
      SettingsSection(
        key: const ValueKey('settings-season-card'),
        title: l10n.settingsSeasonCurrent,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label ?? l10n.settingsSeasonNone,
                key: const ValueKey('settings-season-label'),
                style: SettingsRow.boardTitleStyle(t),
              ),
              if (label != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    l10n.settingsSeasonRange(
                      formatSettingsDate(p.seasonStartsOn),
                      formatSettingsDate(p.seasonEndsOn),
                      p.seasonMatchCount,
                    ),
                    style: SettingsRow.boardDetailStyle(t),
                  ),
                ),
              if (p.seasonExpired) ...[
                const SizedBox(height: 12),
                SettingsNotice(
                  key: const ValueKey('settings-season-expired'),
                  warning: true,
                  icon: PhosphorIconsDuotone.warning,
                  title: l10n.settingsSeasonExpiredTitle,
                  text: l10n.settingsSeasonExpired(label ?? ''),
                ),
              ],
              if (p.closedSeason case final closed?) ...[
                const SizedBox(height: 8),
                SettingsHint(l10n.settingsSeasonClosed(closed.label)),
              ],
            ],
          ),
        ),
      ),
      SettingsSection(
        key: const ValueKey('settings-periods-card'),
        title: l10n.settingsPeriodsTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Text(
                modeText,
                style: TextStyle(fontSize: 14, color: t.inkSoft),
              ),
            ),
            for (final row in p.periods) ...[
              const StickerDivider(),
              _PeriodTile(row: row),
            ],
          ],
        ),
      ),
      _BoardSeasonsLink(onTap: onOpenSeasons),
    ];

    final gap = settingsGap(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          cards[i],
        ],
      ],
    );
  }
}

/// "Seizoenen en periodes" als tikbare sticker (schaduw 4) met de rij van het
/// bord Profiel: tekening van 26, titel 700 16, uitleg 13 en een inktpijltje,
/// minstens 54 hoog.
class _BoardSeasonsLink extends StatelessWidget {
  const _BoardSeasonsLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return AppCard(
      key: const ValueKey('settings-open-seasons'),
      onTap: onTap,
      padding: SettingsRow.boardPadding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 30),
        child: Row(
          children: [
            const Glyph(GlyphName.agenda, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.settingsSeasonsManage,
                    style: SettingsRow.boardTitleStyle(t),
                  ),
                  Text(
                    l10n.settingsSeasonsManageHint,
                    style: SettingsRow.boardDetailStyle(t),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SettingsRow.boardChevron,
          ],
        ),
      ),
    );
  }
}

class _PeriodTile extends StatelessWidget {
  const _PeriodTile({required this.row});

  final PeriodRow row;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final range = row.endsOn == null
        ? l10n.settingsPeriodFrom(formatSettingsDate(row.startsOn))
        : '${formatSettingsDate(row.startsOn)} – '
              '${formatSettingsDate(row.endsOn)}';
    final played = row.targetMatches == null
        ? l10n.settingsPeriodPlayed(row.playedMatches)
        : l10n.settingsPeriodPlayedOf(row.playedMatches, row.targetMatches!);
    // De rij van het bord Profiel (12/14), naam 700 15, regel 13, afgesloten
    // als labeltje met inkrand.
    return Padding(
      key: ValueKey('settings-period-${row.id}'),
      padding: SettingsRow.boardPadding,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.name,
                  style: SettingsRow.boardTitleStyle(t).copyWith(fontSize: 15),
                ),
                Text(
                  '$range · $played',
                  style: SettingsRow.boardDetailStyle(t),
                ),
              ],
            ),
          ),
          if (row.isClosed) ...[
            const SizedBox(width: 12),
            SettingsTag(
              l10n.settingsPeriodClosed,
              key: ValueKey('settings-period-closed-${row.id}'),
            ),
          ],
        ],
      ),
    );
  }
}
