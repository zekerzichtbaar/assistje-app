import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/agenda_b4.dart';
import '../../../event/presentation/widgets/event_section_card.dart';
import '../../../lineup/presentation/widgets/lineup_ui.dart';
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

/// Nieuwe stijl: één persoon als eigen kaart, zoals een kaart in de agenda:
/// de foto met het rugnummer erop, naam met badges en positie, en rechts de
/// rondjes uit de agenda (vinkje, kruis, oog). Op een smal scherm staan de
/// rondjes onder de naam. De trainer zet het antwoord met één tik.
class AttendanceAnswerTile extends StatelessWidget {
  const AttendanceAnswerTile({
    super.key,
    required this.row,
    required this.positionLabel,
    required this.options,
    this.onAnswer,
    this.onRemove,
  });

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
    final badges = _attendanceBadges(context, row);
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
    );

    return AppCard(
      key: ValueKey('attendance-row-${row.key}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: LayoutBuilder(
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
  if (AssistjeDesign.isNextOf(context)) {
    // Nieuwe stijl: stickertjes in de huisstijlkleuren met inkt (gast geel,
    // staf lila, vakantie ijsblauw, vaste dag wit).
    return <Widget>[
      if (row.isGuest)
        _Badge(
          label: l10n.attendanceGuestBadge,
          background: AssistjeDesign.sun,
          foreground: AssistjeDesign.ink,
          sticker: true,
        ),
      if (row.isStaff)
        _Badge(
          label: l10n.attendanceStaffBadge,
          background: AssistjeDesign.lilac,
          foreground: AssistjeDesign.ink,
          sticker: true,
        ),
      if (vacation != null && vacation.isNotEmpty)
        _Badge(
          key: ValueKey('attendance-vacation-${row.key}'),
          label: vacation,
          icon: PhosphorIconsBold.island,
          background: AssistjeDesign.ice,
          foreground: AssistjeDesign.ink,
          sticker: true,
        ),
      if (row.standingAbsent)
        _Badge(
          key: ValueKey('attendance-standing-${row.key}'),
          label: l10n.attendanceStandingBadge,
          icon: PhosphorIconsBold.calendarX,
          background: Colors.white,
          foreground: AssistjeDesign.ink,
          sticker: true,
        ),
    ];
  }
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
    this.sticker = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  /// Nieuwe stijl: dunne inkrand, vettere letter.
  final bool sticker;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusSm + 2),
        border: sticker ? Border.all(color: AssistjeDesign.ink) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: 11, color: foreground),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: sticker ? FontWeight.w700 : FontWeight.w500,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
