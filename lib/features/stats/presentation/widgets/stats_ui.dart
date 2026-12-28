import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/stats_models.dart';

/// Gedeelde stukjes voor de Statistieken- en Ranking-tab.

/// De tekst bij een mislukte aanroep. `404` betekent hier: de feature
/// `stats` staat uit voor dit team.
String statsErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  NotFoundException() => l10n.statsDisabled,
  final ApiException e when e.message != null => e.message!,
  _ => l10n.errorGeneric,
};

/// Toont een fouttoast (met trilling).
void showStatsError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  unawaited(Haptics.error());
  showAppToast(
    context,
    title: title,
    message: statsErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// De schermtitel. Draagt `Key('placeholder-title')` in elke staat: de
/// shell-tests lezen de schermtitel daarmee.
///
/// [glyph]: de tekening vóór de titel (de Ranking:
/// `<Glyph name="ranking" />` in de `PageHeader`).
class StatsScreenTitle extends StatelessWidget {
  const StatsScreenTitle(this.text, {super.key, this.glyph});

  final String text;
  final GlyphName? glyph;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    Widget title = Text(
      text,
      key: const Key('placeholder-title'),
      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: t.ink),
    );
    final glyph = this.glyph;
    if (glyph != null) {
      title = Row(
        children: [
          Glyph(glyph, size: 30),
          const SizedBox(width: 8),
          Flexible(child: title),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Semantics(container: true, header: true, child: title),
    );
  }
}

/// Een kop boven een blok.
class StatsSectionTitle extends StatelessWidget {
  const StatsSectionTitle(this.text, {super.key, this.icon, this.iconColor});

  final String text;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: SectionLabel(text, icon: icon, iconColor: iconColor),
  );
}

/// Laadstaat: een paar grijze kaarten.
class StatsLoading extends StatelessWidget {
  const StatsLoading({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      Skeleton(height: 40, radius: AssistjeTokens.radiusFull),
      SizedBox(height: 12),
      SkeletonList(),
    ],
  );
}

/// Foutstaat. Staan de statistieken uit (`404`, ook voor de Ranking), dan
/// zegt de titel dat en is er geen "Opnieuw proberen": nog eens tikken helpt
/// niet. Bij een echte fout wel: [title] ("… laden mislukt") met de knop.
class StatsErrorState extends StatelessWidget {
  const StatsErrorState({
    super.key,
    required this.title,
    required this.error,
    required this.onRetry,
    this.retryKey,
  });

  final String title;
  final Object? error;
  final VoidCallback onRetry;
  final Key? retryKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (error is NotFoundException) {
      return EmptyState(
        presenter: Presenter.daanPlayer,
        icon: PhosphorIconsDuotone.chartBar,
        title: l10n.statsDisabledTitle,
        description: l10n.statsDisabledBody,
      );
    }
    return EmptyState(
      presenter: Presenter.daanPlayer,
      icon: PhosphorIconsDuotone.warningCircle,
      title: title,
      description: statsErrorText(l10n, error),
      action: PrimaryButton(
        key: retryKey,
        label: l10n.retry,
        onPressed: onRetry,
      ),
    );
  }
}

/// Knop met het gekozen seizoen; opent een sheet om te wisselen. Alleen
/// tonen als er meer dan één seizoen is.
class SeasonPickerButton extends StatelessWidget {
  const SeasonPickerButton({
    super.key,
    required this.seasons,
    required this.selectedId,
    required this.onSelected,
    this.enabled = true,
    this.keyPrefix = 'stats',
    this.compact = false,
  });

  final List<SeasonOption> seasons;
  final int? selectedId;
  final ValueChanged<int> onSelected;
  final bool enabled;

  /// Een filterknop met alleen het seizoen (bord Stats); anders de
  /// brede kaartknop.
  final bool compact;

  /// Voorvoegsel van de widget-keys (`<prefix>-season-picker`,
  /// `<prefix>-season-<id>`).
  final String keyPrefix;

  String _label(AppLocalizations l10n, SeasonOption season) =>
      season.isActive ? season.label : l10n.statsSeasonClosed(season.label);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    SeasonOption? selected;
    for (final s in seasons) {
      if (s.id == selectedId) selected = s;
    }
    final label = selected == null ? '' : _label(l10n, selected);
    return AppOptionPicker<int>(
      key: ValueKey('$keyPrefix-season-picker'),
      icon: PhosphorIconsDuotone.calendarBlank,
      buttonLabel: l10n.statsSeasonButton(label),
      chipLabel: compact ? label : null,
      sheetTitle: l10n.statsSeasonPickerTitle,
      enabled: enabled,
      selected: selectedId,
      onSelected: onSelected,
      options: [
        for (final season in seasons)
          AppPickerOption(
            value: season.id,
            label: _label(l10n, season),
            key: ValueKey('$keyPrefix-season-${season.id}'),
          ),
      ],
    );
  }
}

/// Medaille voor plek 1–3, anders `null`.
String? podiumMedal(int rank) => switch (rank) {
  1 => '🥇',
  2 => '🥈',
  3 => '🥉',
  _ => null,
};

/// De vulling van een opkomstbalk (bord Stats): de soortkleur van het
/// stickervel. Training lila; een wedstrijd veldgroen, onder de 60% (de grens
/// van [attendanceStickerColor]) perzik.
Color attendanceKindColor(num pct, {required bool training}) {
  if (training) return AssistjeDesign.lilac;
  return pct < 60 ? AssistjeDesign.peach : AssistjeDesign.grass;
}

/// De vulling van een opkomstbalk in de stickerkleuren van assistje.nl:
/// gras vanaf 80%, geel vanaf 60%, daaronder perzik (geen verkeerslicht:
/// vol rood botst met rode clubs).
Color attendanceStickerColor(num pct) {
  if (pct >= 80) return AssistjeDesign.grass;
  if (pct >= 60) return AssistjeDesign.sun;
  return AssistjeDesign.peach;
}
