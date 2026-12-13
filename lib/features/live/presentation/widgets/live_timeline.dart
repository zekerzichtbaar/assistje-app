import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/live_feed.dart';
import '../../data/models/live_models.dart';
import 'live_moment_icon.dart';
import 'live_ui.dart';

/// De tijdlijn.
///
/// Licht (bord Wedstrijd): een kop "Tijdlijn" en elk moment als eigen
/// sticker onder elkaar: minuut, icoon, wie en wat, de duimpjes rechts. Een
/// tegendoelpunt (en een eigen doelpunt) is roze, nooit rood. Zonder
/// momenten praat Daan.
///
/// Donker (Forza-stijl, zoals de PWA): middenkolom met het icoon, aan de
/// kant van wie het punt krijgt de inhoud, aan de andere kant de minuut.
/// Thuis links, uit rechts. Duimpjes onder de regel, aan dezelfde kant.
///
/// Geen losse smiley en prullenbak naast de regel (die aten de ruimte van de
/// naam). De hele regel is tikbaar en opent via [onOpenPicker] de sheet over
/// die gebeurtenis (reageren, weghalen); een duimpje eronder telt direct.
class LiveTimeline extends StatelessWidget {
  const LiveTimeline({
    super.key,
    required this.match,
    required this.feed,
    required this.onToggleReaction,
    required this.onOpenPicker,
    this.sportVariant,
    this.opponentName,
  });

  final LiveMatch match;
  final List<LiveFeedItem> feed;
  final void Function(String itemKey, String emoji) onToggleReaction;
  final ValueChanged<LiveFeedItem> onOpenPicker;

  /// `sport.field_variant`: de bal bij een doelpunt.
  final String? sportVariant;

