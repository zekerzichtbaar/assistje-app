import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../onboarding/presentation/widgets/intro_notifications.dart';
import '../../onboarding/presentation/widgets/onboarding_progress_card.dart';
import '../../profile/presentation/widgets/milestone_watcher.dart';
import '../../profile/presentation/widgets/shirt_number_ask_card.dart';
import '../../team/application/sport_info.dart';
import '../../wrapped/presentation/wrapped_agenda_card.dart';
import '../application/agenda_controller.dart';
import '../application/agenda_items.dart';
import '../application/calendar_feed.dart';
import '../application/rsvp_tip.dart';
import '../data/agenda_repository.dart';
import '../data/models/agenda_models.dart';
import 'widgets/absence_reason_sheet.dart';
import 'widgets/agenda_add_event_button.dart';
import 'widgets/agenda_b4.dart';
import 'widgets/agenda_copy_note.dart';
import 'widgets/agenda_rsvp_tip.dart';
import 'widgets/agenda_schedule_import.dart';
import 'widgets/agenda_skeleton.dart';
import 'widgets/calendar_subscribe_sheet.dart';
import 'widgets/duty_card.dart';
import 'widgets/winter_break_card.dart';

/// Tabbladen van de agenda.
enum AgendaTab { upcoming, past, tasks }

