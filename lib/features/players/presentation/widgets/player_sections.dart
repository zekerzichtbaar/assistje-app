import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../team/presentation/widgets/roster_ui.dart';
import '../../data/models/player_detail_models.dart';

/// `9 okt 2026`.
String playerDate(DateTime date) => DateFormat('d MMM y', 'nl').format(date);

/// Volledige weekdagnaam voor [weekday] (0 = zondag … 6 = zaterdag).
String weekdayName(int weekday) =>
    // 1 januari 2023 was een zondag.
    DateFormat('EEEE', 'nl').format(DateTime(2023, 1, 1 + weekday % 7));

/// Beheervelden voor de trainer (`can_manage`): e-mail en accountstatus.
/// De knop opent hetzelfde beheer als op Spelers.
class PlayerManageCard extends StatelessWidget {
  const PlayerManageCard({super.key, required this.player, this.onManage});

  final PlayerProfile player;

  /// `null` = alleen lezen (demo-team).
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invitedAt = player.invitedAt;
    final String account;
    if (player.inviteAccepted && player.hasAccount) {
      account = l10n.playerDetailInviteAccepted;
    } else if (invitedAt != null) {
      account = l10n.playerDetailInvitePending(playerDate(invitedAt.toLocal()));
    } else {
      account = l10n.playerDetailNotInvited;
    }
    final email = player.email;

