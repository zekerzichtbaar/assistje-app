import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/theme/theme_providers.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../agenda/application/agenda_controller.dart';
import '../../agenda/application/calendar_feed.dart';
import '../../agenda/application/rsvp_tip.dart';
import '../../agenda/data/models/agenda_models.dart';
import '../../agenda/presentation/widgets/absence_reason_sheet.dart';
import '../../agenda/presentation/widgets/agenda_b4.dart' show b4MapsUrl;
import '../../onboarding/presentation/widgets/intro_notifications.dart';
import '../../report/application/report_controller.dart';
import '../../report/presentation/widgets/flag_duty_sheet.dart';
import '../../report/presentation/widgets/report_ui.dart';
import '../../report/presentation/widgets/score_sheet.dart';
import '../../savings/data/models/savings_models.dart';
import '../../savings/data/savings_repository.dart';
import '../../savings/presentation/savings_form_screen.dart';
import '../../savings/presentation/savings_pot_screen.dart';
import '../application/event_detail_controller.dart';
import '../application/match_recap.dart';
import '../data/models/event_detail_models.dart';
import 'widgets/event_actions.dart';
import 'widgets/event_carpool_section.dart';
import 'widgets/event_detail_skeleton.dart';
import 'widgets/event_duties_section.dart';
import 'widgets/event_info_card.dart';
import 'widgets/event_match_hero.dart';
import 'widgets/event_motm_section.dart';
import 'widgets/event_nudge_button.dart';
import 'widgets/event_players_section.dart';
import 'widgets/event_recap_card.dart';
import 'widgets/event_responses_card.dart';
import 'widgets/event_rsvp_section.dart';
import 'widgets/event_savings_section.dart';
import 'widgets/event_trainer_actions.dart';

