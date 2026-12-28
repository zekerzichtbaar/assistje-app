import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/models/team_membership.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/glyph.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/event_detail_models.dart';

/// Eén knop naar een sub-scherm van het event.
class EventAction {
  const EventAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.path,
    this.primary = false,
    this.glyph,
    this.scoreSheet = false,
  });

  /// Sleutel in tests: `event-action-<id>`.
  final String id;
  final String label;
  final IconData icon;
  final String path;
  final bool primary;

  /// Het getekende icoon, als dat afwijkt van dat van [id].
  final GlyphName? glyph;

  /// Opent meteen het venster "Stand aanpassen" in plaats van [path] (het
  /// verslag blijft voor oude links en sporten met een statistiekenblad).
  final bool scoreSheet;
}

/// Welke knoppen bij dit event horen voor [membership] (de rijen
/// `TrainerActionLink` in `EventDetail.tsx`).
List<EventAction> eventActionsFor(
  AppLocalizations l10n,
  EventDetail event,
  TeamMembership membership, {
  required DateTime now,
}) {
  final base = AppRoutes.event(event.id);
  final trainer = membership.isTrainer || event.isTrainer;
  final canLineup = trainer || membership.can('lineup');
  final postMatch = membership.sport['match_stats_mode'] == 'postmatch';
  final upcoming = event.startsAt.isAfter(now);

  final attendance = EventAction(
    id: 'attendance',
    label: l10n.eventDetailActionAttendance,
    icon: PhosphorIconsDuotone.usersThree,
    path: '$base/attendance',
  );

  final actions = <EventAction>[];
  if (event.isMatch) {
    // Wie de wedstrijd bijhoudt, start hem op het live-scherm. Die knop moet
    // er dus al vóór de aftrap staan: vanaf twee uur ervoor, net als de
    // klokbediening op het web (`canControlClock` in `EventDetail.tsx`).
    final started = event.isLive || event.hasEnded;
    final canTrack =
        !started &&
        canLineup &&
        membership.hasFeature('live') &&
        !event.isCancelled &&
        event.startsAt.difference(now) < const Duration(hours: 2);
    // Rond de wedstrijd zelf is dit dé knop; weken later niet meer.
    final sinceKickoff = now.difference(event.startsAt);
    final kickoffNear = canTrack && sinceKickoff < const Duration(hours: 3);
    // Starten kan tot twaalf uur na de aanvang (de server negeert het
    // daarna). Later, of zonder live voor dit team, vul je op hetzelfde
    // scherm de doelpunten en wissels in. `has_board` zegt of dat kan.
    final live =
        started || (canTrack && sinceKickoff < const Duration(hours: 12));
    // A sport played in sets has nothing on the timeline; its result and
    // statistics are the report.
    if (live || (event.hasBoard && !postMatch)) {
      actions.add(
        EventAction(
          id: 'live',
          label: !live || event.hasEnded
              ? l10n.eventDetailActionTimeline
              : canTrack
              ? l10n.eventDetailActionTrackLive
              : l10n.eventDetailActionLive,
          icon: PhosphorIconsDuotone.broadcast,
          path: '$base/live',
          primary: event.isLive || kickoffNear,
        ),
      );
    }
    if (trainer || event.lineupShared || canLineup) {
      actions.add(
        EventAction(
          id: 'lineup',
          label: canLineup
              ? l10n.eventDetailActionLineup
              : l10n.eventDetailActionViewLineup,
          icon: PhosphorIconsDuotone.courtBasketball,
          path: '$base/lineup',
          primary: upcoming && !event.isLive && !kickoffNear,
        ),
      );
    }
    // De uitslag invullen hoort bij elke sport. Alleen een sport met een
    // statistiekenblad heeft er ook vóór de wedstrijd al iets aan, en houdt
    // het verslagscherm; de rest vult de stand meteen in, zonder tussenscherm.
    if (canLineup && (postMatch || (event.hasRun(now) && !event.isCancelled))) {
      actions.add(
        EventAction(
          id: 'report',
          label: postMatch
              ? l10n.eventDetailActionReport
              : l10n.eventDetailActionScore,
          icon: PhosphorIconsDuotone.chartBar,
          glyph: postMatch ? null : GlyphName.goal,
          path: '$base/report',
          primary: postMatch && event.hasRun(now) && !event.isCancelled,
          scoreSheet: !postMatch,
        ),
      );
      // After a match in sets the report is what you come for.
      if (actions.last.primary) actions.insert(0, actions.removeLast());
    }
    if (trainer) actions.add(attendance);
  } else if (event.isTraining) {
    if (trainer) actions.add(attendance);
    if (event.canAssignTeams) {
      actions.add(
        EventAction(
          id: 'teams',
          // Een team dat alleen punten telt, deelt niets in.
          label: membership.hasFeature('training_teams')
              ? l10n.eventDetailActionTeams
              : l10n.eventDetailActionPoints,
          icon: PhosphorIconsDuotone.shuffle,
          path: '$base/teams',
        ),
      );
    }
  } else if (trainer && !event.isCancelled) {
    actions.add(attendance);
  }
  return actions;
}

/// Rij met knoppen naar opstelling, verslag, aanwezigheid, live en teams.
class EventActionsRow extends StatelessWidget {
  const EventActionsRow({super.key, required this.actions, this.onScore});

  final List<EventAction> actions;

  /// Opent het venster "Stand aanpassen" (knoppen met
  /// [EventAction.scoreSheet]); zonder gaan die naar hun scherm.
  final VoidCallback? onScore;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      key: const ValueKey('event-actions'),
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in actions)
          _ActionPill(action: a, onScore: a.scoreSheet ? onScore : null),
      ],
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.action, this.onScore});

  final EventAction action;
  final VoidCallback? onScore;

  /// `TrainerActionLink`: een stickerknop in de kleine maat,
  /// primary of secondary, met het getekende icoon van de handeling.
  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final glyph =
        action.glyph ??
        switch (action.id) {
          'lineup' => GlyphName.tactics,
          'report' => GlyphName.chart,
          'attendance' => GlyphName.team,
          'teams' => GlyphName.shuffle,
          _ => null,
        };
    return AppButtonBase(
      key: ValueKey('event-action-${action.id}'),
      label: action.label,
      icon: glyph != null
          ? Glyph(glyph, size: 18)
          : AppIcon(action.icon, size: 16),
      onPressed: onScore ?? () => context.push(action.path),
      background: action.primary ? t.primary : AssistjeDesign.of(context).chip,
      foreground: action.primary ? t.primaryContrast : t.ink,
      size: AppButtonSize.sm,
    );
  }
}