/// De Agenda-tab, 1-op-1 met `Pages/Player/Agenda.tsx`: Aankomend (met
/// jarigen en diensten), Verleden en Mijn diensten (alleen bij een team met
/// diensten); inline RSVP, trekken om te verversen en "Nog 30 tonen".
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  static const int _pageSize = AgendaRepository.pageSize;

  AgendaTab _tab = AgendaTab.upcoming;
  int _shown = _pageSize;
  int? _teamId;
  Timer? _liveTimer;
  bool _autoMoreArmed = true;

  /// Stond de Daan-tip bij de laatste opbouw in beeld?
  bool _tipVisible = false;

  /// The team and event the tip belongs to. It never moves on to the next
  /// event: that flashed while your first reply was still being saved.
  (int, int)? _tipFor;

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  AgendaController _controller(int teamId) =>
      ref.read(agendaControllerProvider(teamId).notifier);

  void _selectTab(AgendaTab tab) {
    if (tab == _tab) return;
    Haptics.selection();
    setState(() {
      _tab = tab;
      _shown = _pageSize;
    });
  }

  String _errorText(Object? error) {
    final l10n = AppLocalizations.of(context);
    return switch (error) {
      NetworkException() => l10n.errorNetwork,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };
  }

  Future<void> _refresh(int teamId) async {
    // De voortgangskaart ververst stil mee; een fout daar laat hem weg.
    final membership = ref.read(currentMembershipProvider);
    if (membership != null) {
      unawaited(OnboardingProgressCard.refresh(ref, membership));
    }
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

  /// Zolang er een wedstrijd live is, elke 20 seconden stil verversen (zoals
  /// de PWA), zodat de tussenstand meeloopt.
  void _syncLiveTimer(int teamId, bool anyLive) {
    if (anyLive && _liveTimer == null) {
      _liveTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        final state = ref.read(agendaControllerProvider(teamId)).value;
        if (state != null && !state.loadingMore) {
          unawaited(_controller(teamId).refresh());
        }
      });
    } else if (!anyLive && _liveTimer != null) {
      _liveTimer!.cancel();
      _liveTimer = null;
    }
  }

  Future<void> _showMore(int teamId, AgendaState state) async {
    if (state.loadingMore) return;
    final loaded = _tab == AgendaTab.upcoming
        ? state.data.upcoming.length
        : state.data.past.length;
    final total = _tab == AgendaTab.upcoming
        ? state.upcomingTotal
        : state.pastTotal;
    final next = _shown + _pageSize;
    setState(() => _shown = next);
    // Alleen naar de server als dit tabblad tegen zijn venster aan loopt.
    if (next > loaded && total > loaded) {
      final error = await _controller(teamId).loadMore();
      if (error != null && mounted) {
        showAppToast(
          context,
          title: _errorText(error),
          variant: AppToastVariant.error,
          closeLabel: AppLocalizations.of(context).close,
        );
      }
    }
  }

  /// The reason that could not be saved, and for which event, so you need not
  /// type it again.
  (int, String?)? _unsavedReason;

  Future<void> _rsvp(
    TeamMembership membership,
    AgendaEvent event,
    AttendanceStatus option, {
    String? reason,
  }) async {
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    if (reason == null) unawaited(Haptics.light());
    final outcome = await _controller(teamId).rsvp(
      event.id,
      option,
      reason: reason,
      askReasonFirst: membership.hasFeature('absence_reason'),
    );
    if (!mounted) return;
    switch (outcome) {
      case RsvpSaved():
        _unsavedReason = null;
        // De eerste reactie: de Daan-tip heeft zijn werk gedaan.
        if (_tipVisible) setState(() => _tipVisible = false);
        unawaited(markRsvpTipSeen(ref));
        // Net "Ik ben er" getikt: de presentator zegt kort iets
        // (`showPresenterNote(cheerForRsvp(…))` op het web).
        if (option == AttendanceStatus.present &&
            event.myStatus != AttendanceStatus.present) {
          // Staff do not count as players, so no "you are number 5" for them.
          final notCounted =
              event.type != EventType.activity &&
              (ref
                      .read(agendaControllerProvider(teamId))
                      .value
                      ?.data
                      .me
                      ?.isStaff ??
                  false);
          final cheer = notCounted
              ? (
                  title: l10n.presenterCheerStaffTitle,
                  body: l10n.presenterCheerStaffBody,
                )
              : presenterCheerForRsvp(
                  l10n,
                  _comingWithYou(event),
                  event.type.name,
                );
          showPresenterNote(
            context,
            cheer.title,
            body: cheer.body,
            // Staf krijgt Daan als trainer, spelers Daan in tenue.
            presenter: notCounted
                ? Presenter.daanTrainer
                : Presenter.daanPlayer,
          );
        } else if (option != event.myStatus) {
          // Afgemeld of langs de lijn: ook dan zegt Daan iets terug.
          final line = _presenterLineFor(l10n, option, event.type.name);
          if (line != null) {
            showPresenterNote(
              context,
              line.title,
              body: line.body,
              // Langs de lijn met sjaal; bij afmelden gewoon zijn hoofd.
              presenter: option == AttendanceStatus.nonplay
                  ? Presenter.daanSupporter
                  : Presenter.daan,
            );
          }
        }
        // Nog niets besloten over meldingen? Nu, na de uitleg, vragen.
        unawaited(offerPushAfterRsvp(context, ref));
      case RsvpUnchanged():
        break;
      case RsvpNeedsReason(:final message):
        final given = await showAbsenceReasonSheet(
          context,
          status: option,
          error: message,
          initial: _unsavedReason?.$1 == event.id ? _unsavedReason?.$2 : null,
          subtitle: absenceReasonSubtitle(
            l10n,
            type: event.type,
            competition: event.competition,
            startsAt: event.startsAt,
          ),
        );
        if (given == null || !mounted) return;
        await _rsvp(membership, event, option, reason: given);
      case RsvpFailed():
        _unsavedReason = (event.id, reason);
        unawaited(Haptics.error());
        showAppToast(
          context,
          title: l10n.agendaSaveFailed,
          message: outcome.message,
          variant: AppToastVariant.error,
          closeLabel: l10n.close,
        );
    }
  }

  /// Daans regel na afmelden of "kijken"; `null` bij een ander antwoord.
  static ({String title, String body})? _presenterLineFor(
    AppLocalizations l10n,
    AttendanceStatus option,
    String type,
  ) => switch (option) {
    AttendanceStatus.absent => presenterLineForAbsent(l10n, type),
    AttendanceStatus.nonplay => presenterLineForWatching(l10n, type),
    _ => null,
  };

  /// Wie er na jouw "Ik ben er" komen, jij meegeteld: dezelfde som als
  /// "N aanwezig" in de rij (spelers en gasten; bij een activiteit ook de
  /// staf). Gerekend op de stand van vóór je tik.
  static int _comingWithYou(AgendaEvent event) {
    final players = event.playerCounts ?? event.counts;
    final staff = event.type == EventType.activity
        ? event.counts.present - players.present
        : 0;
    return players.present + event.guestCounts.present + staff + 1;
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    if (_teamId != teamId) {
      // Teamwissel: terug naar het begin.
      _teamId = teamId;
      _tab = AgendaTab.upcoming;
      _shown = _pageSize;
      _liveTimer?.cancel();
      _liveTimer = null;
    }

    final l10n = AppLocalizations.of(context);

    ShirtNumberAskCard.preload(ref, membership);
    final async = ref.watch(agendaControllerProvider(teamId));
    final state = async.value;
    // "Mijn diensten" alleen bij een team met diensten (zoals Diensten in
    // Meer), of als er toch diensten voor jou klaarstaan. Valt het tabblad
    // weg terwijl het gekozen was, dan terug naar Aankomend.
    final showTasks =
        membership.hasDuties || (state?.data.myTasks.isNotEmpty ?? false);
    if (!showTasks && _tab == AgendaTab.tasks) {
      _tab = AgendaTab.upcoming;
      _shown = _pageSize;
    }
    _syncLiveTimer(teamId, state?.data.upcoming.any((e) => e.isLive) ?? false);

    final List<Widget> content;
    if (state != null) {
      // Komt de data binnen na de skeleton, dan fadet hij zacht in.
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(membership, state)),
        ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('agenda-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.agendaLoadError,
            description: _errorText(async.error),
            action: PrimaryButton(
              key: const ValueKey('agenda-retry'),
              label: l10n.retry,
              onPressed: () => _refresh(teamId),
            ),
          ),
        ),
      ];
    } else {
      content = const [SliverToBoxAdapter(child: AgendaSkeleton(count: 4))];
    }

    return Scaffold(
      key: const ValueKey('agenda-screen'),
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          _onScroll(notification, teamId, state);
          return false;
        },
        child: AppRefresh(
          onRefresh: () => _refresh(teamId),
          // 18 aan de zijkant, zoals het bord Agenda.
          padding: EdgeInsets.fromLTRB(
            18,
            ShellInsets.top(context),
            18,
            ShellInsets.bottom(context),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
                child: ScreenHeader(
                  title: l10n.navAgenda,
                  titleKey: const ValueKey('agenda-title'),
                  actions: [
                    // Iedereen mag de agenda-feed abonneren (zoals de PWA),
                    // zolang het team er een heeft.
                    if (state?.data.agendaFeedUrl != null)
                      AgendaCalendarButton(data: state!.data)
                    else
                      // Keeps the tabs in place when the button comes in.
                      const SizedBox(height: StickerIconButton.size),
                    // Alleen de trainer zet events in de agenda; een demoteam
                    // mag niet schrijven. Onder de plus kies je zelf inplannen
                    // of het wedstrijdprogramma ophalen (zoals het plusmenu
                    // van de PWA).
                    if (canImportSchedule(membership))
                      AgendaAddEventButton(membership: membership),
                  ],
                ),
              ),
            ),
            if (state?.copyFrom case final from?)
              SliverToBoxAdapter(
                child: AgendaCopyNote(
                  from: from,
                  onRetry: () async {
                    await ref.read(meProvider.notifier).refreshQuietly();
                    if (mounted) await _controller(teamId).refresh();
                  },
                ),
              ),
            // Trainer met open onboarding: "Nog N stappen" bovenaan.
            SliverToBoxAdapter(
              child: OnboardingProgressCard(membership: membership),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppTabPills<AgendaTab>(
                  key: const ValueKey('agenda-tabs'),
                  fullWidth: true,
                  darkTrack: true,
                  selected: _tab,
                  onChanged: _selectTab,
                  tabs: [
                    AppTabPill(
                      value: AgendaTab.upcoming,
                      label: l10n.agendaTabUpcoming,
                    ),
                    AppTabPill(
                      value: AgendaTab.past,
                      label: l10n.agendaTabPast,
                    ),
                    if (showTasks)
                      AppTabPill(
                        value: AgendaTab.tasks,
                        label: l10n.agendaTabTasks,
                      ),
                  ],
                ),
              ),
            ),
            ...content,
          ],
        ),
      ),
    );
  }

  /// Zelf bijladen zodra de onderkant in zicht komt — het gevoel van een
  /// native lijst. De knop blijft staan voor offline en voorleessoftware.
  void _onScroll(ScrollNotification n, int teamId, AgendaState? state) {
    if (state == null || _tab == AgendaTab.tasks) return;
    final after = n.metrics.extentAfter;
    if (after > 600) {
      _autoMoreArmed = true;
      return;
    }
    if (n is ScrollUpdateNotification &&
        after < 300 &&
        _autoMoreArmed &&
        _remaining(state) > 0 &&
        !state.loadingMore) {
      _autoMoreArmed = false;
      unawaited(_showMore(teamId, state));
    }
  }

  List<AgendaItem> _items(AgendaState state) => switch (_tab) {
    AgendaTab.upcoming => buildAgendaItems(
      events: state.data.upcoming,
      duties: state.data.upcomingDuties,
      birthdays: state.data.birthdays,
      winterBreak: findWinterBreak(state.data.upcoming),
    ),
    AgendaTab.past => buildAgendaItems(
      events: state.data.past,
      duties: state.data.pastDuties,
      descending: true,
    ),
    AgendaTab.tasks => const [],
  };

  /// Wat er nog onder de streep ligt: hier, plus wat de server buiten het
  /// venster hield.
  int _remaining(AgendaState state) {
    final all = _items(state).length;
    final visible = all < _shown ? all : _shown;
    final loaded = _tab == AgendaTab.upcoming
        ? state.data.upcoming.length
        : state.data.past.length;
    final total = _tab == AgendaTab.upcoming
        ? state.upcomingTotal
        : state.pastTotal;
    return all - visible + (total - loaded);
  }

  List<Widget> _content(TeamMembership membership, AgendaState state) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final teamId = membership.team.id;
    final data = state.data;
    final meInjured =
        membership.hasFeature('injuries') && (data.me?.isInjured ?? false);

    Widget quiet(String text, Key key) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        text,
        key: key,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: t.muted),
      ),
    );

    if (_tab == AgendaTab.tasks) {
      if (data.myTasks.isEmpty) {
        return [
          SliverToBoxAdapter(
            child: quiet(l10n.agendaNoTasks, const ValueKey('agenda-no-tasks')),
          ),
        ];
      }
      return [
        SliverList.builder(
          itemCount: data.myTasks.length,
          itemBuilder: (context, index) {
            final duty = data.myTasks[index];
            final eventId = duty.eventId;
            final card = DutyCard(
              key: ValueKey('task-${duty.key}'),
              duty: duty,
              onTap: eventId == null
                  ? null
                  : () => context.push(AppRoutes.event(eventId)),
            );

            // De datum in een dagkop, net als in Aankomend (de perzik sticker
            // toont hem niet).
            final day = parseDay(duty.dayKey);
            final newDay =
                index == 0 || parseDay(data.myTasks[index - 1].dayKey) != day;
            return _lightItem(
              newDay: newDay,
              header: AgendaDayHeader(
                key: ValueKey('task-day-${day.toIso8601String()}'),
                day: day,
                first: index == 0,
              ),
              child: card,
            );
          },
        ),
      ];
    }

    final all = _items(state);
    final items = all.length > _shown ? all.sublist(0, _shown) : all;
    final remaining = _remaining(state);
    // The tip says to tap an answer; the offline copy is only to read.
    final tipEventId = state.copyFrom != null
        ? null
        : _tipEventId(membership, items, data, meInjured);
    _tipVisible = tipEventId != null;

    final slivers = <Widget>[];
    final importer = canImportSchedule(membership);
    // De wegwijzer: trainer zonder één wedstrijd terwijl de trainingen er al
    // staan. Verdwijnt vanzelf zodra er een wedstrijd is.
    // "Jouw seizoen staat klaar": bovenaan, zolang de speler hem niet opende.
    final wrapped = data.wrapped;
    // "Jouw winterstop" zit in de winterstoptegel zelf als die in beeld is;
    // alleen anders (of bij "Jouw seizoen") een losse kaart bovenaan.
    void openWrapped() {
      ref.read(wrappedCardTappedProvider.notifier).tap();
      context.push(AppRoutes.wrapped);
    }

    final wrappedInBreak =
        _tab == AgendaTab.upcoming &&
        (wrapped?.isWinter ?? false) &&
        items.any((item) => item is AgendaBreakItem);
    if (_tab == AgendaTab.upcoming && wrapped != null && !wrappedInBreak) {
      slivers.add(
        SliverToBoxAdapter(
          child: WrappedAgendaCard(
            card: wrapped,
            onOpen: () => context.push(AppRoutes.wrapped),
          ),
        ),
      );
    }
    if (_tab == AgendaTab.upcoming) {
      // Daan vraagt een speler zonder rugnummer om zijn nummer. Not in the
      // same visit as his tip: one thing at a time.
      if (_tipFor?.$1 != membership.team.id) {
        slivers.add(
          SliverToBoxAdapter(child: ShirtNumberAskCard(membership: membership)),
        );
      }
      // Daan viert een net gehaalde mijlpaal (onzichtbaar tot dan).
      slivers.add(
        SliverToBoxAdapter(child: MilestoneWatcher(membership: membership)),
      );
    }
    if (_tab == AgendaTab.upcoming &&
        importer &&
        data.needsSchedule &&
        items.isNotEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: AgendaScheduleSignpost(membership: membership, data: data),
        ),
      );
    }
    if (items.isEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: _tab == AgendaTab.upcoming && importer
              ? AgendaTrainerEmptyState(membership: membership, data: data)
              : _tab == AgendaTab.upcoming
              ? EmptyState(
                  key: const ValueKey('agenda-empty'),
                  icon: PhosphorIconsDuotone.calendarBlank,
                  glyph: GlyphName.agenda,
                  title: l10n.agendaEmptyTitle,
                  description: membership.isTrainer
                      ? l10n.agendaEmptyTrainer
                      : l10n.agendaEmptyPlayer,
                )
              : quiet(l10n.agendaNoEvents, const ValueKey('agenda-no-events')),
        ),
      );
    }

    // De datum staat in een dagkop boven elke nieuwe dag, en een event is een
    // B4-rij of de wedstrijdkaart met het veld.
    DateTime dayOf(AgendaItem item) =>
        b4Day(DateTime.fromMillisecondsSinceEpoch(item.sortKey));

    slivers.add(
      SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          final day = dayOf(item);
          // De winterstop staat op zichzelf, zonder dagkop erboven; wat erna
          // komt krijgt weer een kop.
          final isBreak = item is AgendaBreakItem;
          final newDay =
              !isBreak &&
              (index == 0 ||
                  items[index - 1] is AgendaBreakItem ||
                  dayOf(items[index - 1]) != day);
          final team = membership.team;
          final body = switch (item) {
            AgendaEventItem(:final event, :final dutyChips) => B4EventRow(
              key: ValueKey(item.key),
              event: event,
              ownTeamName: team.name,
              kickoffWord: SportInfo(membership.sport).kickoffWord(l10n),
              ownLogoUrl: team.logoUrl,
              ownLogoFills: team.logoFills,
              showRsvp: _tab == AgendaTab.upcoming,
              canRsvpFallback: data.canRsvp,
              readOnly: state.copyFrom != null,
              meInjured: meInjured,
              dutyChips: dutyChips,
              carpoolOn: membership.hasFeature('carpool'),
              onRoute: (venue) => unawaited(
                ref.read(externalUrlLauncherProvider).open(b4MapsUrl(venue)),
              ),
              onTap: () => context.push(AppRoutes.event(event.id)),
              onFollowLive: () =>
                  context.push('${AppRoutes.event(event.id)}/live'),
              onRsvp: (option) => _rsvp(membership, event, option),
            ),
            AgendaDutyItem(:final duty) => B4DutyRow(
              key: ValueKey(item.key),
              duty: duty,
            ),
            AgendaBirthdayItem(:final birthday) => B4BirthdayRow(
              key: ValueKey(item.key),
              birthday: birthday,
            ),
            AgendaBreakItem() => WinterBreakCard(
              key: ValueKey(item.key),
              item: item,
              onWrapped: wrappedInBreak ? openWrapped : null,
            ),
          };
          final header = AgendaDayHeader(
            key: ValueKey('day-${day.toIso8601String()}'),
            day: day,
            first: index == 0,
          );
          final tipped = item is AgendaEventItem && item.event.id == tipEventId;
          // The tip keeps its slot once it was here, so it can fold away
          // instead of making the list jump.
          final tipSlot =
              item is AgendaEventItem &&
              _tipFor == (membership.team.id, item.event.id);
          if (isBreak) {
            return Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : 16),
              child: body,
            );
          }
          return _lightItem(
            newDay: newDay,
            header: header,
            child: tipSlot
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedSize(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        alignment: Alignment.topCenter,
                        child: tipped
                            ? AgendaRsvpTip(
                                key: const ValueKey('agenda-rsvp-tip'),
                                teamName: team.name,
                                onDismiss: _dismissTip,
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      body,
                    ],
                  )
                : body,
          );
        },
      ),
    );

    if (remaining > 0) {
      slivers.add(
        SliverPadding(
          // De rijen houden zelf geen ruimte onder zich.
          padding: const EdgeInsets.only(top: 12),
          sliver: SliverToBoxAdapter(
            child: state.loadingMore
                ? AgendaSkeleton(withRsvp: _tab == AgendaTab.upcoming)
                : AppCard(
                    key: const ValueKey('agenda-more'),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    onTap: () => _showMore(teamId, state),
                    child: Column(
                      children: [
                        Text(
                          l10n.agendaShowMore(
                            remaining < _pageSize ? remaining : _pageSize,
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: t.inkSoft,
                          ),
                        ),
                        if (remaining > _pageSize)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              l10n.agendaRemaining(remaining),
                              style: TextStyle(fontSize: 12, color: t.muted),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      );
    }
    return slivers;
  }

  /// Bij welke activiteit Daan zijn eenmalige tip geeft: alleen in
  /// Aankomend, voor een speler die net lid werd ([RsvpTipStore]), bij de
  /// eerste activiteit in beeld waarop hij nog niet reageerde.
  int? _tipEventId(
    TeamMembership membership,
    List<AgendaItem> items,
    AgendaData data,
    bool meInjured,
  ) {
    if (_tab != AgendaTab.upcoming) return null;
    final user = ref.read(meProvider).value?.user;
    if (user == null) return null;
    if (!ref.read(rsvpTipStoreProvider).shouldShow(user.id, membership)) {
      return null;
    }
    final id = rsvpTipEvent(
      [
        for (final item in items)
          if (item is AgendaEventItem) item.event,
      ],
      canRsvpFallback: data.canRsvp,
      meInjured: meInjured,
    )?.id;
    if (id == null) return null;
    final teamId = membership.team.id;
    if (_tipFor?.$1 != teamId) _tipFor = (teamId, id);
    return _tipFor == (teamId, id) ? id : null;
  }

  void _dismissTip() {
    unawaited(Haptics.light());
    setState(() => _tipVisible = false);
    unawaited(markRsvpTipSeen(ref));
  }

  /// Eén item in een lijst (bord Agenda): de dagkop erboven als er een
  /// nieuwe dag begint (`.day`: 18 erboven), anders 12 tot het item ervoor
  /// (`margin-top: 12px`).
  Widget _lightItem({
    required bool newDay,
    required Widget header,
    required Widget child,
  }) => Padding(
    padding: EdgeInsets.only(top: newDay ? 0 : 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [if (newDay) header, child],
    ),
  );
}
