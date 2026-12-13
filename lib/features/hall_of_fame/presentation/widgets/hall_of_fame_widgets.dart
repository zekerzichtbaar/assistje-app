import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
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
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      ),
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
  final OpenPlayer onOpenPlayer;

  /// Jouw speler-id (uit je profiel): die plek krijgt "Jij" in geel.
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
    if (!AssistjeDesign.of(context).dark) return _light(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final rows = widget.rows;
    final rest = rows.skip(HofPodium.previewCount).toList();
    HofLeader? at(int index) => index < rows.length ? rows[index] : null;
    Widget slot(int rank) => Expanded(
      child: _PodiumSlot(
        rank: rank,
        row: at(rank - 1),
        valueOf: widget.valueOf,
        subvalueOf: widget.subvalueOf,
        unit: widget.unit,
        onOpenPlayer: widget.onOpenPlayer,
      ),
    );

    return HofCard(
      title: widget.title,
      icon: widget.icon,
      glyph: widget.glyph,
      child: rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 36, 16, 48),
              child: Text(
                l10n.hallOfFameLeaderboardEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: t.muted),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 8,
                    children: [slot(2), slot(1), slot(3)],
                  ),
                ),
                if (rest.isNotEmpty) ...[
                  AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                    alignment: Alignment.topCenter,
                    child: _expanded
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, row) in rest.indexed) ...[
                                const StickerDivider(),
                                _RestRow(
                                  key: ValueKey('hof-leader-${row.playerId}'),
                                  rank: i + HofPodium.previewCount + 1,
                                  row: row,
                                  value: widget.valueOf(row),
                                  subvalue: widget.subvalueOf?.call(row),
                                  onTap: () =>
                                      widget.onOpenPlayer(row.playerId),
                                ),
                              ],
                            ],
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  if (_expanded) const StickerDivider(),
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
                ],
              ],
            ),
    );
  }

  /// Licht, volgens het bord Ranglijst: een kop in Archivo Black los op de
  /// grond, het [Podium] voor de top 3 en plek 4+ als één stickergroep
  /// (achter de uitklapknop, zodat de ranglijsten samen kort blijven).
  Widget _light(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final rows = widget.rows;
    final rest = rows.skip(HofPodium.previewCount).toList();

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
                ring: AssistjeDesign.ink,
                ringWidth: AssistjeDesign.stickerBorder,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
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
            icon: widget.icon,
            glyph: widget.glyph,
            title: l10n.hallOfFameLeaderboardEmpty,
          )
        else ...[
          const SizedBox(height: 16),
          Podium(first: place(1)!, second: place(2), third: place(3)),
        ],
        if (rest.isNotEmpty) ...[
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, row) in rest.indexed) ...[
                            if (i > 0) const StickerDivider(),
                            _RestRow(
                              key: ValueKey('hof-leader-${row.playerId}'),
                              rank: i + HofPodium.previewCount + 1,
                              row: row,
                              value: widget.valueOf(row),
                              subvalue: widget.subvalueOf?.call(row),
                              you: row.playerId == widget.meId,
                              onTap: () => widget.onOpenPlayer(row.playerId),
                            ),
                          ],
                        ],
                      ),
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
        ],
      ],
    );
  }
}

/// De vaste kleuren van het podium (`RANK_TONE`): geel, blauw, roze —
/// dezelfde als het Ranking-icoon.
Color _rankColor(int rank) => switch (rank) {
  1 => const Color(0xFFFFC93C),
  2 => const Color(0xFF8BE6F2),
  _ => const Color(0xFFFFB3AB),
};

/// Eén plek op het podium (`PodiumSlot`): avatar met gekleurde inkrand,
/// voornaam, de waarde in smalle letters, en de sokkel met het plaatsnummer.
/// Alles staat op één bodemlijn, dus een hogere sokkel duwt de speler
/// letterlijk naar boven.
class _PodiumSlot extends StatelessWidget {
  const _PodiumSlot({
    required this.rank,
    required this.row,
    required this.valueOf,
    required this.subvalueOf,
    required this.unit,
    required this.onOpenPlayer,
  });

  final int rank;
  final HofLeader? row;
  final int Function(HofLeader row) valueOf;
  final String? Function(HofLeader row)? subvalueOf;
  final String unit;
  final OpenPlayer onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final row = this.row;
    final hero = rank == 1;
    final avatarSize = hero ? 64.0 : 48.0;
    // Zoals het web: de inkrand ook in het donker (op de vaste kleuren).
    const ink = AssistjeDesign.ink;

