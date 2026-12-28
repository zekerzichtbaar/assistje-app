import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/agenda_b4.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../data/models/attendance_models.dart';

/// Eén persoon in de aanwezigheidslijst (`Trainer/Events/Attendance.tsx`) als
/// eigen kaart, zoals een kaart in de agenda: de foto met het rugnummer erop, naam met badges en positie, en rechts de
/// rondjes uit de agenda (vinkje, kruis, oog). Ook op een iPhone SE staan
/// naam en rondjes naast elkaar (de naam mag over twee regels), zodat er meer
/// mensen in beeld passen. De rondjes gaan onder de naam op een nog smaller
/// scherm, bij grote tekst, bij een gast met prullenbak op de SE, en bij een
/// rij waarvan de naam of een label (een lange vakantie) ernaast niet zou
/// passen: afkappen doen we niet. De trainer zet het antwoord met één tik.
///
/// Een rij in de lijstkaart (geen eigen kaart; de rijen staan gescheiden door
/// een stippellijn, zie [AttendanceView]). Jouw eigen rij ([own]) is een
/// zon-gele sticker in de kaart (ronding 12, inkrand, schaduw 2, marge 6/2),
/// zoals jouw rij op het wedstrijddetail, met je naam en het label "Jij". Labels als smalle stickers, weghalen
/// als icoonknop van 44.
class AttendanceAnswerTile extends StatelessWidget {
  const AttendanceAnswerTile({
    super.key,
    required this.row,
    required this.positionLabel,
    required this.options,
    this.onAnswer,
    this.onRemove,
    this.own = false,
  });

  /// Dit ben jij (de trainer zelf).
  final bool own;

  final AttendanceRow row;
  final String positionLabel;

  /// De rondjes (zonder "open"; bij een activiteit geen "kijken").
  final List<AttendanceStatus> options;

  /// `null` = niet te wijzigen (afgelast, op slot, of geen id).
  final ValueChanged<AttendanceStatus>? onAnswer;
  final VoidCallback? onRemove;

  /// Smaller dan dit: de rondjes onder de naam in plaats van ernaast. Op de
  /// SE is er 309: de naam houdt daar zo'n 110 over.
  static const double _stackBelow = 300;

  /// Wat de prullenbak van een gast (44 + 8) de naam kost; zonder deze marge
  /// bleef er op de SE maar een woord per regel over.
  static const double _removeWidth = 52;

  /// De foto met zijn marges (4 + 40 + 2) en de ruimte tot de naam (10).
  static const double _leadWidth = 56;

  /// Tikvlakken van 44 met 1 ertussen ([B4RsvpDots], `gap` 5).
  double get _dotsWidth => options.length * 44.0 + (options.length - 1);

