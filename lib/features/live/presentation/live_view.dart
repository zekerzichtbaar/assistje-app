import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../event/application/event_detail_controller.dart';
import '../../fines/application/money.dart';
import '../../fines/data/fines_repository.dart';
import '../../team/application/sport_info.dart';
import '../application/live_controller.dart';
import '../application/live_share.dart';
import '../data/models/live_feed.dart';
import '../data/models/live_models.dart';
import 'widgets/live_add_event_sheet.dart';
import 'widgets/live_clock_controls.dart';
import 'widgets/live_scoreboard.dart';
import 'widgets/live_share_row.dart';
import 'widgets/live_shootout_board.dart';
import 'widgets/live_timeline.dart';
import 'widgets/live_ui.dart';

/// De live-wedstrijd [eventId]: scorebord met klok, volgen, meekijkers en de
/// tijdlijn met duimpjes — en voor wie bijhoudt (`can_manage`) de vier
/// soorten (Goal, Tegen, Wissel, Overige), de klokbediening en verwijderen.
///
/// Alleen wat je nu nodig hebt staat in beeld (wedstrijddag §2); klok
/// gelijkzetten, beëindigen (behalve in het laatste deel), meldingen en delen
/// zitten voor wie bijhoudt achter ⋯ in de bovenbalk, na de eindfluit ook
/// speelduur, heropenen en wissen. Kijkers houden Delen en Meldingen in beeld.
///
/// Pollt elke 12 s zolang de wedstrijd live is en de app op de voorgrond
/// staat (zie [LiveController]). De klok tikt lokaal elke seconde door.
class LiveView extends ConsumerStatefulWidget {
  const LiveView({super.key, required this.eventId});

  final int eventId;

  @override
  ConsumerState<LiveView> createState() => _LiveViewState();
}

class _LiveViewState extends ConsumerState<LiveView> {
  late final AppLifecycleListener _lifecycle;

  /// De controller van de huidige stand; bewaard zodat [dispose] de polling
  /// kan stoppen zonder `ref`.
  LiveController? _notifier;

  /// Tikt elke seconde zolang de klok loopt.
  Timer? _ticker;
  DateTime _now = DateTime.now();

  /// Lopende klok- of tijdlijnactie.
  bool _busy = false;

  /// De boetes voor de vraag bij Beëindigen (vanuit ⋯) worden opgezocht.
  bool _asking = false;

