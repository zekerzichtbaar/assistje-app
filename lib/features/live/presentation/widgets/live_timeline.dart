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

/// De tijdlijn (Forza-stijl, zoals de PWA): middenkolom met het icoon, aan
/// de kant van wie het punt krijgt de inhoud, aan de andere kant de minuut.
/// Thuis links, uit rechts. Duimpjes onder de regel, aan dezelfde kant.
///
/// Nieuwe stijl: geen losse smiley en prullenbak naast de regel (die aten de
/// ruimte van de naam). De hele regel is tikbaar en opent via [onOpenPicker]
/// de sheet over die gebeurtenis; een duimpje eronder telt direct.
class LiveTimeline extends StatelessWidget {
  const LiveTimeline({
    super.key,
    required this.match,
    required this.feed,
    required this.onToggleReaction,
    required this.onOpenPicker,
    required this.onDelete,
    this.sportVariant,
  });

  final LiveMatch match;
  final List<LiveFeedItem> feed;
  final void Function(String itemKey, String emoji) onToggleReaction;
  final ValueChanged<LiveFeedItem> onOpenPicker;
  final ValueChanged<LiveFeedItem> onDelete;

  /// `sport.field_variant`: de bal bij een doelpunt (nieuwe stijl).
  final String? sportVariant;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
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
    return AppCard(
      key: const ValueKey('live-timeline'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      child: Column(
        children: [
          for (var i = 0; i < feed.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            _row(context, feed[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, LiveFeedItem item) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final next = AssistjeDesign.isNextOf(context);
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
    final actions = <Widget>[
      if (match.canReact && !next)
        _IconAction(
          key: ValueKey('live-react-${item.itemKey}'),
          icon: PhosphorIconsDuotone.smiley,
          label: l10n.liveReact,
          onTap: () => onOpenPicker(item),
        ),
      if (match.canManage && !next)
        _IconAction(
          key: ValueKey('live-delete-${item.itemKey}'),
          icon: PhosphorIconsBold.trash,
          label: l10n.liveDeleteItem,
          onTap: () => onDelete(item),
        ),
    ];
    final content = _content(context, item, left ? TextAlign.right : null);
    final reactions = match.reactions[item.itemKey] ?? const [];

    Widget side(bool isContent) {
      if (!isContent) {
        return Align(
          alignment: left ? Alignment.centerLeft : Alignment.centerRight,
          child: minute,
        );
      }
      final ordered = left ? actions.reversed.toList() : actions;
      final children = [
        content,
        // De acties blijven bij elkaar en schuiven samen mee.
        if (ordered.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < ordered.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                ordered[i],
              ],
            ],
          ),
      ];
      // Wrap: past het niet naast elkaar, dan zakken de actieknoppen onder
      // de inhoud in plaats van de naam weg te drukken.
      return Wrap(
        alignment: left ? WrapAlignment.end : WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: children,
      );
    }

    Widget line = Row(
      children: [
        Expanded(child: side(left)),
        SizedBox(width: 52, child: Center(child: _node(context, item))),
        Expanded(child: side(!left)),
      ],
    );
    if (next && (match.canReact || match.canManage)) {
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
          if (goal.assist != null)
            AssistjeDesign.isNextOf(context)
                ? l10n.liveAssistjeBy(goal.assist!)
                : l10n.liveAssistBy(goal.assist!),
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
                    // Nieuwe stijl: de "afwezig"-sticker (lichtrood met
                    // inkrand, rode letters).
                    decoration:
                        AssistjeDesign.isNextOf(context) &&
                            !AssistjeDesign.of(context).dark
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
        if (AssistjeDesign.isNextOf(context) &&
            !AssistjeDesign.of(context).dark) {
          // Nieuwe stijl: het rondje als "afwezig"-sticker.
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
      if (AssistjeDesign.isNextOf(context)) {
        return circle(Glyph(sportGlyph(sportVariant) ?? GlyphName.football));
      }
      return circle(AppIcon(PhosphorIconsDuotone.target, color: t.ink));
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

class _IconAction extends StatelessWidget {
  const _IconAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Klein icoon, tikvlak 44×44 pt.
        child: SizedBox.square(
          dimension: 44,
          child: Center(child: Icon(icon, size: 16, color: t.muted)),
        ),
      ),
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

/// De emoji-kiezer (sheet) voor een nieuwe reactie; geeft de gekozen emoji.
class LiveEmojiPicker extends StatelessWidget {
  const LiveEmojiPicker({super.key, required this.emoji, this.mine});

  final List<String> emoji;

  /// De emoji die je al gaf (gemarkeerd).
  final String? mine;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in emoji)
            GestureDetector(
              key: ValueKey('live-emoji-$e'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(e),
              child: Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: e == mine
                      ? t.primary.withValues(alpha: 0.12)
                      : t.raised,
                  shape: BoxShape.circle,
                ),
                child: Text(e, style: const TextStyle(fontSize: 26)),
              ),
            ),
        ],
      ),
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
        // `-mx-1 px-1 py-0.5 rounded-xl`.
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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

/// De sheet over één gebeurtenis (`ReactionPickerSheet` in de nieuwe stijl):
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
    return Semantics(
      button: true,
      selected: mine,
      label: l10n.liveReactWith(emoji),
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('live-emoji-$emoji'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(
          context,
        ).pop<LiveItemChoice>((emoji: emoji, delete: false)),
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
              border: Border.all(color: border, width: 2),
              boxShadow: mine ? design.hardShadow : const [],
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
