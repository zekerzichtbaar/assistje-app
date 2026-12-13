import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_providers.dart';
import '../../../../core/shell/shell_bar.dart';
import '../../../../core/shell/shell_insets.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/application/profile_controller.dart';
import '../../application/roster_controller.dart';
import '../../application/roster_sections.dart';
import '../../application/sport_info.dart';
import '../../data/models/roster_models.dart';
import 'roster_tiles.dart';
import 'roster_ui.dart';

/// De selectie zoals `/team` in de PWA: (teamafspraken), coaches, de
/// spelers per linie van de sport, Overig en Gasten. Tik op een speler =
/// spelerdetail. Trekken = verversen.
///
/// Gedeeld door `/team` (iedereen) en `/players` (trainer-menu "Spelers");
/// alleen [title] en [screenKey] verschillen.
class RosterView extends ConsumerStatefulWidget {
  const RosterView({super.key, required this.title, required this.screenKey});

  final String title;

  /// Key van de `Scaffold` (bv. `team-screen`).
  final String screenKey;

  @override
  ConsumerState<RosterView> createState() => _RosterViewState();
}

class _RosterViewState extends ConsumerState<RosterView> {
  Future<void> _refresh(int teamId) async {
    final error = await ref
        .read(rosterControllerProvider(teamId).notifier)
        .refresh();
    if (error != null && mounted) {
      showRosterError(
        context,
        AppLocalizations.of(context).rosterRefreshFailed,
        error,
      );
    }
  }

  void _openPlayer(RosterPlayer player) {
    unawaited(Haptics.selection());
    unawaited(context.push(AppRoutes.player(player.id)));
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final provider = rosterControllerProvider(teamId);
    // Onder een gepusht detail (bv. een deeplink naar /players/7) ligt dit
    // scherm verborgen (TickerMode uit): dan nog niet laden, pas zodra het
    // in beeld komt. Al geladen data blijft gewoon gevolgd.
    final AsyncValue<TeamRoster> async =
        TickerMode.valuesOf(context).enabled || ref.exists(provider)
        ? ref.watch(provider)
        : const AsyncLoading<TeamRoster>();
    final roster = async.value;
    final dark = AssistjeDesign.of(context).dark;
    // Jouw speler (uit je profiel, zoals de Ranglijst), voor de zon-gele
    // rij in licht. Zonder profiel (laden, fout, toeschouwer) staat er
    // niemand geel; in donker blijft de lijst zoals hij was.
    final meId = dark
        ? null
        : ref.watch(profileControllerProvider(teamId)).value?.player?.id;

    final List<Widget> content;
    if (roster != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(
            slivers: _content(
              roster,
              SportInfo.of(membership),
              showAgreements: membership.hasFeature('agreements'),
              meId: meId,
            ),
          ),
        ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('roster-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.rosterLoadError,
            description: rosterErrorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('roster-retry'),
              label: l10n.retry,
              onPressed: () => _refresh(teamId),
            ),
          ),
        ),
      ];
    } else {
      content = const [SliverToBoxAdapter(child: RosterSkeleton())];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de titel via `placeholder-title`. Opzij 18 in licht (zoals de
    // borden), 12 in donker.
    final side = dark ? 12.0 : 18.0;
    return ShellBar(
      title: widget.title,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: ValueKey(widget.screenKey),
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
      ),
    );
  }

  List<Widget> _content(
    TeamRoster roster,
    SportInfo sport, {
    required bool showAgreements,
    int? meId,
  }) {
    final l10n = AppLocalizations.of(context);
    final sections = RosterSections.of(roster, sport);

    Widget playerTile(RosterPlayer p) => RosterPlayerTile(
      player: p,
      positionLabel: sport.positionLabel(p.position),
      onTap: () => _openPlayer(p),
      isMe: meId != null && p.id == meId,
    );

    // Een kaart met spelers: tikbaar, dus met schaduw (licht); jouw rij is
    // zelf een sticker en krijgt geen stippellijn erboven.
    Widget players(String key, String title, List<RosterPlayer> list) =>
        RosterSectionCard(
          key: ValueKey(key),
          title: title,
          lifted: true,
          stickerRows: {
            for (final (index, p) in list.indexed)
              if (meId != null && p.id == meId) index,
          },
          children: [for (final p in list) playerTile(p)],
        );

    final cards = <Widget>[
      if (showAgreements) const _AgreementsLink(),
      if (roster.isEmpty)
        EmptyState(
          key: const ValueKey('roster-empty'),
          icon: PhosphorIconsDuotone.usersThree,
          title: l10n.rosterEmpty,
          description: l10n.rosterEmptyHint,
        ),
      // Coaches zijn niet aan te tikken: de kaart toont alleen (plat).
      if (roster.coaches.isNotEmpty)
        RosterSectionCard(
          key: const ValueKey('roster-section-coaches'),
          title: l10n.rosterCoachesTitle(roster.coaches.length),
          children: [for (final c in roster.coaches) RosterCoachTile(coach: c)],
        ),
      for (final line in sections.lines)
        players('roster-section-${line.key}', line.label, line.players),
      if (sections.other.isNotEmpty)
        players('roster-section-other', l10n.rosterOther, sections.other),
      if (sections.guests.isNotEmpty)
        players('roster-section-guests', l10n.rosterGuests, sections.guests),
    ];

    return [
      SliverList.separated(
        itemCount: cards.length,
        itemBuilder: (context, index) => cards[index],
        separatorBuilder: (context, index) => const SizedBox(height: 14),
      ),
    ];
  }
}

/// Link naar de teamafspraken (feature `agreements`), zoals in de PWA.
///
/// Licht: een tikbare stickerkaart (schaduw 4) met de rol in een crème vak
/// van 40 met inkrand, titel 700 16, uitleg 13 `muted` en een inktpijltje.
class _AgreementsLink extends StatelessWidget {
  const _AgreementsLink();

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return AppCard(
      key: const ValueKey('roster-agreements'),
      padding: dark
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
          : const EdgeInsets.all(14),
      onTap: () {
        unawaited(Haptics.selection());
        unawaited(context.push(AppRoutes.agreements));
      },
      child: Row(
        children: [
          Container(
            key: const ValueKey('roster-agreements-tile'),
            width: dark ? 36 : 40,
            height: dark ? 36 : 40,
            decoration: dark
                ? BoxDecoration(
                    color: t.raised,
                    borderRadius: BorderRadius.circular(
                      AssistjeTokens.radiusXl,
                    ),
                  )
                : BoxDecoration(
                    color: t.raised,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
                  ),
            // De getekende rol (`<Glyph name="scroll" />`).
            child: const Center(
              child: Glyph(
                GlyphName.scroll,
                key: ValueKey('roster-agreements-glyph'),
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.navAgreements,
                  style: dark
                      ? TextStyle(fontWeight: FontWeight.w600, color: t.ink)
                      : TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: t.ink,
                        ),
                ),
                Text(
                  l10n.rosterAgreementsSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dark
                      ? TextStyle(fontSize: 12, color: t.muted)
                      : rosterDetailStyle(t),
                ),
              ],
            ),
          ),
          if (dark)
            Icon(PhosphorIconsBold.caretRight, size: 16, color: t.muted)
          else ...[
            const SizedBox(width: 8),
            rosterChevron,
          ],
        ],
      ),
    );
  }
}
