import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/daylight.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/hall_of_fame_models.dart';

/// Tik op een speler (alleen als er een `player_id` is).
typedef OpenPlayer = void Function(int playerId);

/// Een kaart met kop, voor een blok in de Hall of Fame.
class HofCard extends StatelessWidget {
  const HofCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.iconColor,
    this.glyph,
  });

  final String title;
  final IconData icon;
  final Color? iconColor;

  /// De tekening in de kop; zonder blijft [icon] staan.
  final GlyphName? glyph;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Semantics(
              container: true,
              header: true,
              child: Row(
                children: [
                  if (glyph != null)
                    Glyph(glyph!, size: 18)
                  else
                    AppIcon(icon, size: 16, color: iconColor ?? t.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: SectionLabel.style(t.ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Een ranglijst (`Podium` in de PWA): plek, avatar, naam en de waarde.
class HofPodium extends StatefulWidget {
  const HofPodium({
    super.key,
    required this.title,
    required this.icon,
    required this.rows,
    required this.valueOf,
    required this.unit,
    required this.onOpenPlayer,
    this.subvalueOf,
    this.emptyHint,
    this.glyph,
    this.meId,
  });

  /// Zoveel plekken staan er ingeklapt; de rest achter "Alle N tonen".
  static const previewCount = 3;

  final String title;
  final IconData icon;

  /// De tekening in de kop.
  final GlyphName? glyph;
  final List<HofLeader> rows;
  final int Function(HofLeader row) valueOf;
  final String? Function(HofLeader row)? subvalueOf;
  final String unit;

  /// How to get here, when "the most [unit]" does not say it.
  final String? emptyHint;
  final OpenPlayer onOpenPlayer;

  /// Jouw speler-id (uit je profiel): die plek krijgt het label "Jij" (op het
  /// podium in plaats van je voornaam, vanaf plek 4 naast je naam in de gele
  /// sticker).
  final int? meId;

  @override
  State<HofPodium> createState() => _HofPodiumState();
}

/// Ingeklapt: alleen het podium (top 3). Zo past de hele Ranking op een paar
/// schermen in plaats van een lange lijst per ranglijst; uitklappen kan per
/// kaart, in place.
class _HofPodiumState extends State<HofPodium> {
  bool _expanded = false;

  String get _keyBase {
    final key = widget.key;
    return key is ValueKey<String> ? key.value : 'hof-podium';
  }

  /// `Podium` in `HallOfFame.tsx`: de top 3 op sokkels (2 · 1 · 3), de
  /// plekken vanaf 4 achter een uitklapknop.
  @override
  Widget build(BuildContext context) {
    return _light(context);
  }

  /// Volgens het bord Ranglijst, elke ranglijst als eigen witte kaart: een
  /// kop in Archivo Black, het [Podium] voor de top 3 en plek 4+ als rijen
  /// onder een streep (achter de uitklapknop, zodat de ranglijsten samen kort
  /// blijven).
  Widget _light(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final rows = widget.rows;
    final rest = rows.skip(HofPodium.previewCount).toList();
    // Jouw plek vanaf 4 (zonder profiel is niemand het).
    bool mine(HofLeader row) =>
        widget.meId != null && row.playerId == widget.meId;

    PodiumPlace? place(int rank) {
      if (rank > rows.length) return null;
      final row = rows[rank - 1];
      final you = row.playerId == widget.meId;
      final value = widget.valueOf(row);
      final subvalue = widget.subvalueOf?.call(row);
      return PodiumPlace(
        name: row.name.split(' ').first,
        initials: AppAvatar.initialsOf(row.name),
        value: '$value',
        label: l10n.hallOfFamePlace(rank),
        avatar: row.avatarUrl == null
            ? null
            : AppAvatar(
                name: row.name,
                imageUrl: row.avatarUrl,
                size: rank == 1 ? 58 : 48,
              ),
        youLabel: you ? l10n.statsMe : null,
        semanticsLabel: [
          l10n.hallOfFamePlace(rank),
          if (you) l10n.statsMe,
          row.name,
          '$value ${widget.unit}',
          ?subvalue,
        ].join(', '),
        tapKey: ValueKey('hof-leader-${row.playerId}'),
        onTap: () => widget.onOpenPlayer(row.playerId),
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  header: true,
                  child: Row(
                    children: [
                      if (widget.glyph case final glyph?)
                        Glyph(glyph, size: 26)
                      else
                        AppIcon(widget.icon, size: 22, color: t.ink),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: DesignType.wide(fontSize: 20, color: t.ink),
                        ),
                      ),
                    ],
                  ),
                ),
                if (rows.isEmpty)
                  EmptyState(
                    presenter: Presenter.daanSupporter,
                    icon: widget.icon,
                    glyph: widget.glyph,
                    title: l10n.hallOfFameLeaderboardEmpty,
                    description:
                        widget.emptyHint ??
                        l10n.hallOfFameEmptyMost(widget.unit),
                  )
                else ...[
                  const SizedBox(height: 16),
                  Podium(first: place(1)!, second: place(2), third: place(3)),
                ],
              ],
            ),
          ),
          if (rest.isNotEmpty) ...[
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, row) in rest.indexed) ...[
                            // Geen stippellijn tegen jouw gele sticker aan
                            // (zoals de Poule).
                            if (!mine(row) && (i == 0 || !mine(rest[i - 1])))
                              const StickerDivider(),
                            _RestRow(
                              key: ValueKey('hof-leader-${row.playerId}'),
                              rank: i + HofPodium.previewCount + 1,
                              row: row,
                              value: widget.valueOf(row),
                              subvalue: widget.subvalueOf?.call(row),
                              you: mine(row),
                              onTap: () => widget.onOpenPlayer(row.playerId),
                            ),
                          ],
                          if (!mine(rest.last)) const StickerDivider(),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            _ExpandToggle(
              key: ValueKey('$_keyBase-toggle'),
              expanded: _expanded,
              label: _expanded
                  ? l10n.hallOfFameHideRanking
                  : l10n.hallOfFameShowFullRanking(rest.length),
              onTap: () {
                unawaited(Haptics.selection());
                setState(() => _expanded = !_expanded);
              },
            ),
          ] else
            const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Een plek vanaf 4 onder het podium.
class _RestRow extends StatelessWidget {
  const _RestRow({
    super.key,
    required this.rank,
    required this.row,
    required this.value,
    required this.onTap,
    this.subvalue,
    this.you = false,
  });

  final int rank;
  final HofLeader row;
  final int value;
  final String? subvalue;
  final VoidCallback onTap;

  /// Jouw rij: een zon-gele sticker met je naam en het label "Jij".
  final bool you;

  /// De binnenruimte van een rij.
  static const double _padH = 16;
  static const double _padV = 9;

  /// De marge rond jouw sticker; marge en binnenruimte samen zijn die van
  /// een gewone rij, zodat alles recht onder elkaar blijft staan.
  static const double _mineMarginH = 6;
  static const double _mineMarginV = 4;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    return _light(context, t);
  }

  /// `.lr` van het bord Ranglijst: plek, avatar 34 met inkrand, naam,
  /// de waarde in Archivo Black. Jouw rij is de zon-gele sticker van de andere
  /// lijsten (Poule, Boetepot, Spelers): inkrand, ronding 12, kleine schaduw.
  Widget _light(BuildContext context, AssistjeTokens t) {
    final t = AssistjeTokens.onFill(context, you ? AssistjeDesign.sun : null);
    final l10n = AppLocalizations.of(context);
    final subvalue = this.subvalue;
    final content = Row(
      children: [
        SizedBox(
          width: 22,
          child: Text(
            '$rank',
            style: DesignType.cond(
              fontSize: 20,
              color: t.ink,
              height: 1,
              letterSpacing: 0,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
        const SizedBox(width: 12),
        AppAvatar(name: row.name, imageUrl: row.avatarUrl, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            children: [
              // Je naam kapt af; het label "Jij" blijft heel.
              Flexible(
                child: Text(
                  row.name,
                  maxLines: fitLines(context),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: you ? FontWeight.w800 : FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
              if (you) ...[
                const SizedBox(width: 6),
                // Op de gele sticker is het label wit (zoals bij Stats).
                YouTag(
                  key: const ValueKey('hof-rest-you'),
                  label: l10n.statsMe,
                  fill: Colors.white,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (subvalue != null) ...[
          Text(
            subvalue,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: t.muted,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Text(
          '$value',
          style: DesignType.wide(fontSize: 18, color: t.ink, height: 1.2),
        ),
      ],
    );

    final Widget tile;
    if (!you) {
      tile = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _padH,
              vertical: _padV,
            ),
            child: content,
          ),
        ),
      );
    } else {
      const radius = BorderRadius.all(Radius.circular(12));
      tile = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _mineMarginH,
          vertical: _mineMarginV,
        ),
        child: DecoratedBox(
          key: const ValueKey('hof-rest-mine'),
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: AssistjeDesign.of(context).shadow(StickerLift.dot),
          ),
          child: Material(
            color: AssistjeDesign.sun,
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _padH - _mineMarginH,
                  vertical: _padV - _mineMarginV,
                ),
                child: Daylight(child: content),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: [
        '$rank',
        if (you) l10n.statsMe,
        row.name,
        '$value',
        ?subvalue,
      ].join(', '),
      excludeSemantics: true,
      child: tile,
    );
  }
}

class _ExpandToggle extends StatelessWidget {
  const _ExpandToggle({
    super.key,
    required this.expanded,
    required this.label,
    required this.onTap,
  });

  final bool expanded;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    // Een witte stickerknop in het midden, met een pijltje dat meedraait.
    return Semantics(
      expanded: expanded,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Center(
          child: SecondaryButton(
            label: label,
            size: AppButtonSize.sm,
            onPressed: onTap,
            icon: AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 220),
              child: Icon(PhosphorIconsBold.caretDown, size: 13, color: t.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Een strook titels (`TitlesStrip`): per titel icoon, naam, houder(s) en
/// de waarde. Een gedeelde titel opent de lijst van houders.
class HofTitlesCard extends StatelessWidget {
  const HofTitlesCard({
    super.key,
    required this.heading,
    required this.icon,
    required this.titles,
    required this.onOpenTitle,
    this.iconColor,
    this.glyph,
  });

  final String heading;
  final IconData icon;
  final Color? iconColor;

  /// De tekening in de kop.
  final GlyphName? glyph;
  final List<HofTitle> titles;

  /// Opens the sheet with the explanation and the holders.
  final ValueChanged<HofTitle> onOpenTitle;

  @override
  Widget build(BuildContext context) {
    return HofCard(
      title: heading,
      icon: icon,
      iconColor: iconColor,
      glyph: glyph,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          children: [
            for (final title in titles)
              _TitleRow(
                key: ValueKey('hof-title-${title.group}-${title.key}'),
                title: title,
                onTap: () => onOpenTitle(title),
              ),
          ],
        ),
      ),
    );
  }
}

/// Eén titel, als `TitlesStrip` in de PWA: emoji (grijs en vervaagd zolang
/// niemand hem heeft), de titel met eronder de stand of de drempel, en rechts
/// de houder (avatar + voornaam) of de gedeelde stapel.
class _TitleRow extends StatelessWidget {
  const _TitleRow({super.key, required this.title, this.onTap});

  final HofTitle title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final holder = title.holder;
    final held = holder != null || title.isShared;

    // Zonder de drempel leest "Nog niemand" als een fout; met drempel lees
    // je dat er nog te weinig gespeeld is.
    final caption = title.caption;
    final String sub;
    if (held) {
      final amount = [?title.value, ?caption].join(' ');
      // Rechts staat alleen het fotootje, dus de naam hier.
      sub = holder != null && !title.isShared
          ? [
              holder.name.split(' ').first,
              if (amount.isNotEmpty) amount,
            ].join(' · ')
          : amount;
    } else if (title.minimum > 1 && caption != null && caption.isNotEmpty) {
      sub = l10n.hallOfFameNoHolderFrom(title.minimum, caption);
    } else if (title.key == 'sven_van_beek') {
      // Hier is "niemand" juist goed nieuws.
      sub = l10n.hallOfFameOwnGoalNobody;
    } else {
      sub = l10n.hallOfFameNoHolder;
    }

    // `TitleIcon` in een vaste kolom van 32, stil zolang niemand hem heeft.
    final emoji = SizedBox(
      width: 32,
      child: Center(
        child: TitleIcon(
          key: ValueKey('hof-title-icon-${title.key}'),
          titleKey: title.key,
          emoji: title.icon,
          size: 28,
          muted: !held,
        ),
      ),
    );

    Widget? trailing;
    if (title.isShared) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AvatarStack(people: title.holders),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              l10n.hallOfFameSharedShort,
              maxLines: fitLines(context),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: t.muted,
              ),
            ),
          ),
        ],
      );
    } else if (holder != null) {
      // Alleen het fotootje; de voornaam staat al in de regel onder de
      // titel.
      trailing = AppAvatar(
        name: holder.name,
        imageUrl: holder.avatarUrl,
        size: 36,
      );
    }

    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              emoji,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    if (sub.isNotEmpty)
                      Text(sub, style: TextStyle(fontSize: 12, color: t.muted)),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                // PWA: `w-32` rechts.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 146),
                  child: trailing,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.people});

  final List<HofPerson> people;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(3).toList();
    return SizedBox(
      width: 32 + (shown.length - 1) * 24,
      height: 32,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * 24,
              child: AppAvatar(
                name: shown[i].name,
                labelled: true,
                imageUrl: shown[i].avatarUrl,
                size: 32,
              ),
            ),
        ],
      ),
    );
  }
}