/// De eventpagina (`Pages/Player/EventDetail.tsx`): info, je eigen RSVP,
/// knoppen naar opstelling/aanwezigheid/live, de opkomst, speler van de
/// wedstrijd, carpool en de lijst per antwoord. Trekken = verversen.
///
/// Opzet (geen eigen bord; de regels van het stickervel): 18 van de kant, bij
/// een wedstrijd de kop van het bord Wedstrijd, tikbare kaarten met schaduw en
/// informerende plat. Daan legt een afgelasting uit en vertelt het als er
/// niemand in de lijst staat (hooguit één Daan per scherm).
class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.eventId});

  /// Id van het evenement uit het pad (al geparsed door de router).
  final int eventId;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  EventKey _key(int teamId) => (teamId: teamId, eventId: widget.eventId);

  EventDetailController _controller(int teamId) =>
      ref.read(eventDetailControllerProvider(_key(teamId)).notifier);

  String _errorText(Object? error) {
    final l10n = AppLocalizations.of(context);
    return switch (error) {
      NetworkException() => l10n.errorNetwork,
      NotFoundException() => l10n.eventDetailNotFound,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };
  }

  void _toastError(String title, Object? error) {
    if (!mounted) return;
    unawaited(Haptics.error());
    showAppToast(
      context,
      title: title,
      message: _errorText(error),
      variant: AppToastVariant.error,
      closeLabel: AppLocalizations.of(context).close,
    );
  }

  /// De spaarpot van deze activiteit openen (zoals vanuit de Spaarpot).
  Future<void> _openPot(int teamId, int potId) async {
    unawaited(Haptics.light());
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => SavingsPotScreen(teamId: teamId, potId: potId),
      ),
    );
    if (mounted) await _refresh(teamId);
  }

  /// "Inleg vragen": het spaarpotformulier met deze activiteit voorgezet;
  /// daarna de nieuwe pot openen.
  Future<void> _startSavings(int teamId) async {
    unawaited(Haptics.light());
    final repository = ref.read(savingsRepositoryProvider);
    SavingsPot? created;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<bool>(
        builder: (_) => SavingsFormScreen(
          teamId: teamId,
          eventId: widget.eventId,
          onSubmit: (draft) async {
            try {
              created = await repository.createPot(teamId, draft);
              return null;
            } on Object catch (error) {
              return error;
            }
          },
        ),
      ),
    );
    final pot = created;
    if (pot == null || !mounted) return;
    showAppToast(
      context,
      title: AppLocalizations.of(context).eventSavingsCreated,
      closeLabel: AppLocalizations.of(context).close,
    );
    await _openPot(teamId, pot.id);
  }

  bool _flagBusy = false;

  /// De vlaggers indelen: dezelfde sheet als in het verslag, met de verse
  /// beurten en kandidaten van de server.
  Future<void> _editFlag(int teamId) async {
    if (_flagBusy) return;
    _flagBusy = true;
    unawaited(Haptics.light());
    final provider = flagDutyControllerProvider(_key(teamId));
    // Houdt de provider (autoDispose) vast zolang de sheet openstaat.
    final subscription = ref.listenManual(provider, (_, _) {});
    try {
      final flag = await ref.read(provider.future);
      if (!mounted || flag == null) return;
      final saved = await showFlagDutySheet(
        context,
        flag: flag,
        onSave: (shifts) => ref.read(provider.notifier).save(shifts),
      );
      if ((saved ?? false) && mounted) {
        showReportSuccess(context, AppLocalizations.of(context).reportSaved);
      }
    } on Object catch (error) {
      if (mounted) {
        _toastError(AppLocalizations.of(context).reportFlagLoadError, error);
      }
    } finally {
      subscription.close();
      _flagBusy = false;
    }
  }

  bool _scoreBusy = false;

  /// "Uitslag": meteen het venster "Stand aanpassen", zonder het verslag
  /// ertussen. Het verslag levert de stand en het scoremodel.
  Future<void> _editScore(int teamId) async {
    if (_scoreBusy) return;
    _scoreBusy = true;
    unawaited(Haptics.light());
    final provider = reportControllerProvider(_key(teamId));
    // Houdt de provider (autoDispose) vast zolang het venster openstaat.
    final subscription = ref.listenManual(provider, (_, _) {});
    try {
      final report = await ref.read(provider.future);
      if (!mounted) return;
      final controller = ref.read(provider.notifier);
      final saved = await showScoreSheet(
        context,
        report: report,
        onSaveScore: controller.saveScore,
        onSaveSets: controller.saveSets,
      );
      if ((saved ?? false) && mounted) {
        showReportSuccess(context, AppLocalizations.of(context).reportSaved);
      }
    } on Object catch (error) {
      if (mounted) {
        _toastError(AppLocalizations.of(context).eventScoreLoadError, error);
      }
    } finally {
      subscription.close();
      _scoreBusy = false;
    }
  }

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showAppToast(
        context,
        title: _errorText(error),
        variant: AppToastVariant.error,
        closeLabel: AppLocalizations.of(context).close,
      );
    }
  }

  /// The reason that could not be saved, so you need not type it again.
  String? _unsavedReason;

  Future<void> _rsvp(
    TeamMembership membership,
    AttendanceStatus option, {
    String? reason,
  }) async {
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    if (reason == null) unawaited(Haptics.light());
    // De stand van vóór de tik, voor wat Daan erop zegt.
    final before = ref.read(eventDetailControllerProvider(_key(teamId))).value;
    final outcome = await _controller(teamId).rsvp(
      option,
      reason: reason,
      askReasonFirst: membership.hasFeature('absence_reason'),
    );
    if (!mounted) return;
    switch (outcome) {
      case RsvpSaved():
        _unsavedReason = null;
        unawaited(Haptics.success());
        // De eerste reactie: de Daan-tip in de agenda hoeft niet meer.
        unawaited(markRsvpTipSeen(ref));
        if (before != null && option != before.myStatus) {
          _presenterSays(l10n, before, option);
        }
        // Nog niets besloten over meldingen? Nu, na de uitleg, vragen.
        unawaited(offerPushAfterRsvp(context, ref));
      case RsvpUnchanged():
        break;
      case RsvpNeedsReason(:final message):
        final event = ref
            .read(eventDetailControllerProvider(_key(teamId)))
            .value;
        final given = await showAbsenceReasonSheet(
          context,
          status: option,
          error: message,
          initial: _unsavedReason,
          subtitle: event == null
              ? null
              : absenceReasonSubtitle(
                  l10n,
                  type: event.type,
                  competition: event.competition,
                  startsAt: event.startsAt,
                ),
        );
        if (given == null || !mounted) return;
        await _rsvp(membership, option, reason: given);
      case RsvpFailed(:final error):
        _unsavedReason = reason;
        _toastError(l10n.agendaSaveFailed, error);
    }
  }

  Future<void> _vote(int teamId, int? playerId) async {
    final l10n = AppLocalizations.of(context);
    unawaited(playerId == null ? Haptics.light() : Haptics.success());
    final controller = _controller(teamId);
    final error = playerId == null
        ? await controller.unvoteMotm()
        : await controller.voteMotm(playerId);
    if (error != null) {
      _toastError(l10n.eventDetailMotmFailed, error);
      return;
    }
    if (playerId == null || !mounted) return;
    final motm = ref
        .read(eventDetailControllerProvider(_key(teamId)))
        .value
        ?.motm;
    final name = motm?.eligible
        .where((c) => c.id == playerId)
        .firstOrNull
        ?.name;
    if (name == null || name.isEmpty) return;
    final closes = motm?.closesAt;
    showPresenterNote(
      context,
      l10n.presenterMotmVotedTitle(name),
      body: closes == null
          ? l10n.presenterMotmVotedBodyOpen
          : l10n.presenterMotmVotedBody(
              DateFormat('EEE d MMM HH:mm', 'nl').format(closes.toLocal()),
            ),
    );
  }

  /// Daan zegt iets terug op je antwoord, zoals in de agenda: wie er nu komen
  /// bij "Ik ben er", anders een regel bij afmelden of "kijken".
  void _presenterSays(
    AppLocalizations l10n,
    EventDetail before,
    AttendanceStatus option,
  ) {
    final type = before.type.name;
    final line = switch (option) {
      AttendanceStatus.present => presenterCheerForRsvp(
        l10n,
        before.playerCounts.present + 1,
        type,
      ),
      AttendanceStatus.absent => presenterLineForAbsent(l10n, type),
      AttendanceStatus.nonplay => presenterLineForWatching(l10n, type),
      AttendanceStatus.pending => null,
    };
    if (line == null) return;
    showPresenterNote(
      context,
      line.title,
      body: line.body,
      presenter: switch (option) {
        AttendanceStatus.present => Presenter.daanPlayer,
        AttendanceStatus.nonplay => Presenter.daanSupporter,
        _ => Presenter.daan,
      },
    );
  }

  /// Won jij de stemming, dan komt Daan het één keer groot vertellen (per
  /// wedstrijd onthouden op dit toestel).
  bool _motmWinChecked = false;

  void _maybeCelebrateMotm(EventDetail event) {
    if (_motmWinChecked) return;
    final motm = event.motm;
    if (motm == null || motm.isOpen || motm.opensAfter) return;
    _motmWinChecked = true;
    final win = motmWinFor(motm);
    if (win == null) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final key = 'motm-win-shown-${event.id}';
    if (prefs.getBool(key) ?? false) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await prefs.setBool(key, true);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      unawaited(
        showPresenterMoment(
          context,
          title: l10n.presenterMotmWinTitle,
          lines: [
            win.shared
                ? l10n.presenterMotmWinShared
                : l10n.presenterMotmWinVotes(win.votes),
            l10n.presenterMotmWinDaan,
          ],
          buttonLabel: l10n.presenterMotmWinButton,
        ),
      );
    });
  }

  /// The carpool sheet closes before the server is done.
  bool _carpoolBusy = false;

  Future<void> _saveCarpool(int teamId, CarpoolChoice choice) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _carpoolBusy = true);
    final error = await _controller(
      teamId,
    ).saveCarpool(choice.mode, seats: choice.seats);
    if (!mounted) return;
    setState(() => _carpoolBusy = false);
    if (error != null) {
      _toastError(l10n.eventDetailCarpoolFailed, error);
    } else {
      unawaited(Haptics.success());
    }
  }

  Future<void> _removeCarpool(int teamId) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _carpoolBusy = true);
    final error = await _controller(teamId).removeCarpool();
    if (!mounted) return;
    setState(() => _carpoolBusy = false);
    if (error != null) _toastError(l10n.eventDetailCarpoolRemoveFailed, error);
  }

  Timer? _liveTimer;

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  /// While the match is on, refresh every 20 seconds (as the agenda does), so
  /// the score keeps up with the clock.
  void _syncLiveTimer(int teamId, {required bool live}) {
    if (!live) {
      _liveTimer?.cancel();
      _liveTimer = null;
    } else {
      _liveTimer ??= Timer.periodic(
        const Duration(seconds: 20),
        (_) => unawaited(_controller(teamId).refresh()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(eventDetailControllerProvider(_key(teamId)));
    final event = async.value;
    _syncLiveTimer(teamId, live: event?.isLive ?? false);

    final List<Widget> content;
    if (event != null) {
      if (event.isMatch && membership.hasFeature('motm')) {
        _maybeCelebrateMotm(event);
      }
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(membership, event)),
        ),
      ];
    } else if (async.hasError) {
      // Removed (an old notification still leads here): trying again is no use.
      final gone = async.error is NotFoundException;
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('event-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: gone ? l10n.eventDetailGoneTitle : l10n.eventDetailLoadError,
            description: _errorText(async.error),
            action: PrimaryButton(
              key: ValueKey(gone ? 'event-to-agenda' : 'event-retry'),
              label: gone ? l10n.eventDetailToAgenda : l10n.retry,
              onPressed: gone
                  ? () => context.go(AppRoutes.agenda)
                  : () => _refresh(teamId),
            ),
          ),
        ),
      ];
    } else {
      content = [const SliverToBoxAdapter(child: EventDetailSkeleton())];
    }

    // 18 van de kant, zoals Agenda, Stats en Poule.
    const side = 18.0;
    final scaffold = Scaffold(
      key: const ValueKey('event-detail-screen'),
      body: AppRefresh(
        onRefresh: () => _refresh(teamId),
        padding: EdgeInsets.fromLTRB(
          side,
          ShellInsets.top(context),
          side,
          ShellInsets.bottom(context),
        ),
        slivers: content,
      ),
    );

    // Titel in de topbar; de beheeracties onder de ⋯. Bewerken, afgelasten
    // en verwijderen: alleen de trainer, niet in een demoteam (dat mag niet
    // schrijven).
    // "Activiteit" is also a kind of event, so not while a match is loading.
    final title = event != null
        ? eventDetailTitle(l10n, event)
        : async.hasError
        ? l10n.screenEvent
        : '';
    final titleKey = event == null
        ? const Key('placeholder-title')
        : const ValueKey('event-detail-title');
    if (event != null && membership.isTrainer && !membership.team.isDemo) {
      return EventTrainerActions(
        eventKey: _key(teamId),
        event: event,
        title: title,
        titleKey: titleKey,
        child: scaffold,
      );
    }
    return ShellBar(title: title, titleKey: titleKey, child: scaffold);
  }

  List<Widget> _content(TeamMembership membership, EventDetail event) {
    final l10n = AppLocalizations.of(context);
    final teamId = membership.team.id;
    final now = DateTime.now();

    final actions = eventActionsFor(l10n, event, membership, now: now);
    final motm = event.motm;
    final offers = event.carpoolOffers;
    final isTrainer = membership.isTrainer || event.isTrainer;

    final guestsPresent = event.players
        .where((p) => p.isGuest && p.status == AttendanceStatus.present)
        .length;
    // Bij een activiteit telt ook de staf mee: daar gaat het om wie er komt,
    // niet om wie er kan spelen.
    int present(EventPlayerKind kind) => event.players
        .where((p) => p.kind == kind && p.status == AttendanceStatus.present)
        .length;

    // Een wedstrijd opent met het veld, zodat dit dezelfde wedstrijd is als
    // de kaart in de agenda waar je op tikte.
    final hero = event.isMatch;
    final canOpenLive = event.isLive || event.hasEnded;
    final recap = event.hasRun(now)
        ? MatchRecap.of(
            event,
            teamName: membership.team.name,
            sport: membership.sportKey,
            now: now,
          )
        : null;

    // Je antwoord en de knoppen. Bij een wedstrijd een eigen kaart direct
    // onder het veld (daarvoor open je dit scherm); anders onderaan de
    // infokaart.
    final answer = <Widget>[
      if (event.canRsvp && !event.isCancelled)
        EventRsvpSection(
          event: event,
          onRsvp: (option) => _rsvp(membership, option),
        ),
      if (actions.isNotEmpty)
        EventActionsRow(actions: actions, onScore: () => _editScore(teamId)),
    ];

    final children = <Widget>[
      if (hero)
        EventMatchHero(
          event: event,
          teamName: membership.team.name,
          sport: membership.sport,
          logoUrl: membership.team.logoUrl,
          logoFills: membership.team.logoFills,
          onOpenLive: canOpenLive
              ? () => context.push('${AppRoutes.event(event.id)}/live')
              : null,
          // Na afloop wordt de eindstand Daans nabeschouwing.
          recap: recap == null ? null : EventRecapSection(recap: recap),
        ),
      if (hero && answer.isNotEmpty) EventAnswerCard(children: answer),
      // Met een winnaar staat de speler van de wedstrijd in de nabeschouwing.
      if (event.isMatch &&
          membership.hasFeature('motm') &&
          motm != null &&
          event.hasRun(now) &&
          // Voting is for after the match; the hero already shows it is on.
          !event.isLive &&
          !(hero && (recap?.motm.isNotEmpty ?? false)))
        EventMotmSection(
          motm: motm,
          onVote: (id) => _vote(teamId, id),
          onUnvote: () => _vote(teamId, null),
        ),
      EventInfoCard(
        event: event,
        onRoute: (venue) => unawaited(
          ref.read(externalUrlLauncherProvider).open(b4MapsUrl(venue)),
        ),
        children: hero ? const [] : answer,
      ),
      // Daan legt de afgelasting uit (regel 6).
      if (event.isCancelled)
        DaanBubble(
          key: const ValueKey('event-cancelled-notice'),
          text: l10n.eventDetailCancelledNotice,
        )
      else if (event.isCancelled)
        Container(
          key: const ValueKey('event-cancelled-notice'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: StatusColors.red500.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
          ),
          child: Text(
            l10n.eventDetailCancelledNotice,
            style: const TextStyle(fontSize: 14, color: Color(0xFFFCA5A5)),
          ),
        ),
      EventResponsesCard(
        // De opkomst informeert (plat) in de soortkleuren.
        kindColors: true,
        counts: event.counts,
        playerCounts: event.playerCounts,
        guestsPresent: guestsPresent,
        staffPresent: present(EventPlayerKind.staff),
        staffCounts: event.type == EventType.activity,
        spectatorsPresent: present(EventPlayerKind.spectator),
        // De trainer kan Daan laten porren wie nog open staat.
        footer:
            membership.isTrainer &&
                !membership.team.isDemo &&
                !event.isCancelled &&
                !event.hasRun(now) &&
                event.playerCounts.pending > 0
            ? EventNudgeButton(
                teamId: teamId,
                eventId: event.id,
                open: event.playerCounts.pending,
                nudge: event.nudge,
              )
            : null,
      ),
      if (event.type == EventType.activity)
        EventSavingsSection(
          pot: event.savingsPot ?? event.mySavings,
          ownOnly: event.savingsPot == null && event.mySavings != null,
          canStart: event.canStartSavings,
          cancelled: event.isCancelled,
          onOpen: (potId) => _openPot(teamId, potId),
          onStart: () => _startSavings(teamId),
        ),
      if (event.showsDuties)
        EventDutiesSection(
          eventKey: _key(teamId),
          duties: event.duties,
          flag: event.flag,
          canAssign: isTrainer,
          onAssign: (row, key) => _controller(teamId).assignDuty(row, key),
          // Niet alleen de trainer: wie de wedstrijd bijhoudt ook. Zelfde
          // regel als de knop Uitslag, nu die niet meer via het verslag gaat.
          onFlag: isTrainer || membership.can('lineup')
              ? () => _editFlag(teamId)
              : null,
        ),
      if (membership.hasFeature('carpool') &&
          event.isMatch &&
          event.isHome == false &&
          offers != null)
        EventCarpoolSection(
          offers: offers,
          busy: _carpoolBusy,
          onSave: (choice) => _saveCarpool(teamId, choice),
          onRemove: () => _removeCarpool(teamId),
        ),
      ...buildEventPlayerGroups(context, event.players, isTrainer: isTrainer),
      // Daan zegt dat de lijst leeg is, behalve als hij de afgelasting al
      // uitlegt (hooguit één Daan per scherm).
      if (event.players.isEmpty && !event.isCancelled)
        Padding(
          key: const ValueKey('event-no-players'),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: DaanBubble(text: l10n.eventDetailNoPlayers),
        )
      else if (event.players.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            l10n.eventDetailNoPlayers,
            key: const ValueKey('event-no-players'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: AssistjeTokens.of(context).muted,
            ),
          ),
        ),
    ];

    return [
      SliverList.separated(
        itemCount: children.length,
        itemBuilder: (context, index) => children[index],
        // Ruimer dan tussen kale kaarten: elke sectie heeft haar label
        // bóven de kaart.
        separatorBuilder: (context, index) => const SizedBox(height: 20),
      ),
    ];
  }
}
