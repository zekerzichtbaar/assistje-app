import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';

/// Groepslabel per antwoord (`statusLabel` in de PWA).
String eventStatusLabel(AppLocalizations l10n, AttendanceStatus status) =>
    switch (status) {
      AttendanceStatus.present => l10n.eventDetailStatusPresent,
      AttendanceStatus.absent => l10n.eventDetailStatusAbsent,
      AttendanceStatus.nonplay => l10n.eventDetailStatusNonplay,
      AttendanceStatus.pending => l10n.eventDetailStatusPending,
    };

/// Statuskleuren van een antwoord.
AttendanceStatusStyle eventStatusStyle(
  BuildContext context,
  AttendanceStatus status,
) => AttendanceStatusStyle.of(context, AttendanceTone.fromApi(status.name));

/// Een groepskaart op de eventpagina: label met telling boven de kaart
/// ([SectionCard]).
///
/// Met [lifted] uit ligt de kaart plat (licht: rand zonder schaduw), voor
/// een sectie die alleen informeert of haar eigen knoppen heeft (regel 2
/// van het stickervel). In het donker maakt het niets uit.
class EventSectionCard extends StatelessWidget {
  const EventSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.titleColor,
    this.icon,
    this.glyph,
    this.count,
    this.lifted = true,
  });

  /// Schaduw onder de kaart (licht). Standaard aan, zoals [SectionCard].
  final bool lifted;

  /// Een telling gedempt achter het label ("AANWEZIG  15"), zoals elders.
  final int? count;
  final String title;
  final Widget child;
  final Widget? trailing;
  final Color? titleColor;
  final IconData? icon;

  /// Het getekende icoon in plaats van [icon].
  final GlyphName? glyph;

  @override
  Widget build(BuildContext context) {
    if (lifted) {
      return SectionCard(
        title: title,
        trailing: trailing,
        titleColor: titleColor,
        icon: icon,
        glyph: glyph,
        count: count,
        child: child,
      );
    }
    // De opbouw van [SectionCard], met een platte kaart.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(
          title,
          trailing: trailing,
          glyph: glyph,
          icon: icon,
          color: titleColor,
          count: count,
        ),
        AppCard(padding: EdgeInsets.zero, lifted: false, child: child),
      ],
    );
  }
}

/// Klein getal-pilletje in een statuskleur.
class CountPill extends StatelessWidget {
  const CountPill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Een telling als "2/5" gedempt rechts in de kop, in de
/// smalle cijferletter; waar een los getal achter het kopje niet past.
class MutedCount extends StatelessWidget {
  const MutedCount(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: DesignType.cond(
      fontSize: 13,
      color: AssistjeTokens.of(context).muted,
      height: 1.2,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
  );
}