  LiveKey _key(int teamId) => (teamId: teamId, eventId: widget.eventId);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _ticker?.cancel();
    _notifier?.setActive(false);
    super.dispose();
  }

  void _onLifecycle(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.inactive) return;
    _notifier?.setActive(active);
  }

  void _syncTicker(LiveMatch? match) {
    final running = match != null && match.clock.inPlay && match.clock.running;
    if (running && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    } else if (!running && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _run(
    Future<Object?> Function() action, {
    required String errorTitle,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _now = DateTime.now();
    });
    if (error != null) {
      showLiveError(context, errorTitle, error);
    } else {
      unawaited(Haptics.light());
    }
  }

  /// [say]: vanuit ⋯ is er geen knop die laat zien hoe het nu staat; dan zegt
  /// een toast het.
  Future<void> _toggleFollow(
    LiveController controller, {
    bool say = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    final error = await controller.toggleFollow();
    if (!mounted) return;
    if (error != null) {
      showLiveError(context, l10n.liveFollowError, error);
    } else if (say) {
      final on = controller.current?.followingLive ?? false;
      showAppToast(
        context,
        title: on ? l10n.liveFollowOn : l10n.liveFollowOff,
        variant: AppToastVariant.info,
        closeLabel: l10n.close,
      );
    }
  }

  Future<void> _toggleReaction(
    LiveController controller,
    String itemKey,
    String emoji,
  ) async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    final error = await controller.toggleReaction(itemKey, emoji);
    if (error != null && mounted) {
      showLiveError(context, l10n.liveReactError, error);
    }
  }

  Future<void> _openPicker(
    LiveController controller,
    LiveMatch match,
    LiveFeedItem item, {
    String? sportVariant,
  }) async {
    final l10n = AppLocalizations.of(context);
    String? mine;
    for (final r in match.reactions[item.itemKey] ?? const <LiveReaction>[]) {
      if (r.mine) mine = r.emoji;
    }
    // De hele regel opent de sheet over die gebeurtenis —
    // reageren, en voor wie bijhoudt weghalen.
    final choice = await showAppSheet<LiveItemChoice>(
      context: context,
      scrollable: true,
      builder: (sheetContext) => LiveItemSheet(
        label: liveFeedLabel(l10n, item, sport: match.sport),
        icon: liveFeedNode(sheetContext, item, sportVariant: sportVariant),
        emoji: match.reactionEmoji,
        mine: mine,
        canReact: match.canReact,
        canDelete: match.canManage,
      ),
    );
    if (choice == null || !mounted) return;
    final picked = choice.emoji;
    if (choice.delete) {
      await _delete(controller, match, item);
    } else if (picked != null) {
      await _toggleReaction(controller, item.itemKey, picked);
    }
  }

  Future<void> _delete(
    LiveController controller,
    LiveMatch match,
    LiveFeedItem item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmLive(
      context,
      title: l10n.liveDeleteItem,
      message: l10n.liveDeleteConfirm,
      confirmLabel: l10n.liveDeleteConfirmLabel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    var gone = false;
    await _run(() async {
      final error = await controller.deleteItem(item);
      // Someone else was first: that is what you wanted, so no error.
      if (error is! NotFoundException) return error;
      gone = true;
      return controller.refresh();
    }, errorTitle: l10n.liveDeleteError);
    if (gone && mounted) {
      showAppToast(
        context,
        title: l10n.liveAlreadyDeleted,
        variant: AppToastVariant.info,
        closeLabel: l10n.close,
      );
      return;
    }
    _noteKeptScore(controller, match);
  }

  /// Outside a running match the score only follows the timeline if the two
  /// matched (and never on an older server). A goal came or went and the score
  /// stayed: say where to change it.
  void _noteKeptScore(LiveController controller, LiveMatch before) {
    if (!mounted || before.clock.isLive) return;
    final after = ref.read(liveControllerProvider(controller.key)).value;
    if (after == null || after.goals.length == before.goals.length) return;
    final (home, away) = (after.event.homeScore, after.event.awayScore);
    if (home != before.event.homeScore || away != before.event.awayScore) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    showAppToast(
      context,
      title: home == null || away == null
          ? l10n.liveScoreNone
          : l10n.liveScoreKept('$home-$away'),
      message: l10n.liveScoreKeptBody,
      variant: AppToastVariant.info,
      duration: const Duration(seconds: 6),
      closeLabel: l10n.close,
    );
  }

  Future<void> _add(
    LiveController controller,
    LiveMatch match,
    TeamMembership membership,
    LiveAddType type,
  ) async {
    final now = DateTime.now();
    final clock = match.clock;
    // Tijdens de wedstrijd de klok als voorgevulde minuut, maar in de
    // blessuretijd op de grens (die klemt de server toch). Na het eindsignaal
    // het einde van de wedstrijd, niet minuut 0.
    final end = clock.periodEnd;
    var minute = clock.inPlay
        ? clock.minuteAt(now)
        : clock.isEnded
        ? clock.periodEnds.lastOrNull ?? 0
        : 0;
    if (clock.inPlay && end != null && clock.stoppageAt(now) > 0) minute = end;
    final added = await showLiveAddEventSheet(
      context,
      type: type,
      match: match,
      minute: minute,
      controller: controller,
      sportProfile: membership.sport,
    );
    if (added == LiveAdded.goal) unawaited(Haptics.success());
    if (added != null) _noteKeptScore(controller, match);
  }

  Future<void> _retry(LiveController controller) async {
    final error = await controller.refresh();
    if (error != null && mounted) {
      showLiveError(context, AppLocalizations.of(context).liveLoadError, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final key = _key(membership.team.id);
    final provider = liveControllerProvider(key);
    final controller = ref.watch(provider.notifier);
    if (!identical(_notifier, controller)) {
      _notifier = controller;
      controller.setActive(true);
    }

    // Een doelpunt van ons erbij (eigen invoer of via de poll): trillen.
    ref.listen(provider, (previous, next) {
      final before = previous?.value;
      final after = next.value;
      if (before != null && after != null) {
        final known = {
          for (final g in before.goals)
            if (g.isOurs) g.id,
        };
        if (after.goals.any((g) => g.isOurs && !known.contains(g.id))) {
          unawaited(Haptics.success());
        }
      }
    });

    final async = ref.watch(provider);
    final match = async.value;
    _syncTicker(match);
    final l10n = AppLocalizations.of(context);

    final List<Widget> slivers;
    if (match != null) {
      slivers = [
        SliverReveal(
          sliver: SliverMainAxisGroup(
            slivers: _content(
              membership,
              controller,
              match,
              isCup: _isCup(key, match),
            ),
          ),
        ),
      ];
    } else if (async.hasError) {
      slivers = [
        SliverToBoxAdapter(child: _errorState(controller, async.error)),
      ];
    } else {
      slivers = [
        const SliverToBoxAdapter(
          child: Column(
            key: ValueKey('live-loading'),
            children: [
              Skeleton(height: 180, radius: AssistjeTokens.radius2xl),
              SizedBox(height: 12),
              SkeletonList(count: 3),
            ],
          ),
        ),
      ];
    }

    // De zijmarge van het bord Wedstrijd (18).
    const side = 18.0;

    // Titel in de topbar; zelfde key als de placeholder (de shell-tests
    // lezen hem).
    return ShellBar(
      title: l10n.screenEventLive,
      titleKey: const Key('placeholder-title'),
      actions: match == null
          ? const []
          : _menu(membership, controller, match, isCup: _isCup(key, match)),
      child: Scaffold(
        key: const ValueKey('live-screen'),
        body: Semantics(
          label: l10n.screenEventLive,
          explicitChildNodes: true,
          child: AppRefresh(
            onRefresh: () => _retry(controller),
            padding: EdgeInsets.fromLTRB(
              side,
              ShellInsets.top(context),
              side,
              ShellInsets.bottom(context),
            ),
            slivers: slivers,
          ),
        ),
      ),
    );
  }

  /// Is dit een bekerwedstrijd? De live-stand kent de competitie niet, het
  /// event-detail wel. Alleen nodig (en dus alleen opgehaald) als er iets te
  /// beslissen kan zijn: wie bijhoudt, na de eindfluit, gelijk, en de sport
  /// kent strafschoppen.
  bool _isCup(LiveKey key, LiveMatch match) {
    if (!match.canManage || !match.canDecide(isCup: true)) return false;
    final detail = ref.watch(eventDetailControllerProvider(key)).value;
    return detail?.competition == 'cup';
  }

  /// Wat er voor wie bijhoudt achter ⋯ zit: de klokacties van dit moment
  /// ([liveClockMenu]), en zolang de wedstrijd niet af is Meldingen en Delen.
  /// Kijkers hebben geen ⋯: zij houden Delen en Meldingen in beeld.
  List<ShellAction> _menu(
    TeamMembership membership,
    LiveController controller,
    LiveMatch match, {
    required bool isCup,
  }) {
    if (!match.canManage) return const [];
    final l10n = AppLocalizations.of(context);
    final liveOn = membership.hasFeature('live');
    final ended = match.clock.isEnded;
    final flows = LiveClockFlows(
      context: context,
      match: match,
      now: _now,
      controller: controller,
      run: _run,
      busy: _busy || _asking,
      stopFines: membership.hasFeature('fines')
          ? () => _stopFines(membership.team.id, match.event)
          : null,
      onAsking: (asking) {
        if (mounted) setState(() => _asking = asking);
      },
    );
    return [
      if (liveOn)
        for (final item in liveClockMenu(l10n, match)) flows.action(item),
      if (liveOn && !ended)
        ShellAction(
          key: const ValueKey('live-menu-follow'),
          // Het icoon zegt hoe het staat (als de bel bij kijkers), het woord
          // wat een tik doet.
          icon: match.followingLive
              ? PhosphorIconsFill.bellRinging
              : PhosphorIconsDuotone.bell,
          label: match.followingLive
              ? l10n.liveFollowTurnOff
              : l10n.liveFollowTurnOn,
          onTap: () => _toggleFollow(controller, say: true),
        ),
      if (!ended && canShareLive(match.event))
        ShellAction(
          key: const ValueKey('live-menu-share'),
          icon: PhosphorIconsBold.shareNetwork,
          label: l10n.liveShareButton,
          onTap: () => shareLive(
            context,
            ref,
            match.event,
            teamName: membership.team.name,
          ),
        ),
    ];
  }

  /// The fines the server hands out at the final whistle: per goal against, or
  /// for keeping a clean sheet. Who gets them is up to the server, so this
  /// names the kind and the amount. No answer soon: a sentence that is always
  /// true, because nobody should wait for this at the final whistle.
  Future<String?> _stopFines(int teamId, LiveEvent event) async {
    final l10n = AppLocalizations.of(context);
    final against = (event.weAreHome ? event.awayScore : event.homeScore) ?? 0;
    try {
      final overview = await ref
          .read(finesRepositoryProvider)
          .fetchOverview(teamId)
          .timeout(const Duration(seconds: 3));
      final trigger = against > 0 ? 'conceded_goal' : 'clean_sheet';
      for (final type in overview.fineTypes) {
        if (type.trigger != trigger || type.archived) continue;
        if (type.defaultCents == 0) return null;
        return l10n.liveConfirmStopFines(
          type.label,
          formatCents(type.defaultCents * max(against, 1)),
        );
      }
      return null;
    } on Object {
      return l10n.liveConfirmStopFinesMaybe;
    }
  }

  Widget _errorState(LiveController controller, Object? error) {
    final l10n = AppLocalizations.of(context);
    return switch (error) {
      ForbiddenException() => EmptyState(
        presenter: Presenter.daanSupporter,
        key: const ValueKey('live-forbidden'),
        icon: PhosphorIconsDuotone.lock,
        title: l10n.liveForbiddenTitle,
        description: l10n.liveForbiddenBody,
      ),
      NotFoundException() => EmptyState(
        presenter: Presenter.daanSupporter,
        key: const ValueKey('live-not-found'),
        icon: PhosphorIconsDuotone.broadcast,
        title: l10n.liveNotFoundTitle,
        description: l10n.liveNotFoundBody,
      ),
      _ => EmptyState(
        presenter: Presenter.daanSupporter,
        key: const ValueKey('live-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.liveLoadError,
        description: liveErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('live-retry'),
          label: l10n.retry,
          onPressed: () => _retry(controller),
        ),
      ),
    };
  }

  List<Widget> _content(
    TeamMembership membership,
    LiveController controller,
    LiveMatch match, {
    required bool isCup,
  }) {
    final l10n = AppLocalizations.of(context);

    final feed = buildLiveFeed(match);
    final title = matchLabel(
      match.event.title,
      match.event.homeTeam,
      match.event.awayTeam,
    );
    final variant = membership.sport['field_variant'];
    final sportVariant = variant is String ? variant : null;
    final event = match.event;
    final inPlay = match.clock.inPlay;
    // Zonder de live-functie blijft het scorebord leesbaar en in te vullen;
    // alleen de klok, de strafschoppen en het volgen horen bij die functie.
    final liveOn = membership.hasFeature('live');
    final canClock = match.canManage && liveOn;
    final startsAt = event.startsAt;
    final hasRun =
        inPlay ||
        match.clock.isEnded ||
        startsAt == null ||
        !startsAt.isAfter(_now);
    return [
      // De wedstrijd, met het zwarte LIVE-label erachter zolang er gespeeld
      // wordt.
      if (title.isNotEmpty || inPlay)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                Expanded(
                  child: title.isEmpty
                      ? const SizedBox.shrink()
                      : EventCaption(
                          title,
                          key: const ValueKey('live-event-title'),
                          maxLines: 2,
                        ),
                ),
                if (inPlay) ...[
                  const SizedBox(width: 10),
                  LiveChip(label: l10n.liveBadge),
                ],
              ],
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: ValueListenableBuilder(
          valueListenable: controller.staleSince,
          builder: (_, since, _) => LiveScoreboard(
            match: match,
            now: _now,
            // Voor wie bijhoudt zitten de meldingen achter ⋯.
            onToggleFollow: liveOn && !match.canManage
                ? () => _toggleFollow(controller)
                : null,
            teamName: membership.team.name,
            logoUrl: membership.team.logoUrl,
            logoFills: membership.team.logoFills,
            kickoffWord: SportInfo(membership.sport).kickoffWord(l10n),
            lead: [
              if (since != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: LiveNotice(
                    key: const ValueKey('live-stale'),
                    text: l10n.liveStale(DateFormat('HH:mm').format(since)),
                  ),
                ),
              // Strafschoppen: iedereen kijkt mee, wie bijhoudt legt vast.
              if (match.clock.shootout != null)
                LiveShootoutBoard(
                  match: match,
                  busy: _busy,
                  onKick: canClock
                      ? (side, scored, playerId) => _run(
                          () => controller.shootoutKick(
                            side: side,
                            scored: scored,
                            playerId: playerId,
                          ),
                          errorTitle: l10n.liveShootoutError(match.sport),
                        )
                      : null,
                  onUndo: canClock
                      ? () => _run(
                          controller.undoShootoutKick,
                          errorTitle: l10n.liveShootoutError(match.sport),
                        )
                      : null,
                  onClear: canClock
                      ? () => _run(
                          controller.clearShootout,
                          errorTitle: l10n.liveShootoutError(match.sport),
                        )
                      : null,
                ),
              // Vóór de aftrap valt er nog niets vast te leggen (als het web).
              // Na de eindfluit is Goal niet meer groen: dan is Delen (of de
              // bekerkeuze) de volgende stap.
              if (match.canManage && hasRun)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: LiveAddButtons(
                    types: liveAddTypes(match.rules),
                    sportProfile: membership.sport,
                    primary: !match.clock.isEnded,
                    onAdd: _busy
                        ? null
                        : (type) => _add(controller, match, membership, type),
                  ),
                ),
              if (canClock)
                LiveClockControls(
                  match: match,
                  now: _now,
                  controller: controller,
                  run: _run,
                  // Eén vlag voor het opzoeken vóór het fluitsignaal: zolang
                  // het menu of de knoppen hier zoeken, staat de rest dicht.
                  busy: _busy || _asking,
                  isCup: isCup,
                  stopFines: membership.hasFeature('fines')
                      ? () => _stopFines(membership.team.id, match.event)
                      : null,
                  onAsking: (asking) {
                    if (mounted) setState(() => _asking = asking);
                  },
                ),
            ],
            footer: [
              // Delen mag iedereen, niet alleen wie de klok bedient. Wie
              // bijhoudt deelt tijdens de wedstrijd via ⋯, na de eindfluit
              // hier.
              if (canShareLive(match.event) &&
                  (!match.canManage || match.clock.isEnded))
                LiveShareRow(
                  event: match.event,
                  teamName: membership.team.name,
                ),
            ],
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 14)),
      SliverToBoxAdapter(
        child: LiveTimeline(
          match: match,
          feed: feed,
          onToggleReaction: (itemKey, emoji) =>
              _toggleReaction(controller, itemKey, emoji),
          onOpenPicker: (item) =>
              _openPicker(controller, match, item, sportVariant: sportVariant),
          sportVariant: sportVariant,
          sport: match.sport,
          opponentName: event.weAreHome ? event.awayTeam : event.homeTeam,
        ),
      ),
    ];
  }
}