    return RosterSectionCard(
      key: const ValueKey('player-manage'),
      title: l10n.playerDetailManageTitle,
      icon: PhosphorIconsDuotone.userGear,
      glyph: GlyphName.clipboard,
      children: [
        _InfoRow(
          label: l10n.playerDetailEmail,
          value: email == null || email.isEmpty
              ? l10n.playerDetailNoEmail
              : email,
          valueKey: 'player-email',
        ),
        if (!player.isGuest)
          _InfoRow(
            label: l10n.playerDetailInvite,
            value: account,
            valueKey: 'player-invite',
          ),
        if (onManage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: SecondaryButton(
              key: const ValueKey('player-manage-open'),
              label: l10n.playerDetailManage,
              icon: const Icon(PhosphorIconsBold.pencilSimple, size: 16),
              expand: true,
              onPressed: onManage,
            ),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.valueKey,
  });

  final String label;
  final String value;
  final String valueKey;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: t.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              key: ValueKey(valueKey),
              textAlign: TextAlign.end,
              style: TextStyle(fontWeight: FontWeight.w600, color: t.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lopende en komende vakanties (alleen-lezen).
class PlayerVacationsCard extends StatelessWidget {
  const PlayerVacationsCard({super.key, required this.vacations});

  final List<PlayerVacation> vacations;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    return RosterSectionCard(
      key: const ValueKey('player-vacations'),
      title: l10n.playerDetailVacationsTitle,
      icon: PhosphorIconsDuotone.island,
      glyph: GlyphName.vacation,
      children: [
        if (vacations.isEmpty)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              l10n.playerDetailNoVacations,
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          )
        else
          for (final v in vacations)
            Padding(
              key: ValueKey('player-vacation-${v.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.playerDetailVacationRange(
                      playerDate(v.startsOn),
                      playerDate(v.endsOn),
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                  if (v.note != null && v.note!.isNotEmpty)
                    Text(
                      v.note!,
                      style: TextStyle(fontSize: 13, color: t.muted),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

/// Vaste afwezige weekdagen: de trainingsdagen als pillen, de afwezige
/// gemarkeerd. Alleen-lezen.
class PlayerStandingAbsencesCard extends StatelessWidget {
  const PlayerStandingAbsencesCard({
    super.key,
    required this.name,
    required this.absences,
  });

  final String name;
  final StandingAbsences absences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    // Only the days that are really off: a white "dinsdag" under this heading
    // reads as off too.
    final days = absences.choices.where(absences.isAbsentOn).toList();

    return RosterSectionCard(
      key: const ValueKey('player-standing-absences'),
      title: l10n.playerDetailStandingAbsencesTitle,
      icon: PhosphorIconsDuotone.calendarX,
      glyph: GlyphName.agenda,
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                days.isEmpty
                    ? l10n.playerDetailStandingAbsencesNone(name)
                    : l10n.playerDetailStandingAbsencesHint(name),
                style: TextStyle(fontSize: 13, color: t.muted),
              ),
              if (days.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final weekday in days)
                      _DayTag(
                        key: ValueKey('player-absence-day-$weekday'),
                        label: weekdayName(weekday),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Een vaste dag op het spelerdetail: een roze pil met inkrand (afwezig, nooit
/// rood). Alleen informatie, dus geen schaduw; de speler zet het zelf op
/// Profiel.
class _DayTag extends StatelessWidget {
  const _DayTag({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 32),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: AssistjeDesign.chosenAbsent,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AssistjeDesign.ink,
        ),
      ),
    ),
  );
}

/// Badges (emoji + label). Een tik legt uit hoe je hem haalt.
class PlayerAchievementsCard extends StatelessWidget {
  const PlayerAchievementsCard({
    super.key,
    required this.achievements,
    required this.onOpen,
  });

  final List<Achievement> achievements;

  /// Opens the explanation of one achievement.
  final ValueChanged<Achievement> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    return RosterSectionCard(
      key: const ValueKey('player-achievements'),
      title: l10n.playerDetailAchievementsTitle,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Wrap(
            spacing: 8,
            children: [
              for (final a in achievements)
                Semantics(
                  button: true,
                  child: TapArea(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onOpen(a),
                    // Room around the pill: a tap target of 44.
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Container(
                        key: ValueKey('player-achievement-${a.key}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        // Een crème pil met inkrand, zonder schaduw.
                        decoration: BoxDecoration(
                          color: t.raised,
                          borderRadius: BorderRadius.circular(
                            AssistjeTokens.radiusFull,
                          ),
                          border: Border.all(
                            color: AssistjeDesign.ink,
                            width: AssistjeDesign.stickerBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // De getekende titel (`TitleIcon`).
                            TitleIcon(titleKey: a.key, emoji: a.icon, size: 18),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                a.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: t.ink,
                                ),
                              ),
                            ),
                            // The server already puts the score in the label.
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Hoe vaak de speler elke dienst deed.
class PlayerDutiesCard extends StatelessWidget {
  const PlayerDutiesCard({super.key, required this.duties});

  final List<DutyCount> duties;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    return RosterSectionCard(
      key: const ValueKey('player-duties'),
      title: l10n.playerDetailDutiesTitle,
      children: [
        for (final d in duties)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    d.name,
                    style: TextStyle(fontSize: 15, color: t.ink),
                  ),
                ),
                Text(
                  l10n.playerDetailTimes(d.count),
                  key: ValueKey('player-duty-${d.slug}'),
                  style: TextStyle(fontWeight: FontWeight.w700, color: t.ink),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Laadweergave van het detail (platte kaarten met ronding 18, 14 ertussen).
class PlayerDetailSkeleton extends StatelessWidget {
  const PlayerDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return const Column(
      key: ValueKey('player-loading'),
      children: [
        AppCard(
          child: Row(
            children: [
              Skeleton.circle(size: 64),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Skeleton(height: 22, width: 160),
                    SizedBox(height: 8),
                    Skeleton(height: 14, width: 100),
                  ],
                ),
              ),
            ],
          ),
        ),
        gap,
        Skeleton(height: 36, radius: AssistjeTokens.radiusFull),
        gap,
        Skeleton(height: 96, radius: AssistjeDesign.cardRadius),
        gap,
        AppCard(padding: EdgeInsets.all(12), child: SkeletonList(count: 4)),
      ],
    );
  }
}

/// Blessure namens de speler (trainer, `InjuryCard` op de spelerpagina in de
/// PWA): een schakelaar, getint zolang de speler geblesseerd staat. Geen
/// einddatum: de trainer zet hem weer uit, of de speler meldt zich fit.
///
/// Een platte stickerkaart (een kaart met een schakelaar heeft geen schaduw; de
/// [StickerSwitch] is de knop), roze zolang de speler geblesseerd staat
/// (afwezig, nooit rood), met de getekende blessure van 26 en de titel in 700
/// 16.
class PlayerInjuryCard extends StatelessWidget {
  const PlayerInjuryCard({
    super.key,
    required this.player,
    required this.onChanged,
  });

  final PlayerProfile player;
  final ValueChanged<bool> onChanged;

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final injured = player.isInjured;
    return AppCard(
      key: const ValueKey('player-injury'),
      tint: injured ? AssistjeDesign.chosenAbsent : null,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: SwitchRowTap(
        onTap: () => onChanged(!injured),
        child: MergeSemantics(
          child: Row(
            children: [
              const Glyph(
                GlyphName.injury,
                key: ValueKey('player-injury-glyph'),
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      injured
                          ? l10n.playerInjuryActive(player.name)
                          : l10n.playerInjuryTitle,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      player.hasAccount
                          ? l10n.playerInjuryBodyAccount(player.name)
                          : l10n.playerInjuryBody,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: injured ? t.inkSoft : t.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StickerSwitch(
                key: const ValueKey('player-injury-switch'),
                value: injured,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}