  /// De tegenstander, onder een tegendoelpunt ("De Buren · 1–1").
  final String? opponentName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) return _light(context);
    if (feed.isEmpty) {
      return Padding(
        key: const ValueKey('live-timeline-empty'),
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          l10n.liveTimelineEmpty,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: t.muted),
        ),
      );
    }
    // Tikbare regels krijgen 2 pt extra vlak boven en onder (tikvlak 44 pt);
    // de tussenruimte krimpt even hard mee, zodat de inhoud niet verschuift.
    final tappable = match.canReact || match.canManage;
    return AppCard(
      key: const ValueKey('live-timeline'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      child: Column(
        children: [
          for (var i = 0; i < feed.length; i++) ...[
            if (i > 0) SizedBox(height: tappable ? 12 : 16),
            _row(context, feed[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, LiveFeedItem item) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final left = item.ours == match.event.weAreHome;
    final minute = Text(
      "${item.minute}'",
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: t.muted,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final content = _content(context, item, left ? TextAlign.right : null);
    final reactions = match.reactions[item.itemKey] ?? const [];

    Widget side(bool isContent) => isContent
        ? content
        : Align(
            alignment: left ? Alignment.centerLeft : Alignment.centerRight,
            child: minute,
          );

    Widget line = Row(
      children: [
        Expanded(child: side(left)),
        SizedBox(width: 52, child: Center(child: _node(context, item))),
        Expanded(child: side(!left)),
      ],
    );
    if (match.canReact || match.canManage) {
      line = Semantics(
        button: true,
        label: l10n.liveItemReact(liveFeedLabel(l10n, item)),
        child: _PressableRow(
          key: ValueKey('live-row-${item.itemKey}'),
          onTap: () => onOpenPicker(item),
          child: line,
        ),
      );
    }

    return Column(
      key: ValueKey('live-item-${item.itemKey}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line,
        if (reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Expanded(
                  child: left
                      ? _ReactionRow(
                          itemKey: item.itemKey,
                          reactions: reactions,
                          enabled: match.canReact,
                          alignEnd: true,
                          onToggle: (e) => onToggleReaction(item.itemKey, e),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 52),
                Expanded(
                  child: left
                      ? const SizedBox.shrink()
                      : _ReactionRow(
                          itemKey: item.itemKey,
                          reactions: reactions,
                          enabled: match.canReact,
                          alignEnd: false,
                          onToggle: (e) => onToggleReaction(item.itemKey, e),
                        ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _light(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final heading = Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 14),
      child: Semantics(
        header: true,
        child: Text(
          l10n.liveTimelineTitle,
          style: DesignType.wide(fontSize: 22, color: AssistjeDesign.ink),
        ),
      ),
    );
    if (feed.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading,
          EmptyState(
            key: const ValueKey('live-timeline-empty'),
            icon: PhosphorIconsDuotone.listBullets,
            title: l10n.liveTimelineEmpty,
          ),
        ],
      );
    }
    final tappable = match.canReact || match.canManage;
    return Column(
      key: const ValueKey('live-timeline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        for (var i = 0; i < feed.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _LightRow(
            item: feed[i],
            match: match,
            sportVariant: sportVariant,
            opponentName: opponentName,
            onOpen: tappable ? () => onOpenPicker(feed[i]) : null,
            onToggleReaction: (emoji) =>
                onToggleReaction(feed[i].itemKey, emoji),
          ),
        ],
      ],
    );
  }

  Widget _node(BuildContext context, LiveFeedItem item) =>
      liveFeedNode(context, item, sportVariant: sportVariant);

  Widget _content(BuildContext context, LiveFeedItem item, TextAlign? align) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final end = align == TextAlign.right;
    final cross = end ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    Text line(String text, TextStyle style, {Key? key}) => Text(
      text,
      key: key,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: style,
    );
    final strong = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: t.ink,
    );
    // w500: dunne 11-pt-tekst is in muted anders te zwak leesbaar.
    final small = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: t.muted,
    );
    final dark = Theme.of(context).brightness == Brightness.dark;

    switch (item.kind) {
      case LiveFeedKind.goal:
        final goal = item.goal!;
        final name = goal.scorer ?? l10n.liveOpponentGoal;
        final details = [
          if (goal.penalty) l10n.livePenalty,
          if (goal.assist != null) l10n.liveAssistjeBy(goal.assist!),
        ].join(' · ');
        return Column(
          crossAxisAlignment: cross,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.score != null) ...[
                  Text(
                    item.score!,
                    style: strong.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(child: line(name, strong)),
                if (goal.isOwnGoal) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    // Licht: de "afwezig"-sticker (lichtrood met inkrand,
                    // rode letters).
                    decoration: !AssistjeDesign.of(context).dark
                        ? BoxDecoration(
                            color: AssistjeDesign.chosenAbsent,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: AssistjeDesign.ink,
                              width: 1.5,
                              strokeAlign: BorderSide.strokeAlignOutside,
                            ),
                          )
                        : BoxDecoration(
                            color: StatusColors.red100,
                            borderRadius: BorderRadius.circular(4),
                          ),
                    child: Text(
                      l10n.liveOwnGoalBadge.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: StatusColors.red700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (details.isNotEmpty) line(details, small),
          ],
        );
      case LiveFeedKind.sub:
        final sub = item.sub!;
        return Column(
          crossAxisAlignment: cross,
          children: [
            // -700 in licht / -400 in donker: ≥ 4.5:1 op het vlak.
            line(
              sub.on ?? '',
              strong.copyWith(
                fontSize: 14,
                color: dark ? StatusColors.emerald400 : StatusColors.emerald700,
              ),
            ),
            line(
              sub.off ?? '',
              small.copyWith(
                color: dark ? StatusColors.red400 : StatusColors.red700,
              ),
            ),
          ],
        );
      case LiveFeedKind.card:
        final card = item.card!;
        return Column(
          crossAxisAlignment: cross,
          children: [
            line(
              card.player ?? '',
              strong.copyWith(fontWeight: FontWeight.w500),
            ),
            line(match.cardLabel(card.type), small),
          ],
        );
      case LiveFeedKind.moment:
        final moment = item.moment!;
        final label = moment.label.isEmpty ? moment.type : moment.label;
        // Met een naam staat die bovenaan en het soort moment eronder (zoals
        // de scorer boven de voorzet); zonder naam is het soort de regel.
        final player = moment.player;
        if (player == null || player.isEmpty) {
          return line(
            label,
            strong.copyWith(fontWeight: FontWeight.w500, color: t.inkSoft),
          );
        }
        return Column(
          crossAxisAlignment: cross,
          children: [
            line(player, strong.copyWith(fontWeight: FontWeight.w500)),
            line(label, small.copyWith(color: t.inkSoft)),
          ],
        );
    }
  }
}

/// Het rondje in de middenkolom van een regel; ook de kop van de sheet over
/// die regel, zodat de sheet dezelfde gebeurtenis toont.
Widget liveFeedNode(
  BuildContext context,
  LiveFeedItem item, {
  String? sportVariant,
}) {
  final t = AssistjeTokens.of(context);
  Widget circle(Widget child, {Color? border, Color? fill}) => Container(
    width: 36,
    height: 36,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: fill ?? t.surface,
      border: Border.all(color: border ?? t.line, width: 2),
    ),
    child: child,
  );

  switch (item.kind) {
    case LiveFeedKind.goal:
      final goal = item.goal!;
      if (goal.isOwnGoal) {
        if (!AssistjeDesign.of(context).dark) {
          // Licht: het rondje als "afwezig"-sticker.
          return circle(
            const AppIcon(
              PhosphorIconsDuotone.target,
              color: AssistjeDesign.dangerText,
            ),
            border: AssistjeDesign.ink,
            fill: AssistjeDesign.chosenAbsent,
          );
        }
        return circle(
          const AppIcon(
            PhosphorIconsDuotone.target,
            color: StatusColors.red600,
          ),
          border: StatusColors.red100,
          fill: StatusColors.red50,
        );
      }
      if (goal.isOurs && goal.scorerAvatar != null) {
        return AppAvatar(
          name: goal.scorer ?? '',
          imageUrl: goal.scorerAvatar,
          size: 36,
        );
      }
      return circle(Glyph(sportGlyph(sportVariant) ?? GlyphName.football));
    case LiveFeedKind.sub:
      return circle(
        const Icon(
          PhosphorIconsBold.arrowsLeftRight,
          size: 16,
          color: StatusColors.emerald600,
        ),
      );
    case LiveFeedKind.card:
      return circle(
        Container(
          key: ValueKey('live-card-${item.card!.type}'),
          width: 12,
          height: 16,
          decoration: BoxDecoration(
            color: liveCardColor(item.card!.type),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      );
    case LiveFeedKind.moment:
      // Grijs en zonder portret: verloop van de wedstrijd, geen prestatie.
      return circle(LiveMomentIcon(type: item.moment!.type, color: t.muted));
  }
}

/// Eén moment op de lichte tijdlijn (`.stk` + `.row` op het bord
/// Wedstrijd): minuut in cond 22, icoon van 30, wie in Archivo Black 16 en
/// wat erbij in 13, de duimpjes rechts. Tikbaar (sheet over het moment) =
/// schaduw en indrukken; wie niet kan reageren of bijhouden ziet een rand
/// zonder schaduw.
class _LightRow extends StatefulWidget {
  const _LightRow({
    required this.item,
    required this.match,
    required this.onOpen,
    required this.onToggleReaction,
    this.sportVariant,
    this.opponentName,
  });

  final LiveFeedItem item;
  final LiveMatch match;
  final VoidCallback? onOpen;
  final ValueChanged<String> onToggleReaction;
  final String? sportVariant;
  final String? opponentName;

  @override
  State<_LightRow> createState() => _LightRowState();
}

class _LightRowState extends State<_LightRow> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final item = widget.item;
    final onOpen = widget.onOpen;
    final goal = item.goal;
    // Een punt voor de tegenstander (ook een eigen doelpunt) is roze.
    final against = goal != null && !goal.isOurs;
    final reactions = widget.match.reactions[item.itemKey] ?? const [];
    final (title, subtitle) = _texts(l10n, item);

    Widget body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 38),
            child: Text(
              "${item.minute}'",
              style: DesignType.cond(
                fontSize: 22,
                color: AssistjeDesign.ink,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox.square(dimension: 30, child: Center(child: _icon(t, item))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesignType.wide(
                          fontSize: 16,
                          color: AssistjeDesign.ink,
                          height: 1.25,
                        ),
                      ),
                    ),
                    if (goal != null && goal.isOwnGoal) ...[
                      const SizedBox(width: 6),
                      _OwnGoalTag(label: l10n.liveOwnGoalBadge),
                    ],
                  ],
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, height: 1.3, color: t.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onOpen != null) {
      body = Semantics(
        button: true,
        label: l10n.liveItemReact(liveFeedLabel(l10n, item)),
        child: GestureDetector(
          key: ValueKey('live-row-${item.itemKey}'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          onTap: onOpen,
          child: body,
        ),
      );
    }

    final pressed = _pressed && onOpen != null;
    final offset = design.pressedOffset(StickerLift.card);
    return AnimatedContainer(
      key: ValueKey('live-item-${item.itemKey}'),
      duration: const Duration(milliseconds: 90),
      // Ingedrukt schuift de sticker in zijn schaduw.
      transform: pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: against ? AssistjeDesign.chosenAbsent : t.surface,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: onOpen != null && !pressed
            ? design.shadow(StickerLift.card)
            : const [],
      ),
      child: Row(
        children: [
          Expanded(child: body),
          // Naast de regel, niet erin: een duimpje doet alleen zichzelf.
          if (reactions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 124),
                child: _LightReactions(
                  itemKey: item.itemKey,
                  reactions: reactions,
                  enabled: widget.match.canReact,
                  onToggle: widget.onToggleReaction,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Wie en wat: de vette regel en de regel eronder (of `null`).
  (String, String?) _texts(AppLocalizations l10n, LiveFeedItem item) {
    String? joined(List<String?> parts) {
      final shown = [
        for (final p in parts)
          if (p != null && p.isNotEmpty) p,
      ];
      return shown.isEmpty ? null : shown.join(' · ');
    }

    // De stand zoals op het bord: `1–2`.
    final score = item.score?.replaceAll(' - ', '–');
    switch (item.kind) {
      case LiveFeedKind.goal:
        final goal = item.goal!;
        if (goal.isOurs) {
          return (
            goal.scorer ?? l10n.liveMomentUs,
            joined([
              if (goal.penalty) l10n.livePenalty,
              if (goal.assist != null) l10n.liveAssistjeBy(goal.assist!),
              score,
            ]),
          );
        }
        if (goal.isOwnGoal && goal.scorer != null) {
          return (goal.scorer!, score);
        }
        return (
          l10n.liveOpponentGoal,
          joined([
            widget.opponentName,
            if (goal.penalty) l10n.livePenalty,
            score,
          ]),
        );
      case LiveFeedKind.sub:
        final sub = item.sub!;
        final on = sub.on ?? '';
        final off = sub.off ?? '';
        return (
          on.isNotEmpty && off.isNotEmpty
              ? l10n.liveItemSubFor(on, off)
              : (on.isNotEmpty ? on : off),
          null,
        );
      case LiveFeedKind.card:
        final card = item.card!;
        final label = widget.match.cardLabel(card.type);
        final player = card.player;
        return player == null || player.isEmpty
            ? (label, null)
            : (player, label);
      case LiveFeedKind.moment:
        final moment = item.moment!;
        final label = moment.label.isEmpty ? moment.type : moment.label;
        final player = moment.player;
        return player == null || player.isEmpty
            ? (label, null)
            : (player, label);
    }
  }

  /// Het icoon van 30 (bord: de bal, het kaartje een tikje scheef).
  Widget _icon(AssistjeTokens t, LiveFeedItem item) {
    switch (item.kind) {
      case LiveFeedKind.goal:
        return Glyph(
          sportGlyph(widget.sportVariant) ?? GlyphName.football,
          size: 30,
        );
      case LiveFeedKind.sub:
        return const Icon(
          PhosphorIconsBold.arrowsLeftRight,
          size: 22,
          color: AssistjeDesign.ink,
        );
      case LiveFeedKind.card:
        return Transform.rotate(
          angle: -8 * math.pi / 180,
          child: Container(
            key: ValueKey('live-card-${item.card!.type}'),
            width: 13,
            height: 19,
            decoration: BoxDecoration(
              color: liveCardColor(item.card!.type),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
          ),
        );
      case LiveFeedKind.moment:
        return LiveMomentIcon(
          type: item.moment!.type,
          color: t.inkSoft,
          size: 24,
        );
    }
  }
}

/// "e.d." achter de naam bij een eigen doelpunt: wit labeltje met inkrand
/// op de roze regel.
class _OwnGoalTag extends StatelessWidget {
  const _OwnGoalTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: Text(
      label.toUpperCase(),
      style: DesignType.cond(
        fontSize: 11,
        color: AssistjeDesign.ink,
        letterSpacing: 0.66,
      ),
    ),
  );
}

/// De duimpjes rechts op een lichte regel (`.thumb`): pilletje met
/// inkrand, cond 13; je eigen reactie zon-geel met schaduw 2. Tikvlak
/// minstens 44×44 rond het pilletje.
class _LightReactions extends StatelessWidget {
  const _LightReactions({
    required this.itemKey,
    required this.reactions,
    required this.enabled,
    required this.onToggle,
  });

  final String itemKey;
  final List<LiveReaction> reactions;
  final bool enabled;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 2,
      children: [
        for (final r in reactions)
          GestureDetector(
            key: ValueKey('live-reaction-$itemKey-${r.emoji}'),
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? () => onToggle(r.emoji) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 1, 8, 1),
                  decoration: BoxDecoration(
                    color: r.mine ? AssistjeDesign.sun : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
                    boxShadow: r.mine
                        ? design.shadow(StickerLift.dot)
                        : const [],
                  ),
                  child: Text(
                    '${r.emoji} ${r.count}',
                    style: DesignType.cond(
                      fontSize: 13,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// De duimpjes die er al staan; aantikken zet je eigen stem op die emoji.
class _ReactionRow extends StatelessWidget {
  const _ReactionRow({
    required this.itemKey,
    required this.reactions,
    required this.enabled,
    required this.alignEnd,
    required this.onToggle,
  });

  final String itemKey;
  final List<LiveReaction> reactions;
  final bool enabled;
  final bool alignEnd;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return Wrap(
      alignment: alignEnd ? WrapAlignment.end : WrapAlignment.start,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final r in reactions)
          GestureDetector(
            key: ValueKey('live-reaction-$itemKey-${r.emoji}'),
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? () => onToggle(r.emoji) : null,
            // Tikvlak minstens 44×44 pt rond het compacte chipje.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    // Je eigen reactie: getint vlak + vette tekst; geen rand
                    // (die overstemt het contrast van de tekst).
                    color: r.mine
                        ? t.primary.withValues(alpha: 0.18)
                        : t.raised,
                    borderRadius: BorderRadius.circular(
                      AssistjeTokens.radiusFull,
                    ),
                  ),
                  child: Text(
                    '${r.emoji} ${r.count}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: r.mine ? FontWeight.w700 : FontWeight.w500,
                      color: r.mine ? t.ink : t.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Waar gaat de regel over? De kop van de sheet ("12' Bram Visser"), zodat
/// die niet los van zijn gebeurtenis staat (`feedLabel` in de PWA).
String liveFeedLabel(AppLocalizations l10n, LiveFeedItem item) {
  final minute = "${item.minute}'";
  switch (item.kind) {
    case LiveFeedKind.goal:
      return '$minute ${item.goal!.scorer ?? l10n.liveOpponentGoal}';
    case LiveFeedKind.sub:
      final sub = item.sub!;
      return '$minute ${l10n.liveItemSubFor(sub.on ?? '', sub.off ?? '')}';
    case LiveFeedKind.card:
      return '$minute ${item.card!.player ?? ''}';
    case LiveFeedKind.moment:
      final moment = item.moment!;
      final label = moment.label.isEmpty ? moment.type : moment.label;
      final player = moment.player;
      return player == null || player.isEmpty
          ? '$minute $label'
          : '$minute $label: $player';
  }
}

/// Een tikbare tijdlijnregel (`ROW_TAP`): alleen een lichte vlek bij het
/// indrukken. De duimpjes eronder vangen hun eigen tik.
class _PressableRow extends StatefulWidget {
  const _PressableRow({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PressableRow> createState() => _PressableRowState();
}

class _PressableRowState extends State<_PressableRow> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        // `-mx-1 px-1 rounded-xl`; 4 pt boven en onder geeft met het
        // rondje van 36 pt een tikvlak van 44 pt.
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          color: _pressed ? t.raised : t.raised.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
        ),
        child: widget.child,
      ),
    );
  }
}

/// Wat er in de sheet over een regel gekozen is: een emoji, of weghalen.
typedef LiveItemChoice = ({String? emoji, bool delete});

/// De sheet over één gebeurtenis (`ReactionPickerSheet`):
/// de gebeurtenis als kop met het icoon uit de tijdlijn, de emoji om te
/// reageren in één rij en — alleen voor wie de wedstrijd bijhoudt —
/// "Verwijderen". Een gekozen emoji krijgt de stickerstijl van het gekozen
/// antwoord in de agenda: lichte tint, inkrand, harde schaduw.
class LiveItemSheet extends StatelessWidget {
  const LiveItemSheet({
    super.key,
    required this.label,
    required this.icon,
    required this.emoji,
    required this.mine,
    required this.canReact,
    required this.canDelete,
  });

  final String label;
  final Widget icon;
  final List<String> emoji;

  /// De emoji die je al gaf onder deze regel.
  final String? mine;
  final bool canReact;
  final bool canDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return Column(
      key: const ValueKey('live-item-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            icon,
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                key: const ValueKey('live-item-sheet-title'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: t.ink,
                ),
              ),
            ),
          ],
        ),
        if (canReact) ...[
          const SizedBox(height: 20),
          // Eén rij, wat de set ook groot is: de emoji krimpen samen.
          Row(
            children: [
              for (var i = 0; i < emoji.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _EmojiSticker(emoji: emoji[i], mine: emoji[i] == mine),
                ),
              ],
            ],
          ),
        ],
        if (canDelete) ...[
          const SizedBox(height: 20),
          LiveButton(
            key: const ValueKey('live-item-delete'),
            label: l10n.liveItemDelete,
            icon: const Icon(PhosphorIconsBold.trash, size: 16),
            background: StatusColors.red600,
            foreground: Colors.white,
            tone: LiveTone.danger,
            expand: true,
            onPressed: () => Navigator.of(
              context,
            ).pop<LiveItemChoice>((emoji: null, delete: true)),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

class _EmojiSticker extends StatelessWidget {
  const _EmojiSticker({required this.emoji, required this.mine});

  final String emoji;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final Color border;
    final Color fill;
    if (!mine) {
      border = Colors.transparent;
      fill = t.raised;
    } else if (design.dark) {
      border = t.primary;
      fill = Color.alphaBlend(t.primary.withValues(alpha: 0.2), t.surface);
    } else {
      border = AssistjeDesign.ink;
      fill = Color.alphaBlend(t.primary.withValues(alpha: 0.15), t.surface);
    }
    void pick() => Navigator.of(
      context,
    ).pop<LiveItemChoice>((emoji: emoji, delete: false));
    return Semantics(
      container: true,
      button: true,
      selected: mine,
      label: l10n.liveReactWith(emoji),
      onTap: pick,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('live-emoji-$emoji'),
        behavior: HitTestBehavior.opaque,
        onTap: pick,
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(design.buttonCorner),
              border: Border.all(color: border, width: 2),
              boxShadow: mine ? design.shadow(StickerLift.dot) : const [],
            ),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Text(emoji, style: const TextStyle(fontSize: 26)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
