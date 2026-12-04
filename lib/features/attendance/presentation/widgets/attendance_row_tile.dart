import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/rsvp_fx.dart';
import '../../../event/presentation/widgets/event_section_card.dart';
import '../../data/models/attendance_models.dart';

/// Eén persoon in de aanwezigheidslijst (`Trainer/Events/Attendance.tsx`):
/// rugnummer, avatar, naam met badges (gast, staf, vakantie, vaste dag),
/// positie en het huidige antwoord. Tikken opent het antwoord-sheet; bij
/// een gast staat er een prullenbak naast.
class AttendanceRowTile extends StatelessWidget {
  const AttendanceRowTile({
    super.key,
    required this.row,
    required this.positionLabel,
    this.onTap,
    this.onRemove,
  });

  final AttendanceRow row;

  /// Wat er onder de naam staat (positienaam uit het sportprofiel).
  final String positionLabel;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final style = eventStatusStyle(context, row.status);
    final badges = _attendanceBadges(context, row);

    return Semantics(
      button: onTap != null,
      child: InkWell(
        key: ValueKey('attendance-row-${row.key}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: Text(
                  row.shirtNumber?.toString() ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: t.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              AppAvatar(name: row.name, imageUrl: row.avatarUrl),
              const SizedBox(width: 12),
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
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    if (badges.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: badges,
                        ),
                      ),
                    if (positionLabel.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          positionLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: t.muted),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CountPill(
                key: ValueKey('attendance-status-${row.key}'),
                label: eventStatusLabel(l10n, row.status),
                background: style.softBackground,
                foreground: style.softForeground,
              ),
              if (onRemove != null)
                IconButton(
                  key: ValueKey('attendance-remove-${row.key}'),
                  tooltip: l10n.attendanceRemoveGuest,
                  onPressed: onRemove,
                  icon: PhosphorIcon(
                    PhosphorIconsDuotone.trash,
                    size: 18,
                    color: t.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nieuwe stijl: één persoon met de antwoordknoppen eronder, zoals
/// `Trainer/Events/Attendance.tsx`: rugnummer, avatar, naam met badges en
/// positie, een prullenbak bij een gast, en daaronder de pillen "Aanwezig",
/// "Afwezig" en "Kijken". De trainer zet het antwoord met één tik.
class AttendanceAnswerTile extends StatelessWidget {
  const AttendanceAnswerTile({
    super.key,
    required this.row,
    required this.positionLabel,
    required this.options,
    required this.fx,
    this.onAnswer,
    this.onRemove,
  });

  final AttendanceRow row;
  final String positionLabel;

  /// De knoppen onder de naam (zonder "open"; bij een activiteit geen
  /// "kijken").
  final List<AttendanceStatus> options;

  /// Welke knop net gekozen is (plof en streepjes).
  final RsvpFxState fx;

  /// `null` = niet te wijzigen (afgelast, op slot, of geen id).
  final ValueChanged<AttendanceStatus>? onAnswer;
  final VoidCallback? onRemove;

  /// De fx-sleutel van knop [status] in rij [row] (`player-37-present`).
  static String fxKey(AttendanceRow row, AttendanceStatus status) =>
      '${row.key}-${status.name}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final badges = _attendanceBadges(context, row);
    final onAnswer = this.onAnswer;

    return Padding(
      key: ValueKey('attendance-row-${row.key}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 20,
                child: Text(
                  row.shirtNumber?.toString() ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: t.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              AppAvatar(name: row.name, imageUrl: row.avatarUrl),
              const SizedBox(width: 12),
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
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    if (badges.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: badges,
                        ),
                      ),
                    if (positionLabel.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          positionLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: t.muted),
                        ),
                      ),
                  ],
                ),
              ),
              if (onRemove != null)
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
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: AttendanceAnswerPill(
                    key: ValueKey(
                      'attendance-answer-${fxKey(row, options[i])}',
                    ),
                    status: options[i],
                    label: eventStatusLabel(l10n, options[i]),
                    selected: row.status == options[i],
                    playing:
                        row.status == options[i] &&
                        fx.playing(fxKey(row, options[i])),
                    playKey: fx.n,
                    onTap: onAnswer == null ? null : () => onAnswer(options[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Eén antwoordknop (`btnClass` in `Attendance.tsx`): een pil die stil is
/// (dunne lijn, wit) tot hij gekozen is; dan de lichte tint van het antwoord
/// met een inkrand, net als de rondjes in de agenda. Geen vol rood voor
/// afwezig. Bij een tik ploft hij; "Aanwezig" spat er streepjes bij.
class AttendanceAnswerPill extends StatelessWidget {
  const AttendanceAnswerPill({
    super.key,
    required this.status,
    required this.label,
    required this.selected,
    required this.playing,
    required this.playKey,
    this.onTap,
  });

  final AttendanceStatus status;
  final String label;
  final bool selected;

  /// Net gekozen: plof (en bij aanwezig de streepjes).
  final bool playing;
  final int playKey;
  final VoidCallback? onTap;

  /// Achtergrond en tekst van het gekozen antwoord; licht de vaste tinten,
  /// donker `<kleur>-500/25` met `<kleur>-200`.
  static (Color, Color) chosenColors(AttendanceStatus status, bool dark) =>
      switch (status) {
        AttendanceStatus.present =>
          dark
              ? (const Color(0x4010B981), const Color(0xFFA7F3D0))
              : (AssistjeDesign.chosenPresent, const Color(0xFF0D5C34)),
        AttendanceStatus.absent =>
          dark
              ? (const Color(0x40EF4444), const Color(0xFFFECACA))
              : (AssistjeDesign.chosenAbsent, const Color(0xFF8F1010)),
        _ =>
          dark
              ? (const Color(0x4006B6D4), const Color(0xFFA5F3FC))
              : (AssistjeDesign.chosenWatching, const Color(0xFF0A4F57)),
      };

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (chosenBg, chosenFg) = chosenColors(status, dark);

    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 40,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: ShapeDecoration(
        color: selected ? chosenBg : t.surface,
        shape: StadiumBorder(
          side: selected
              ? BorderSide(color: t.ink, width: 2)
              : BorderSide(color: t.line, width: 1.5),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: selected ? chosenFg : t.inkSoft,
        ),
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      excludeSemantics: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Tikvlak 44 pt hoog; de pil zelf is 40.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: RsvpBurstHost(
            playing: playing && status == AttendanceStatus.present,
            playKey: playKey,
            outset: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: RsvpPop(playing: playing, playKey: playKey, child: pill),
          ),
        ),
      ),
    );
  }
}

/// De labels achter de naam: gast, staf, vakantie en vaste dag.
List<Widget> _attendanceBadges(BuildContext context, AttendanceRow row) {
  final l10n = AppLocalizations.of(context);
  final t = AssistjeTokens.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  final vacation = row.vacationNote;
  return <Widget>[
    if (row.isGuest)
      _Badge(
        label: l10n.attendanceGuestBadge,
        background: dark ? const Color(0x33F59E0B) : StatusColors.amber100,
        foreground: dark ? StatusColors.amber200 : StatusColors.amber900,
      ),
    if (row.isStaff)
      _Badge(
        label: l10n.attendanceStaffBadge,
        background: dark ? const Color(0x336366F1) : const Color(0xFFE0E7FF),
        foreground: dark ? const Color(0xFFC7D2FE) : const Color(0xFF312E81),
      ),
    if (vacation != null && vacation.isNotEmpty)
      _Badge(
        key: ValueKey('attendance-vacation-${row.key}'),
        label: vacation,
        icon: PhosphorIconsDuotone.island,
        background: dark ? const Color(0x330EA5E9) : StatusColors.sky100,
        foreground: dark ? const Color(0xFF7DD3FC) : const Color(0xFF075985),
      ),
    if (row.standingAbsent)
      _Badge(
        key: ValueKey('attendance-standing-${row.key}'),
        label: l10n.attendanceStandingBadge,
        icon: PhosphorIconsDuotone.calendarX,
        background: t.raised,
        foreground: t.inkSoft,
      ),
  ];
}

class _Badge extends StatelessWidget {
  const _Badge({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusSm + 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            PhosphorIcon(icon!, size: 11, color: foreground),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
