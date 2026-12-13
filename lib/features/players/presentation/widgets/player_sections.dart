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
    final dark = AssistjeDesign.of(context).dark;
    return RosterSectionCard(
      key: const ValueKey('player-manage'),
      title: l10n.playerDetailManageTitle,
      icon: PhosphorIconsDuotone.userGear,
      glyph: dark ? null : GlyphName.clipboard,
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
            padding: dark
                ? const EdgeInsets.fromLTRB(16, 10, 16, 12)
                : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
    final dark = AssistjeDesign.of(context).dark;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: dark ? 16 : 14, vertical: 12),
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
              style: TextStyle(
                fontWeight: dark ? FontWeight.w500 : FontWeight.w600,
                color: t.ink,
              ),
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
    final dark = AssistjeDesign.of(context).dark;
    return RosterSectionCard(
      key: const ValueKey('player-vacations'),
      title: l10n.playerDetailVacationsTitle,
      icon: PhosphorIconsDuotone.island,
      iconColor: dark ? StatusColors.vacation : null,
      glyph: GlyphName.vacation,
      children: [
        if (vacations.isEmpty)
          Padding(
            padding: EdgeInsets.all(dark ? 16 : 14),
            child: Text(
              l10n.playerDetailNoVacations,
              style: TextStyle(fontSize: dark ? 12 : 13, color: t.muted),
            ),
          )
        else if (dark)
          for (final v in vacations)
            Padding(
              key: ValueKey('player-vacation-${v.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Text(
                    l10n.playerDetailVacationRange(
                      playerDate(v.startsOn),
                      playerDate(v.endsOn),
                    ),
                    style: TextStyle(fontWeight: FontWeight.w500, color: t.ink),
                  ),
                  if (v.note != null && v.note!.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        v.note!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.muted),
                      ),
                    ),
                  ],
                ],
              ),
            )
        else
          // Licht: de periode 700 15 met de notitie eronder (zoals de
          // vakantiesheet op Profiel), zodat niets afgekapt hoeft.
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
    final dark = AssistjeDesign.of(context).dark;
    return RosterSectionCard(
      key: const ValueKey('player-standing-absences'),
      title: l10n.playerDetailStandingAbsencesTitle,
      icon: PhosphorIconsDuotone.calendarX,
      iconColor: dark ? t.primary : null,
      glyph: dark ? null : GlyphName.agenda,
      children: [
        Padding(
          padding: EdgeInsets.all(dark ? 16 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.playerDetailStandingAbsencesHint(name),
                style: TextStyle(fontSize: dark ? 12 : 13, color: t.muted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final weekday in absences.choices)
                    if (dark)
                      // Nooit vol rood, de lichte afwezig-tint
                      // met rode letters (zoals de RSVP-rondjes).
                      StickerChoicePill(
                        key: ValueKey('player-absence-day-$weekday'),
                        label: weekdayName(weekday),
                        selected: absences.isAbsentOn(weekday),
                        onTap: null,
                        selectedColor: AssistjeDesign.chosenAbsent,
                        selectedForeground: AssistjeDesign.dangerText,
                      )
                    else
                      _DayTag(
                        key: ValueKey('player-absence-day-$weekday'),
                        label: weekdayName(weekday),
                        absent: absences.isAbsentOn(weekday),
                      ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Een vaste dag op het spelerdetail (licht): een pil met inkrand, roze als
/// de speler dan nooit kan (afwezig, nooit rood), anders wit. Alleen
/// informatie, dus geen schaduw; de speler zet het zelf op Profiel.
class _DayTag extends StatelessWidget {
  const _DayTag({super.key, required this.label, required this.absent});

  final String label;
  final bool absent;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: absent,
    child: Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: absent ? AssistjeDesign.chosenAbsent : Colors.white,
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
    ),
  );
}

/// Badges (emoji + label, en hoe vaak).
class PlayerAchievementsCard extends StatelessWidget {
  const PlayerAchievementsCard({super.key, required this.achievements});

  final List<Achievement> achievements;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return RosterSectionCard(
      key: const ValueKey('player-achievements'),
      title: l10n.playerDetailAchievementsTitle,
      children: [
        Padding(
          padding: EdgeInsets.all(dark ? 12 : 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in achievements)
                Tooltip(
                  message: a.detail ?? a.label,
                  child: Container(
                    key: ValueKey('player-achievement-${a.key}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    // Licht: een crème pil met inkrand, zonder schaduw (hij
                    // toont alleen).
                    decoration: BoxDecoration(
                      color: t.raised,
                      borderRadius: BorderRadius.circular(
                        AssistjeTokens.radiusFull,
                      ),
                      border: dark
                          ? null
                          : Border.all(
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
                        if (dark)
                          Text(
                            a.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: t.ink,
                            ),
                          )
                        else
                          // Bij grote tekst breekt het label af in plaats
                          // van uit de pil te lopen.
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
                        if (a.count > 1) ...[
                          const SizedBox(width: 6),
                          Text(
                            l10n.playerDetailTimes(a.count),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: dark ? t.muted : t.inkSoft,
                            ),
                          ),
                        ],
                      ],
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
    final dark = AssistjeDesign.of(context).dark;
    return RosterSectionCard(
      key: const ValueKey('player-duties'),
      title: l10n.playerDetailDutiesTitle,
      children: [
        for (final d in duties)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: dark ? 16 : 14,
              vertical: 12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    d.name,
                    style: TextStyle(fontSize: dark ? null : 15, color: t.ink),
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

/// Laadweergave van het detail (licht: platte kaarten met ronding 18, 14
/// ertussen).
class PlayerDetailSkeleton extends StatelessWidget {
  const PlayerDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AssistjeDesign.of(context).dark;
    final gap = SizedBox(height: dark ? 12 : 14);
    return Column(
      key: const ValueKey('player-loading'),
      children: [
        const AppCard(
          lifted: false,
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
        const Skeleton(height: 36, radius: AssistjeTokens.radiusFull),
        gap,
        Skeleton(
          height: 96,
          radius: dark ? AssistjeTokens.radius2xl : AssistjeDesign.cardRadius,
        ),
        gap,
        const AppCard(
          padding: EdgeInsets.all(12),
          lifted: false,
          child: SkeletonList(count: 4),
        ),
      ],
    );
  }
}

/// Blessure namens de speler (trainer, `InjuryCard` op de spelerpagina in de
/// PWA): een schakelaar, getint zolang de speler geblesseerd staat. Geen
/// einddatum: de trainer zet hem weer uit, of de speler meldt zich fit.
///
/// Licht: een platte stickerkaart (een kaart met een schakelaar heeft geen
/// schaduw; de [StickerSwitch] is de knop), roze zolang de speler
/// geblesseerd staat (afwezig, nooit rood), met de getekende blessure van 26
/// en de titel in 700 16. Donker: rood getint zoals altijd.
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
      lifted: false,
      tint: injured ? AssistjeDesign.chosenAbsent : null,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (!dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final injured = player.isInjured;
    return AppCard(
      key: const ValueKey('player-injury'),
      color: injured ? const Color(0x26EF4444) : null,
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppIcon(
                        PhosphorIconsDuotone.ambulance,
                        size: 18,
                        color: StatusColors.red500,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          injured
                              ? l10n.playerInjuryActive(player.name)
                              : l10n.playerInjuryTitle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: injured ? const Color(0xFFFECACA) : t.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    player.hasAccount
                        ? l10n.playerInjuryBodyAccount(player.name)
                        : l10n.playerInjuryBody,
                    style: TextStyle(fontSize: 13, color: t.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            appSwitch(
              context,
              key: const ValueKey('player-injury-switch'),
              value: injured,
              activeTrackColor: StatusColors.red500,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