/// "7 op rij aanwezig" instead of a bare "7".
String? hofAwardValue(PeriodAwardWinner award, Map<String, String> captions) {
  final value = award.value;
  if (value == null || value.isEmpty) return value;
  return [
    value,
    ?captions[award.titleKey],
  ].where((part) => part.isNotEmpty).join(' ');
}

/// De erelijst: per afgesloten periode de winnaars.
class HofAwardsCard extends StatelessWidget {
  const HofAwardsCard({
    super.key,
    required this.groups,
    required this.captions,
    required this.onOpenAward,
  });

  final List<PeriodAwardGroup> groups;

  /// What the number of an award counts, by title key.
  final Map<String, String> captions;

  /// Opens the sheet with the explanation and the winner.
  final ValueChanged<PeriodAwardWinner> onOpenAward;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return HofCard(
      key: const ValueKey('hof-awards'),
      title: l10n.hallOfFameAwards,
      icon: PhosphorIconsDuotone.trophy,
      glyph: GlyphName.trophy,
      iconColor: StatusColors.amber500,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final group in groups) ...[
              const SizedBox(height: 8),
              Text(
                group.periodName.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: t.muted,
                ),
              ),
              for (final winner in group.winners)
                TapInk(
                  key: ValueKey(
                    'hof-award-${group.periodId}-${winner.titleKey}',
                  ),
                  onTap: () => onOpenAward(winner),
                  // Zelfde opbouw als `_TitleRow`: vaste emoji-kolom, titel
                  // met de stand eronder, rechts de winnaar. Zo staat elke
                  // kolom recht onder die van de rij erboven.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        // Even groot als in de titels erboven.
                        SizedBox(
                          width: 32,
                          child: Center(
                            child: TitleIcon(
                              titleKey: winner.titleKey,
                              emoji: winner.icon,
                              size: 28,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                winner.label,
                                maxLines: fitLines(context),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: t.ink,
                                ),
                              ),
                              if (winner.value != null &&
                                  winner.value!.isNotEmpty)
                                Text(
                                  hofAwardValue(winner, captions)!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: t.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 128),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppAvatar(
                                name: winner.name,
                                imageUrl: winner.avatarUrl,
                                size: 32,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  winner.name.split(' ').first,
                                  maxLines: fitLines(context),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: t.inkSoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One achievement with everybody who earned it.
class HofBadgeGroup {
  HofBadgeGroup({required this.key, required this.icon, required this.label});

  final String key;
  final String icon;
  final String label;
  final List<({HofPerson person, String? value})> holders = [];

  /// The API gives badges per player, with the score inside the label
  /// ("Geitje (17)", "Uitblinker ×3"). Turn that into one row per
  /// achievement and keep the score with the player.
  static List<HofBadgeGroup> fromPlayers(List<BadgePlayer> players) {
    final groups = <String, HofBadgeGroup>{};
    for (final player in players) {
      for (final badge in player.badges) {
        final match = _score.firstMatch(badge.label);
        final group = groups.putIfAbsent(
          badge.key,
          () => HofBadgeGroup(
            key: badge.key,
            icon: badge.icon,
            label: match?.group(1) ?? badge.label,
          ),
        );
        group.holders.add((
          person: HofPerson(
            playerId: player.playerId,
            name: player.name,
            avatarUrl: player.avatarUrl,
          ),
          value: match?.group(2) ?? match?.group(3),
        ));
      }
    }
    return groups.values.toList();
  }

  /// "Geitje (17)" without the score of one player.
  static String nameOf(String label) =>
      _score.firstMatch(label)?.group(1) ?? label;

  static final _score = RegExp(r'^(.+?)\s*(?:(×\d+)|\((\d+)\))$');
}

/// "Behaalde prestaties": one row per achievement, like the titles above it.
class HofBadgesCard extends StatelessWidget {
  const HofBadgesCard({
    super.key,
    required this.players,
    required this.emptyText,
    required this.onOpenBadge,
  });

  final List<BadgePlayer> players;
  final String emptyText;

  /// Opens the sheet with the explanation and the holders.
  final ValueChanged<HofBadgeGroup> onOpenBadge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final groups = HofBadgeGroup.fromPlayers(players);
    return HofCard(
      key: const ValueKey('hof-badges'),
      title: l10n.hallOfFameBadges,
      icon: PhosphorIconsDuotone.sealCheck,
      glyph: GlyphName.seal,
      iconColor: StatusColors.amber500,
      child: groups.isEmpty
          ? Padding(
              key: const ValueKey('hof-badges-empty'),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(
                emptyText,
                style: TextStyle(fontSize: 14, color: t.muted),
              ),
            )
          : Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                children: [
                  for (final group in groups)
                    Semantics(
                      button: true,
                      child: InkWell(
                        key: ValueKey('hof-badge-${group.key}'),
                        onTap: () => onOpenBadge(group),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 32,
                                child: Center(
                                  child: TitleIcon(
                                    titleKey: group.key,
                                    emoji: group.icon,
                                    size: 28,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      group.label,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: t.ink,
                                      ),
                                    ),
                                    Text(
                                      [
                                        for (final holder in group.holders)
                                          holder.person.name.split(' ').first,
                                      ].join(', '),
                                      maxLines: fitLines(context),
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: t.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              _AvatarStack(
                                people: [
                                  for (final holder in group.holders)
                                    holder.person,
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

/// Ruimte tussen blokken.
const hofGap = SizedBox(height: 12);

/// De sportterm (of [fallback]) in kleine letters, voor eenheden.
String hofTerm(String? term, String fallback) =>
    (term ?? fallback).toLowerCase();
