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
/// Bord wedstrijd: een kop "Tijdlijn" en elk moment als eigen sticker onder
/// elkaar: minuut, icoon, wie en wat, de duimpjes rechts. Een tegendoelpunt (en
/// een eigen doelpunt) is roze, nooit rood. Zonder momenten praat Daan.
///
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
    this.sport = '',
  });

  final LiveMatch match;
  final List<LiveFeedItem> feed;
  final void Function(String itemKey, String emoji) onToggleReaction;
  final ValueChanged<LiveFeedItem> onOpenPicker;

  /// `sport.field_variant`: de bal bij een doelpunt.
  final String? sportVariant;

  /// De tegenstander, onder een tegendoelpunt ("De Buren · 1–1").
  final String? opponentName;

  /// The sport key, for the words that differ per sport.
  final String sport;

  @override
  Widget build(BuildContext context) {
    return _light(context);
  }

  Widget _light(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final heading = SectionLabel(l10n.liveTimelineTitle);
    if (feed.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading,
          EmptyState(
            presenter: Presenter.daanSupporter,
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
            sport: sport,
            onOpen: tappable ? () => onOpenPicker(feed[i]) : null,
            onToggleReaction: (emoji) =>
                onToggleReaction(feed[i].itemKey, emoji),
          ),
        ],
      ],
    );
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
        // Het rondje als "afwezig"-sticker.
        return circle(
          const AppIcon(
            PhosphorIconsDuotone.target,
            color: AssistjeDesign.dangerText,
          ),
          border: AssistjeDesign.ink,
          fill: AssistjeDesign.chosenAbsent,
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
    this.sport = '',
  });

  final LiveFeedItem item;
  final LiveMatch match;
  final VoidCallback? onOpen;
  final ValueChanged<String> onToggleReaction;
  final String? sportVariant;
  final String? opponentName;

  /// The sport key, for the words that differ per sport.
  final String sport;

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
    final design = AssistjeDesign.of(context);
    final item = widget.item;
    final onOpen = widget.onOpen;
    final goal = item.goal;
    // Een punt voor de tegenstander (ook een eigen doelpunt) is roze.
    final against = goal != null && !goal.isOurs;
    final t = AssistjeTokens.onFill(
      context,
      against ? AssistjeDesign.chosenAbsent : null,
    );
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
                color: t.ink,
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
                        // Two names need the room.
                        maxLines: fitLines(
                          context,
                          item.kind == LiveFeedKind.sub ? 2 : 1,
                        ),
                        overflow: TextOverflow.ellipsis,
                        style: DesignType.wide(
                          fontSize: 16,
                          color: t.ink,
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
                    maxLines: fitLines(context, 2),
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
        label: l10n.liveItemReact(
          liveFeedLabel(l10n, item, sport: widget.sport),
        ),
        child: TapArea(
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
              if (goal.penalty) l10n.livePenalty(widget.sport),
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
            if (goal.penalty) l10n.livePenalty(widget.sport),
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
        final label = liveMomentText(
          l10n,
          widget.sport,
          moment.type,
          moment.label,
        );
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
        return Icon(PhosphorIconsBold.arrowsLeftRight, size: 22, color: t.ink);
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
/// inkrand, cond 13. Gekozen is plat: je eigen reactie is zon-geel zonder
/// schaduw; een reactie die je nog kunt aantikken heeft schaduw 2. Tikvlak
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
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 2,
      children: [
        for (final r in reactions)
          Semantics(
            button: enabled,
            child: TapArea(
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
                      color: r.mine
                          ? AssistjeDesign.sun
                          : AssistjeDesign.of(context).chip,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AssistjeDesign.ink,
                        width: AssistjeDesign.stickerBorder,
                      ),
                      boxShadow: enabled && !r.mine
                          ? design.shadow(StickerLift.dot)
                          : const [],
                    ),
                    child: Text(
                      '${r.emoji} ${r.count}',
                      style: DesignType.cond(
                        fontSize: 13,
                        color: r.mine ? AssistjeDesign.ink : t.ink,
                      ),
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
String liveFeedLabel(
  AppLocalizations l10n,
  LiveFeedItem item, {
  String sport = '',
}) {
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
      final label = liveMomentText(l10n, sport, moment.type, moment.label);
      final player = moment.player;
      return player == null || player.isEmpty
          ? '$minute $label'
          : '$minute $label: $player';
  }
}

/// Een tikbare tijdlijnregel (`ROW_TAP`): alleen een lichte vlek bij het
/// indrukken. De duimpjes eronder vangen hun eigen tik.
class _PressableRow extends StatefulWidget {
  const _PressableRow({required this.onTap, required this.child});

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
    return TapArea(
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
                if (i > 0) const SizedBox(width: 4),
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
    final Color border;
    final Color fill;
    if (!mine) {
      border = Colors.transparent;
      fill = t.raised;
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
      child: TapArea(
        key: ValueKey('live-emoji-$emoji'),
        behavior: HitTestBehavior.opaque,
        onTap: pick,
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
              // Gekozen is plat: geen schaduw, wel een inkrand.
              border: Border.all(color: border, width: 2),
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
