import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../stats/presentation/widgets/stats_ui.dart';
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

  /// De tekening in de kop in de nieuwe stijl; zonder blijft [icon] staan.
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
                  if (glyph != null && AssistjeDesign.isNextOf(context))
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
  });

  /// Zoveel plekken staan er ingeklapt; de rest achter "Alle N tonen".
  static const previewCount = 3;

  final String title;
  final IconData icon;

  /// De tekening in de kop (nieuwe stijl).
  final GlyphName? glyph;
  final List<HofLeader> rows;
  final int Function(HofLeader row) valueOf;
  final String? Function(HofLeader row)? subvalueOf;
  final String unit;
  final OpenPlayer onOpenPlayer;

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

  @override
  Widget build(BuildContext context) {
    if (AssistjeDesign.isNextOf(context)) return _buildNext(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final rows = widget.rows;
    final collapsible = rows.length > HofPodium.previewCount;
    final visible = collapsible && !_expanded
        ? rows.take(HofPodium.previewCount).toList()
        : rows;
    return HofCard(
      title: widget.title,
      icon: widget.icon,
      iconColor: StatusColors.amber500,
      child: rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(
                l10n.hallOfFameLeaderboardEmpty,
                style: TextStyle(fontSize: 14, color: t.muted),
              ),
            )
          : Padding(
              padding: EdgeInsets.only(bottom: collapsible ? 0 : 8),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    for (var i = 0; i < visible.length; i++)
                      _PodiumRow(
                        key: ValueKey('hof-leader-${visible[i].playerId}'),
                        rank: i + 1,
                        row: visible[i],
                        value: widget.valueOf(visible[i]),
                        unit: widget.unit,
                        subvalue: widget.subvalueOf?.call(visible[i]),
                        onTap: () => widget.onOpenPlayer(visible[i].playerId),
                      ),
                    if (collapsible)
                      _ExpandToggle(
                        key: ValueKey('$_keyBase-toggle'),
                        expanded: _expanded,
                        label: _expanded
                            ? l10n.hallOfFameShowLess
                            : l10n.hallOfFameShowAll(rows.length),
                        onTap: () {
                          unawaited(Haptics.selection());
                          setState(() => _expanded = !_expanded);
                        },
                      ),
                  ],
                ),
              ),
            ),
    );
  }

  /// Nieuwe stijl (`Podium` in `HallOfFame.tsx`): de top 3 op sokkels
  /// (2 · 1 · 3), de plekken vanaf 4 achter een uitklapknop.
  Widget _buildNext(BuildContext context) {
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
                                Divider(height: 1, color: t.lineSoft),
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
                  if (_expanded) Divider(height: 1, color: t.lineSoft),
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
          boxShadow: hero ? design.hardShadow : null,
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
  });

  final int rank;
  final HofLeader row;
  final int value;
  final String? subvalue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (AssistjeDesign.isNextOf(context)) return _buildNext(context, t);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              child: Text(
                '$rank',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: t.muted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            AppAvatar(name: row.name, imageUrl: row.avatarUrl, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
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
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: t.inkSoft,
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
}

extension on _RestRow {
  /// Nieuwe stijl: de plek in de smalle letter, avatar met inkrandje, de
  /// naam en de waarde zoals op het podium (smal en vet, eenheid klein).
  Widget _buildNext(BuildContext context, AssistjeTokens t) {
    final dark = AssistjeDesign.of(context).dark;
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
    if (AssistjeDesign.isNextOf(context)) {
      // Nieuwe stijl: een witte stickerknop in het midden, met een pijltje
      // dat meedraait.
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
                child: Icon(
                  PhosphorIconsBold.caretDown,
                  size: 13,
                  color: t.ink,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          // ≥ 44 pt tikvlak.
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: t.primary,
                ),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 220),
                child: Icon(
                  PhosphorIconsBold.caretDown,
                  size: 13,
                  color: t.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PodiumRow extends StatelessWidget {
  const _PodiumRow({
    super.key,
    required this.rank,
    required this.row,
    required this.value,
    required this.unit,
    required this.onTap,
    this.subvalue,
  });

  final int rank;
  final HofLeader row;
  final int value;
  final String unit;
  final String? subvalue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final medal = podiumMedal(rank);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                medal ?? '$rank',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: medal != null ? 17 : 13,
                  fontWeight: FontWeight.w700,
                  color: t.muted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            AppAvatar(name: row.name, imageUrl: row.avatarUrl, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: rank == 1 ? FontWeight.w700 : FontWeight.w500,
                  color: t.ink,
                ),
              ),
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$value',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: t.ink,
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: TextStyle(fontSize: 12, color: t.muted),
                  ),
                  if (subvalue != null)
                    TextSpan(
                      text: ' $subvalue',
                      style: TextStyle(fontSize: 12, color: t.muted),
                    ),
                ],
              ),
            ),
          ],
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

  /// De tekening in de kop (nieuwe stijl).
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

  /// CSS `grayscale(1)`: luminantie-gewogen grijs.
  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final holder = title.holder;
    final held = holder != null || title.isShared;
    final next = AssistjeDesign.isNextOf(context);

    // Zonder de drempel leest "Nog niemand" als een fout; met drempel lees
    // je dat er nog te weinig gespeeld is.
    final caption = title.caption;
    final String sub;
    if (held) {
      final amount = [?title.value, ?caption].join(' ');
      // Nieuwe stijl: rechts alleen het fotootje, dus de naam hier.
      sub = next && holder != null && !title.isShared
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

    Widget emoji = Text(
      title.icon,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 24),
    );
    if (next) {
      // `TitleIcon` in een vaste kolom van 32, stil zolang niemand hem heeft.
      emoji = SizedBox(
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
    } else if (!held) {
      emoji = Opacity(
        opacity: 0.3,
        child: ColorFiltered(colorFilter: _grayscale, child: emoji),
      );
    }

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
    } else if (holder != null && next) {
      // Nieuwe stijl: alleen het fotootje; de voornaam staat al in de
      // regel onder de titel.
      trailing = AppAvatar(
        name: holder.name,
        imageUrl: holder.avatarUrl,
        size: 36,
        ring: AssistjeDesign.of(context).dark ? null : AssistjeDesign.ink,
        ringWidth: 1.5,
      );
    } else if (holder != null) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppAvatar(name: holder.name, imageUrl: holder.avatarUrl, size: 32),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              holder.name.split(' ').first,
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
    final next = AssistjeDesign.isNextOf(context);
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
                          child: next
                              ? Center(
                                  child: TitleIcon(
                                    titleKey: winner.titleKey,
                                    emoji: winner.icon,
                                    size: 18,
                                  ),
                                )
                              : Text(
                                  winner.icon,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 20),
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
    final next = AssistjeDesign.isNextOf(context);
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
                                          // Nieuwe stijl: een gele sticker
                                          // met inkrand (de huisstijl).
                                          decoration:
                                              next &&
                                                  !AssistjeDesign.of(
                                                    context,
                                                  ).dark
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
                                          child: next
                                              ? Row(
                                                  key: ValueKey(
                                                    'hof-badge-${player.playerId}-${badge.key}',
                                                  ),
                                                  mainAxisSize:
                                                      MainAxisSize.min,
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
                                                )
                                              : Text(
                                                  '${badge.icon} ${badge.label}'
                                                      .trim(),
                                                  style: badgeText,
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
