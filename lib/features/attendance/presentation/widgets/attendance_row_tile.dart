import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/agenda_b4.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../../lineup/presentation/widgets/lineup_ui.dart';
import '../../data/models/attendance_models.dart';

/// Eén persoon in de aanwezigheidslijst (`Trainer/Events/Attendance.tsx`) als
/// eigen kaart, zoals een kaart in de agenda: de foto met het rugnummer erop, naam met badges en positie, en rechts de
/// rondjes uit de agenda (vinkje, kruis, oog). Op een smal scherm staan de
/// rondjes onder de naam. De trainer zet het antwoord met één tik.
///
/// Een rij in de lijstkaart (geen eigen kaart; de rijen staan gescheiden door
/// een stippellijn, zie [AttendanceView]). Jouw eigen rij ([own]) is een
/// zon-gele sticker in de kaart (ronding 12, inkrand, schaduw 2, marge 6/2),
/// zoals jouw rij op het wedstrijddetail. Labels als smalle stickers, weghalen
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

  /// Smaller dan dit: de rondjes onder de naam in plaats van ernaast.
  static const double _stackBelow = 330;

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
      ),
    );

    final who = Row(
      children: [
        // Het rugnummer op de foto, zoals op de bank van de opstelling.
        SizedBox(
          width: 46,
          height: 42,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AppAvatar(name: row.name, imageUrl: row.avatarUrl),
              if (number != null)
                Positioned(
                  left: -2,
                  top: -4,
                  child: ShirtBadge(number: number, size: 18),
                ),
            ],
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      ),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: t.muted),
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
        ] else if (onRemove != null)
          IconButton(
            key: ValueKey('attendance-remove-${row.key}'),
            tooltip: l10n.attendanceRemoveGuest,
            onPressed: onRemove,
            icon: PhosphorIcon(
              PhosphorIconsRegular.trash,
              size: 18,
              color: t.muted,
            ),
          ),
      ],
    );

    final body = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _stackBelow) {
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
    const marginV = 2.0;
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
        background: AssistjeDesign.sun,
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