    final Widget avatar;
    if (row != null) {
      avatar = Container(
        padding: EdgeInsets.all(hero ? 3 : 2),
        decoration: BoxDecoration(
          color: _rankColor(rank),
          shape: BoxShape.circle,
          border: Border.all(color: ink, width: AssistjeDesign.stickerBorder),
          boxShadow: hero ? design.shadow(StickerLift.dot) : null,
        ),
        child: AppAvatar(
          name: row.name,
          imageUrl: row.avatarUrl,
          size: avatarSize,
        ),
      );
    } else {
      avatar = Opacity(
        opacity: 0.4,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: t.line, shape: BoxShape.circle),
          child: AppAvatar(name: '?', size: avatarSize),
        ),
      );
    }

    final subvalue = row == null ? null : subvalueOf?.call(row);
    Widget person = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        avatar,
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 120),
          child: Text(
            row == null ? '—' : row.name.split(' ').first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: hero ? 14 : 12,
              fontWeight: FontWeight.w600,
              color: row == null ? t.muted : t.ink,
            ),
          ),
        ),
        const SizedBox(height: 2),
        if (row == null)
          Text('—', style: TextStyle(fontSize: 14, color: t.muted))
        else
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${valueOf(row)}',
                  style: DesignType.cond(
                    fontSize: hero ? 20 : 16,
                    color: hero ? t.ink : t.inkSoft,
                    height: 1.4,
                  ),
                ),
                if (subvalue != null)
                  TextSpan(
                    text: ' $subvalue',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: t.muted,
                    ),
                  ),
              ],
            ),
            // Het getal staat zonder eenheid (zoals het web); de
            // schermlezer hoort hem wel.
            semanticsLabel: [
              row.name,
              '${valueOf(row)} $unit',
              ?subvalue,
            ].join(', '),
          ),
      ],
    );
    if (row != null) {
      person = Semantics(
        button: true,
        child: GestureDetector(
          key: ValueKey('hof-leader-${row.playerId}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onOpenPlayer(row.playerId),
          child: person,
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        person,
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Container(
            key: ValueKey('hof-podium-base-$rank'),
            width: double.infinity,
            height: switch (rank) {
              1 => 64,
              2 => 44,
              _ => 32,
            },
            padding: const EdgeInsets.only(top: 4),
            alignment: Alignment.topCenter,
            decoration: BoxDecoration(
              color: row == null ? t.raised : _rankColor(rank),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border(
                top: _side(row == null ? t.line : ink),
                left: _side(row == null ? t.line : ink),
                right: _side(row == null ? t.line : ink),
              ),
            ),
            child: Text(
              '$rank',
              style: DesignType.wide(
                fontSize: 15,
                height: 1,
                color: row == null ? t.muted : AssistjeDesign.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }

  static BorderSide _side(Color color) =>
      BorderSide(color: color, width: AssistjeDesign.stickerBorder);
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

  /// Jouw rij: geel, met "Jij" in plaats van je naam (alleen licht).
  final bool you;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    if (!dark) return _light(context, t);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Text(
                '$rank',
                textAlign: TextAlign.center,
                style: DesignType.cond(
                  fontSize: 16,
                  color: t.inkSoft,
                  height: 1,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
            const SizedBox(width: 10),
            AppAvatar(
              name: row.name,
              imageUrl: row.avatarUrl,
              size: 36,
              ring: dark ? null : AssistjeDesign.ink,
              ringWidth: 1.5,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$value',
                    style: DesignType.cond(
                      fontSize: 18,
                      color: t.ink,
                      height: 1.2,
                    ),
                  ),
                  if (subvalue != null)
                    TextSpan(
                      text: ' $subvalue',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: t.muted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// `.lr` van het bord Ranglijst: plek, avatar 34 met inkrand, naam,
  /// de waarde in Archivo Black; jouw rij in zon.
  Widget _light(BuildContext context, AssistjeTokens t) {
    final l10n = AppLocalizations.of(context);
    final subvalue = this.subvalue;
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
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          color: you ? AssistjeDesign.sun : null,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: Text(
                      '$rank',
                      style:
                          DesignType.cond(
                            fontSize: 20,
                            color: AssistjeDesign.ink,
                            height: 1,
                            letterSpacing: 0,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  AppAvatar(
                    name: row.name,
                    imageUrl: row.avatarUrl,
                    size: 34,
                    ring: AssistjeDesign.ink,
                    ringWidth: AssistjeDesign.stickerBorder,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      you ? l10n.statsMe : row.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: you ? FontWeight.w800 : FontWeight.w600,
                        color: AssistjeDesign.ink,
                      ),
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
                    style: DesignType.wide(
                      fontSize: 18,
                      color: AssistjeDesign.ink,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
    required this.onOpenPlayer,
    this.iconColor,
    this.glyph,
  });

  final String heading;
  final IconData icon;
  final Color? iconColor;

  /// De tekening in de kop.
  final GlyphName? glyph;
  final List<HofTitle> titles;
  final OpenPlayer onOpenPlayer;

  Future<void> _showHolders(BuildContext context, HofTitle title) async {
    unawaited(Haptics.light());
    await showAppSheet<void>(
      context: context,
      title: '${title.icon} ${title.label}'.trim(),
      scrollable: true,
      builder: (sheetContext) => Column(
        key: const ValueKey('hof-holders-sheet'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final holder in title.holders)
            ListTile(
              key: ValueKey('hof-holder-${holder.playerId}'),
              contentPadding: EdgeInsets.zero,
              leading: AppAvatar(
                name: holder.name,
                imageUrl: holder.avatarUrl,
                size: 32,
              ),
              title: Text(holder.name),
              onTap: holder.playerId == null
                  ? null
                  : () {
                      Navigator.of(sheetContext).pop();
                      onOpenPlayer(holder.playerId!);
                    },
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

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
                onTap: title.isShared
                    ? () => _showHolders(context, title)
                    : title.holder?.playerId == null
                    ? null
                    : () => onOpenPlayer(title.holder!.playerId!),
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
              maxLines: 1,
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
        ring: AssistjeDesign.of(context).dark ? null : AssistjeDesign.ink,
        ringWidth: 1.5,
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
                  constraints: const BoxConstraints(maxWidth: 128),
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
    final t = AssistjeTokens.of(context);
    final shown = people.take(3).toList();
    return SizedBox(
      width: 32 + (shown.length - 1) * 18,
      height: 32,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * 18,
              child: AppAvatar(
                name: shown[i].name,
                imageUrl: shown[i].avatarUrl,
                size: 32,
                ring: t.surface,
              ),
            ),
        ],
      ),
    );
  }
}

/// De erelijst: per afgesloten periode de winnaars.
class HofAwardsCard extends StatelessWidget {
  const HofAwardsCard({
    super.key,
    required this.groups,
    required this.onOpenPlayer,
  });

  final List<PeriodAwardGroup> groups;
  final OpenPlayer onOpenPlayer;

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
                InkWell(
                  key: ValueKey(
                    'hof-award-${group.periodId}-${winner.titleKey}',
                  ),
                  onTap: winner.playerId == null
                      ? null
                      : () => onOpenPlayer(winner.playerId!),
                  // Zelfde opbouw als `_TitleRow`: vaste emoji-kolom, titel
                  // met de stand eronder, rechts de winnaar. Zo staat elke
                  // kolom recht onder die van de rij erboven.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: Center(
                            child: TitleIcon(
                              titleKey: winner.titleKey,
                              emoji: winner.icon,
                              size: 18,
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
                                maxLines: 1,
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
                                  winner.value!,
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
                                  maxLines: 1,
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

/// Spelers met badges ("Behaalde prestaties").
class HofBadgesCard extends StatelessWidget {
  const HofBadgesCard({
    super.key,
    required this.players,
    required this.emptyText,
    required this.onOpenPlayer,
  });

  final List<BadgePlayer> players;
  final String emptyText;
  final OpenPlayer onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    const badgeText = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: StatusColors.amber900,
    );
    return HofCard(
      key: const ValueKey('hof-badges'),
      title: l10n.hallOfFameBadges,
      icon: PhosphorIconsDuotone.sealCheck,
      glyph: GlyphName.seal,
      iconColor: StatusColors.amber500,
      child: players.isEmpty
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
                  for (final player in players)
                    InkWell(
                      key: ValueKey('hof-badge-player-${player.playerId}'),
                      onTap: () => onOpenPlayer(player.playerId),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppAvatar(
                              name: player.name,
                              imageUrl: player.avatarUrl,
                              size: 32,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    player.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: t.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      for (final badge in player.badges)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          // Een gele sticker met inkrand
                                          // (de huisstijl).
                                          decoration: !dark
                                              ? BoxDecoration(
                                                  color: AssistjeDesign.sun,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        AssistjeTokens
                                                            .radiusFull,
                                                      ),
                                                  border: Border.all(
                                                    color: AssistjeDesign.ink,
                                                    width: 1.5,
                                                    strokeAlign: BorderSide
                                                        .strokeAlignOutside,
                                                  ),
                                                )
                                              : BoxDecoration(
                                                  color: StatusColors.amber100
                                                      .withValues(alpha: 0.7),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        AssistjeTokens
                                                            .radiusFull,
                                                      ),
                                                ),
                                          child: Row(
                                            key: ValueKey(
                                              'hof-badge-${player.playerId}-${badge.key}',
                                            ),
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              TitleIcon(
                                                titleKey: badge.key,
                                                emoji: badge.icon,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  badge.label,
                                                  style: badgeText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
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