  static const _nameStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );
  static const _positionStyle = TextStyle(fontSize: 13);

  /// De letter van [YouTag] (om te meten of hij naast de naam past).
  static final _youStyle = DesignType.cond(
    fontSize: 11,
    height: 1.2,
    letterSpacing: 11 * 0.06,
  );

  /// Wat [YouTag] om zijn tekst heen nodig heeft: binnenruimte 2 × 8, rand
  /// 2 × 2, 6 ruimte ervoor en 2 extra voor de scheve stand en afronding.
  static const double _youChrome = 16 + 4 + 6 + 2;

  /// Past de naamkolom naast de rondjes zonder dat er iets afgekapt wordt? De
  /// naam mag over twee regels, de positie en elk label (zoals een lange
  /// vakantie) op één. Past het niet, dan gaan bij deze rij de rondjes eronder.
  bool _fitsBeside(BuildContext context, double width) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    var room = width - _leadWidth - 8 - _dotsWidth;
    if (onRemove != null) room -= _removeWidth;
    if (room <= 0) return false;

    bool fits(String text, TextStyle style, double room, {int lines = 1}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: lines,
      )..layout(maxWidth: room);
      final ok = !painter.didExceedMaxLines;
      painter.dispose();
      return ok;
    }

    final l10n = AppLocalizations.of(context);
    // Het blessure-stickertje (6 + 18) en bij jouw rij het label "Jij" staan
    // naast de naam.
    var nameRoom = room - (row.isInjured ? 24 : 0);
    if (own) {
      final painter = TextPainter(
        text: TextSpan(
          text: l10n.eventDetailYou.toUpperCase(),
          style: base.merge(_youStyle),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      nameRoom -= painter.width + _youChrome;
      painter.dispose();
    }
    if (!fits(row.name, _nameStyle, nameRoom, lines: 2)) return false;
    if (positionLabel.isNotEmpty &&
        !fits(positionLabel, _positionStyle, room)) {
      return false;
    }
    for (final (label, leading) in _badgeLabels(l10n, row)) {
      // De rand en binnenruimte van een klein [EventStickerTag], met het
      // icoontje (11, in een vak van 14) en 5 ruimte ervoor; 1 extra tegen
      // afronding.
      final chrome = (leading ? 7 + 19 : 6) + 6 + 2.4 + 1;
      if (!fits(label.toUpperCase(), _badgeStyle, room - chrome)) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);

    final badges = _boardBadges(context, row);
    final onAnswer = this.onAnswer;
    final number = row.shirtNumber;

    final dots = KeyedSubtree(
      key: ValueKey('attendance-answers-${row.key}'),
      child: B4RsvpDots(
        options: options,
        selected: row.status,
        interactive: (_) => onAnswer != null,
        onPick: (status) => onAnswer?.call(status),
        // De trainer zet hier andermans antwoord.
        ownAnswer: false,
        who: row.name,
      ),
    );

    final who = Row(
      children: [
        // Het rugnummer op de foto, zoals op de bank van de opstelling.
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 2, 0),
          child: AppAvatar(
            name: row.name,
            imageUrl: row.avatarUrl,
            shirtNumber: number,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      row.name,
                      maxLines: fitLines(context, 2),
                      overflow: TextOverflow.ellipsis,
                      style: _nameStyle.copyWith(color: t.ink),
                    ),
                  ),
                  if (row.isInjured) ...[
                    const SizedBox(width: 6),
                    StatusSticker.injured(
                      key: ValueKey('attendance-injured-${row.key}'),
                      label: l10n.eventDetailInjuredBadge,
                      size: 18,
                    ),
                  ],
                  // Je naam plus het label "Jij" (niet alleen de kleur); op
                  // de gele sticker is het label wit, zoals bij Stats.
                  if (own) ...[
                    const SizedBox(width: 6),
                    YouTag(
                      key: const ValueKey('attendance-row-you'),
                      label: l10n.eventDetailYou,
                      fill: Colors.white,
                    ),
                  ],
                ],
              ),
              if (badges.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Wrap(spacing: 6, runSpacing: 4, children: badges),
                ),
              if (positionLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    positionLabel,
                    maxLines: fitLines(context),
                    overflow: TextOverflow.ellipsis,
                    style: _positionStyle.copyWith(color: t.muted),
                  ),
                ),
            ],
          ),
        ),
        if (onRemove != null) ...[
          const SizedBox(width: 8),
          StickerIconButton(
            label: l10n.attendanceRemoveGuest,
            tapKey: ValueKey('attendance-remove-${row.key}'),
            haptic: false,
            onTap: onRemove,
            icon: PhosphorIcon(PhosphorIconsBold.trash, size: 18, color: t.ink),
          ),
        ],
      ],
    );

    final body = LayoutBuilder(
      builder: (context, constraints) {
        final stackBelow = _stackBelow + (onRemove != null ? _removeWidth : 0);
        // Bij grote tekst naast de rondjes breekt de naam midden in een woord.
        if (largeText(context) ||
            constraints.maxWidth < stackBelow ||
            !_fitsBeside(context, constraints.maxWidth)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              who,
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerRight, child: dots),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: who),
            const SizedBox(width: 8),
            dots,
          ],
        );
      },
    );

    final key = ValueKey('attendance-row-${row.key}');
    if (!own) {
      return Padding(
        key: key,
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
        child: body,
      );
    }
    // Jouw rij: de marge gaat van de binnenruimte af, zodat de namen
    // recht onder elkaar blijven staan; de rand kost geen ruimte.
    const marginH = 6.0;
    const marginV = 6.0;
    final radius = BorderRadius.circular(12);
    return Container(
      key: key,
      margin: const EdgeInsets.symmetric(
        horizontal: marginH,
        vertical: marginV,
      ),
      padding: const EdgeInsets.fromLTRB(
        16 - marginH,
        12 - marginV,
        14 - marginH,
        12 - marginV,
      ),
      decoration: BoxDecoration(
        color: AssistjeDesign.sun,
        borderRadius: radius,
        boxShadow: design.shadow(StickerLift.dot),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: KeyedSubtree(
        key: const ValueKey('attendance-row-own'),
        child: body,
      ),
    );
  }
}

/// De tekst van een klein [EventStickerTag] (om te meten of hij past).
final _badgeStyle = DesignType.cond(
  fontSize: 10,
  height: 1.15,
  letterSpacing: 10 * 0.06,
);

/// De labels onder de naam: de tekst en of er een icoontje voor staat.
List<(String, bool)> _badgeLabels(AppLocalizations l10n, AttendanceRow row) {
  final vacation = row.vacationNote;
  return [
    if (row.isGuest) (l10n.attendanceGuestBadge, false),
    if (row.isStaff) (l10n.attendanceStaffBadge, false),
    if (vacation != null && vacation.isNotEmpty) (vacation, true),
    if (row.standingAbsent) (l10n.attendanceStandingBadge, true),
  ];
}

/// Dezelfde labels als smalle stickertjes ([EventStickerTag], cond in
/// hoofdletters), in dezelfde tinten.
List<Widget> _boardBadges(BuildContext context, AttendanceRow row) {
  final l10n = AppLocalizations.of(context);
  final vacation = row.vacationNote;
  Widget icon(IconData icon) =>
      AppIcon(icon, size: 11, color: AssistjeDesign.ink);
  return <Widget>[
    if (row.isGuest)
      EventStickerTag(
        label: l10n.attendanceGuestBadge,
        background: AssistjeDesign.peach,
        small: true,
      ),
    if (row.isStaff)
      EventStickerTag(
        label: l10n.attendanceStaffBadge,
        background: AssistjeDesign.lilac,
        small: true,
      ),
    if (vacation != null && vacation.isNotEmpty)
      EventStickerTag(
        key: ValueKey('attendance-vacation-${row.key}'),
        label: vacation,
        leading: icon(PhosphorIconsBold.island),
        background: AssistjeDesign.ice,
        small: true,
      ),
    if (row.standingAbsent)
      EventStickerTag(
        key: ValueKey('attendance-standing-${row.key}'),
        label: l10n.attendanceStandingBadge,
        leading: icon(PhosphorIconsBold.calendarX),
        small: true,
      ),
  ];
}
