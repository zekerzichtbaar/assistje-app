import 'package:flutter/material.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is,
/// anders een algemene melding.
String rosterErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  final ApiException e when e.message != null => e.message!,
  _ => l10n.errorGeneric,
};

/// Toont een fouttoast (met trilling).
void showRosterError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: rosterErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Klein label in een statuskleur: geblesseerd, vakantie, gast, aanvoerder.
class RosterBadge extends StatelessWidget {
  const RosterBadge({
    super.key,
    required this.label,
    required this.tone,
    this.large = false,
  });

  /// Gast/aanvoerder: perzik in licht (amber werd perzik, zoals de
  /// waarschuwingen; zon-geel is voor "jij"), het huisstijlgeel in donker.
  const RosterBadge.amber({super.key, required this.label, this.large = false})
    : tone = null;

  final String label;

  /// `null` = gast/aanvoerder.
  final AttendanceTone? tone;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final tone = this.tone;
    final dark = AssistjeDesign.of(context).dark;
    // Een stickerlabel in de tint van de status (dezelfde als de gekozen
    // RSVP-rondjes). Alleen informatie, dus geen schaduw.
    return StickerTag(
      label: label,
      large: large,
      fill: switch (tone) {
        null => dark ? AssistjeDesign.sun : AssistjeDesign.peach,
        AttendanceTone.present => AssistjeDesign.chosenPresent,
        AttendanceTone.absent ||
        AttendanceTone.injury => AssistjeDesign.chosenAbsent,
        AttendanceTone.watch ||
        AttendanceTone.vacation => AssistjeDesign.chosenWatching,
        AttendanceTone.pending => Colors.white,
      },
    );
  }
}

/// Een kaart met een kopregel (`CardTitle` in de PWA) en rijen eronder.
///
/// Licht: het label in de smalle hoofdletter boven een stickerkaart met
/// stippellijnen tussen de rijen. De kaart heeft alleen een schaduw als er
/// iets in te tikken is ([lifted]); een rij uit [stickerRows] is zelf een
/// sticker en krijgt geen stippellijn erboven of eronder. Donker: de
/// [SectionCard] van altijd.
class RosterSectionCard extends StatelessWidget {
  const RosterSectionCard({
    super.key,
    required this.title,
    required this.children,
    this.icon,
    this.iconColor,
    this.glyph,
    this.trailing,
    this.lifted = false,
    this.stickerRows = const {},
  });

  final String title;
  final List<Widget> children;
  final IconData? icon;
  final Color? iconColor;

  /// Het getekende icoon in de kop (`<Glyph … size={18} />` in
  /// `CardTitle`), in plaats van [icon].
  final GlyphName? glyph;
  final Widget? trailing;

  /// Schaduw onder de kaart (licht): alleen als de rijen tikbaar zijn.
  final bool lifted;

  /// De indexen van rijen die zelf een sticker zijn (jouw rij, licht).
  final Set<int> stickerRows;

  @override
  Widget build(BuildContext context) {
    final dark = AssistjeDesign.of(context).dark;
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0 &&
              (dark ||
                  !(stickerRows.contains(i - 1) || stickerRows.contains(i))))
            const StickerDivider(),
          children[i],
        ],
      ],
    );
    if (dark) {
      return SectionCard(
        title: title,
        glyph: glyph,
        icon: icon,
        iconColor: iconColor,
        trailing: trailing,
        child: rows,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(title, trailing: trailing, glyph: glyph, icon: icon),
        AppCard(padding: EdgeInsets.zero, lifted: lifted, child: rows),
      ],
    );
  }
}
