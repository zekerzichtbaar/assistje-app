import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/lineup_models.dart';
import 'field_painters.dart';
import 'lineup_ui.dart';

/// Breedte van een spelerskaart op het veld (donker).
const double _tokenWidth = 84;

/// Hoogte van een spelerskaart: avatar (48) + naamplaatje (donker).
const double _tokenHeight = 72;

/// Licht (bord Opstelling): een tegel van 90 breed met het stickerrondje
/// ([PlayerDot], vak 58 hoog), 4 lucht en het naamplaatje.
const double _stickerTokenWidth = 90;
const double _stickerTokenHeight = 80;

/// Waar een leeg rondje van [size] staat in een lichte tegel: op het midden
/// van het spelersrondje, dat [PlayerDot.overhang] onder de bovenkant begint.
Alignment _stickerSlotAlignment(double size) {
  const center = PlayerDot.overhang + PlayerDot.size / 2;
  final room = (_stickerTokenHeight - size) / 2;
  return Alignment(0, (center - size / 2 - room) / room);
}

const double _avatarSize = 48;

/// Hoe lang je een kaart vasthoudt voordat hij meekomt (de PWA: 150 ms).
const Duration lineupDragDelay = Duration(milliseconds: 150);

/// Het veld met de posities van de huidige formatie. Elke positie is een
/// [DragTarget]; een speler erop is (voor wie mag bewerken) een
/// [LongPressDraggable].
class LineupField extends StatelessWidget {
  const LineupField({
    super.key,
    required this.painter,
    required this.slots,
    required this.assignments,
    required this.captainId,
    required this.canEdit,
    required this.selectedSlot,
    required this.picking,
    required this.onDrop,
    required this.onTapSlot,
    required this.onSelect,
    required this.onRemove,
    required this.onToggleCaptain,
    required this.onBackgroundTap,
  });

  final FieldPainter painter;
  final List<FormationSlot> slots;
  final Map<String, LineupPlayer?> assignments;
  final int? captainId;
  final bool canEdit;

  /// Aangetikte positie (toont C- en verwijderknop).
  final String? selectedSlot;

  /// Staat er een bankspeler klaar? Dan is elke positie een doel.
  final bool picking;

  final void Function(String slotCode, LineupPlayer player) onDrop;
  final ValueChanged<String> onTapSlot;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onRemove;
  final ValueChanged<int> onToggleCaptain;
  final VoidCallback onBackgroundTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      final dark = AssistjeDesign.of(context).dark;
      final tokenWidth = dark ? _tokenWidth : _stickerTokenWidth;
      final tokenHeight = dark ? _tokenHeight : _stickerTokenHeight;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onBackgroundTap,
        // Naast een speler tikken heft alleen de selectie op; voor
        // VoiceOver geen eigen (naamloos) element.
        excludeFromSemantics: true,
        child: Stack(
          children: [
            // Het gras verandert niet als je sleept of selecteert: eigen laag.
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: ValueKey('lineup-field-${painter.variant}'),
                  painter: painter,
                ),
              ),
            ),
            for (final slot in slots)
              Positioned(
                left: (slot.x / 100 * width - tokenWidth / 2).clamp(
                  0,
                  width - tokenWidth,
                ),
                top: (slot.y / 100 * height - tokenHeight / 2).clamp(
                  0,
                  height - tokenHeight,
                ),
                width: tokenWidth,
                height: tokenHeight,
                child: _Slot(
                  slot: slot,
                  player: assignments[slot.code],
                  captain:
                      captainId != null &&
                      assignments[slot.code]?.id == captainId,
                  canEdit: canEdit,
                  selected: selectedSlot == slot.code,
                  picking: picking,
                  onDrop: onDrop,
                  onTap: onTapSlot,
                  onSelect: onSelect,
                  onRemove: onRemove,
                  onToggleCaptain: onToggleCaptain,
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.slot,
    required this.player,
    required this.captain,
    required this.canEdit,
    required this.selected,
    required this.picking,
    required this.onDrop,
    required this.onTap,
    required this.onSelect,
    required this.onRemove,
    required this.onToggleCaptain,
  });

  final FormationSlot slot;
  final LineupPlayer? player;
  final bool captain;
  final bool canEdit;
  final bool selected;
  final bool picking;
  final void Function(String slotCode, LineupPlayer player) onDrop;
  final ValueChanged<String> onTap;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onRemove;
  final ValueChanged<int> onToggleCaptain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = player;
    if (!canEdit) {
      // Kijkstand: een lege plek is gewoon gras.
      return KeyedSubtree(
        key: ValueKey('lineup-slot-${slot.code}'),
        child: current == null
            ? const SizedBox.shrink()
            : _FieldToken(player: current, captain: captain),
      );
    }
    return DragTarget<LineupPlayer>(
      key: ValueKey('lineup-slot-${slot.code}'),
      onWillAcceptWithDetails: (details) => details.data.id != current?.id,
      onAcceptWithDetails: (details) => onDrop(slot.code, details.data),
      builder: (context, candidates, rejected) {
        final over = candidates.isNotEmpty;
        final Widget child;
        if (current == null) {
          child = _EmptySlot(label: slot.label, over: over, picking: picking);
        } else {
          final token = _FieldToken(
            player: current,
            captain: captain,
            selected: selected,
            over: over,
            swappable: picking,
            onToggleCaptain: selected && !picking
                ? () => onToggleCaptain(current.id)
                : null,
            onRemove: selected && !picking ? () => onRemove(slot.code) : null,
          );
          child = LongPressDraggable<LineupPlayer>(
            data: current,
            delay: lineupDragDelay,
            feedback: _DragPreview(player: current),
            childWhenDragging: Opacity(opacity: 0.3, child: token),
            child: token,
          );
        }
        return Semantics(
          label: current == null ? l10n.lineupEmptySlot(slot.label) : null,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (picking) {
                onTap(slot.code);
              } else if (current != null) {
                onSelect(slot.code);
              }
            },
            child: AnimatedScale(
              scale: over ? 1.1 : 1,
              duration: const Duration(milliseconds: 150),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Een lege plek: een licht stickerrondje met inkrand en de korte
/// positienaam uit de API in inktletters (wit doorschijnend; geel als je een
/// speler hebt opgepakt; vol wit met een dikkere rand als je er een boven
/// sleept).
class _EmptySlot extends StatelessWidget {
  const _EmptySlot({
    required this.label,
    required this.over,
    required this.picking,
  });

  final String label;
  final bool over;
  final bool picking;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _sticker();
    final Color fill;
    final double width;
    if (over) {
      fill = Colors.white;
      width = 2.5;
    } else if (picking) {
      fill = AssistjeDesign.sun;
      width = 1.5;
    } else {
      fill = Colors.white.withValues(alpha: 0.55);
      width = 1.5;
    }
    return Align(
      alignment: const Alignment(0, -0.75),
      child: Container(
        width: _avatarSize,
        height: _avatarSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          border: Border.all(color: AssistjeDesign.ink, width: width),
        ),
        child: Text(
          label,
          style: DesignType.cond(
            fontSize: 13,
            color: AssistjeDesign.ink,
            height: 1,
            letterSpacing: 0.4,
          ),
          maxLines: 1,
          overflow: TextOverflow.clip,
        ),
      ),
    );
  }

  /// Licht (bord Opstelling): een rondje van 46 met gestippelde inkrand,
  /// wit op 50 %, de positie in smalle letters van 13. Opgepakt: zon-geel;
  /// sleep je er een boven: vol wit met een doorgetrokken rand.
  Widget _sticker() {
    const size = 46.0;
    final fill = over
        ? Colors.white
        : picking
        ? AssistjeDesign.sun
        : Colors.white.withValues(alpha: 0.5);
    return Align(
      alignment: _stickerSlotAlignment(size),
      child: CustomPaint(
        key: const ValueKey('lineup-empty-slot-ring'),
        foregroundPainter: DashedCirclePainter(
          dashed: !over,
          width: over ? 2.5 : AssistjeDesign.stickerBorder,
        ),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: Text(
            label,
            style: DesignType.cond(
              fontSize: 13,
              color: AssistjeDesign.ink,
              height: 1,
              letterSpacing: 13 * 0.06,
            ),
            maxLines: 1,
            overflow: TextOverflow.clip,
          ),
        ),
      ),
    );
  }
}

/// Een inkrand om een rondje, gestippeld (streepjes 6, gaten 4, gelijk
/// verdeeld rond) of doorgetrokken. Binnen het vak getekend, zoals een
/// CSS-rand.
class DashedCirclePainter extends CustomPainter {
  const DashedCirclePainter({
    this.dashed = true,
    this.width = AssistjeDesign.stickerBorder,
    this.color = AssistjeDesign.ink,
  });

  final bool dashed;
  final double width;
  final Color color;

  static const double dash = 6;
  static const double gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2 - width / 2;
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    if (!dashed) {
      canvas.drawCircle(center, radius, paint);
      return;
    }
    final rect = Rect.fromCircle(center: center, radius: radius);
    final count = (2 * math.pi * radius / (dash + gap)).round().clamp(4, 400);
    final step = 2 * math.pi / count;
    final sweep = step * dash / (dash + gap);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, -math.pi / 2 + i * step, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(DashedCirclePainter oldDelegate) =>
      oldDelegate.dashed != dashed ||
      oldDelegate.width != width ||
      oldDelegate.color != color;
}

/// Een speler op het veld: avatar met rugnummer, C en naamplaatje.
class _FieldToken extends StatelessWidget {
  const _FieldToken({
    required this.player,
    required this.captain,
    this.selected = false,
    this.over = false,
    this.swappable = false,
    this.onToggleCaptain,
    this.onRemove,
  });

  final LineupPlayer player;
  final bool captain;
  final bool selected;
  final bool over;

  /// Er staat iemand klaar van de bank: tikken vervangt deze speler.
  final bool swappable;

  /// Gezet = de C is hier te geven/af te nemen (aangetikte kaart).
  final VoidCallback? onToggleCaptain;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final number = player.shirtNumber;
    final toggle = onToggleCaptain;
    final remove = onRemove;
    if (!AssistjeDesign.of(context).dark) {
      return _sticker(l10n, toggle: toggle, remove: remove);
    }
    // Inkt rond het rondje en een inktlabel, zoals de stickers op de
    // wedstrijdkaart.
    return Column(
      key: ValueKey('lineup-player-${player.id}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _avatarSize + 8,
          height: _avatarSize + 4,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AppAvatar(
                name: player.name,
                imageUrl: player.avatarUrl,
                size: _avatarSize,
                ring: selected ? lineupAmber : AssistjeDesign.ink,
                ringWidth: over ? 4 : 2,
              ),
              if (number != null)
                Positioned(left: 0, top: 0, child: ShirtBadge(number: number)),
              if (toggle != null)
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: _CaptainButton(
                    active: captain,
                    label: captain
                        ? l10n.lineupRemoveCaptain
                        : l10n.lineupMakeCaptain,
                    onTap: toggle,
                  ),
                )
              else if (captain)
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: Semantics(
                    label: l10n.lineupCaptain,
                    child: const _CaptainBadge(
                      key: ValueKey('lineup-captain-badge'),
                    ),
                  ),
                ),
              if (remove != null)
                Positioned(
                  right: 0,
                  top: 0,
                  child: _RoundButton(
                    key: ValueKey('lineup-remove-${player.id}'),
                    label: l10n.lineupRemoveFromField,
                    color: const Color(0xFFEF4444),
                    onTap: remove,
                    child: const Icon(
                      PhosphorIconsBold.x,
                      size: 11,
                      color: Colors.white,
                    ),
                  ),
                ),
              if (swappable)
                const Positioned(right: 0, bottom: 0, child: _SwapBadge()),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Container(
          constraints: const BoxConstraints(maxWidth: _tokenWidth),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          // Een wit stickerlabel met inkrand, zoals het statuspilletje
          // rechtsboven op het gras.
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            // Buiten het vak getekend: de rand maakt het label niet hoger
            // (anders past het niet meer in het vaste token).
            border: Border.all(
              color: AssistjeDesign.ink,
              width: 1.5,
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
          ),
          child: Text(
            player.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AssistjeDesign.ink,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }

  /// Licht (bord Opstelling): het stickerrondje met rugnummer, de C
  /// linksonder en het naamplaatje eronder. Aangetikt: een amber ring;
  /// sleep je er een boven: een dikkere inkrand.
  Widget _sticker(
    AppLocalizations l10n, {
    required VoidCallback? toggle,
    required VoidCallback? remove,
  }) {
    return Column(
      key: ValueKey('lineup-player-${player.id}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        PlayerDot(
          player: player,
          ring: selected ? lineupAmber : AssistjeDesign.ink,
          ringWidth: selected || over ? 3 : AssistjeDesign.stickerBorder,
          badges: [
            if (toggle != null)
              PlayerDot.badge(
                Alignment.bottomLeft,
                _CaptainButton(
                  active: captain,
                  label: captain
                      ? l10n.lineupRemoveCaptain
                      : l10n.lineupMakeCaptain,
                  onTap: toggle,
                ),
              )
            else if (captain)
              PlayerDot.badge(
                Alignment.bottomLeft,
                Semantics(
                  label: l10n.lineupCaptain,
                  child: const _CaptainBadge(
                    key: ValueKey('lineup-captain-badge'),
                  ),
                ),
              ),
            if (remove != null)
              PlayerDot.badge(
                Alignment.topRight,
                _RoundButton(
                  key: ValueKey('lineup-remove-${player.id}'),
                  label: l10n.lineupRemoveFromField,
                  color: const Color(0xFFEF4444),
                  onTap: remove,
                  child: const Icon(
                    PhosphorIconsBold.x,
                    size: 11,
                    color: Colors.white,
                  ),
                ),
              ),
            if (swappable)
              PlayerDot.badge(Alignment.bottomRight, const _SwapBadge()),
          ],
        ),
        const SizedBox(height: 4),
        // De naam zit al in het rondje (voorlezer).
        ExcludeSemantics(child: NamePill(player.name)),
      ],
    );
  }
}

class _CaptainBadge extends StatelessWidget {
  const _CaptainBadge({super.key});

  @override
  Widget build(BuildContext context) {
    // Licht: de C van het bord, geel met inkrand en brede letter.
    if (!AssistjeDesign.of(context).dark) {
      return Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: lineupCaptainFill,
          shape: BoxShape.circle,
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: Text(
          'C',
          style: DesignType.wide(
            fontSize: 10,
            color: AssistjeDesign.ink,
            height: 1,
          ),
        ),
      );
    }
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: lineupAmber,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white),
      ),
      child: const Text(
        'C',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Color(0xFF111827),
          height: 1,
        ),
      ),
    );
  }
}

/// De C-knop op een aangetikte kaart: vol = draagt de C, gestippeld = niet.
class _CaptainButton extends StatelessWidget {
  const _CaptainButton({
    required this.active,
    required this.label,
    required this.onTap,
  });

  final bool active;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Licht: vol = de gele C van het bord, anders wit; beide met inkrand.
    if (!AssistjeDesign.of(context).dark) {
      return _RoundButton(
        key: const ValueKey('lineup-captain-toggle'),
        label: label,
        color: active ? lineupCaptainFill : Colors.white,
        onTap: onTap,
        selected: active,
        child: Text(
          'C',
          style: DesignType.wide(
            fontSize: 10,
            color: active
                ? AssistjeDesign.ink
                : AssistjeTokens.of(context).muted,
            height: 1,
          ),
        ),
      );
    }
    return _RoundButton(
      key: const ValueKey('lineup-captain-toggle'),
      label: label,
      color: active ? lineupAmber : Colors.white,
      borderColor: active ? Colors.white : lineupAmber,
      onTap: onTap,
      selected: active,
      child: Text(
        'C',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1,
          color: active ? const Color(0xFF111827) : const Color(0xFF6B7280),
        ),
      ),
    );
  }
}

class _SwapBadge extends StatelessWidget {
  const _SwapBadge();

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: lineupAmber,
      shape: BoxShape.circle,
      border: _badgeBorder(context),
    ),
    child: const Icon(
      PhosphorIconsBold.arrowsLeftRight,
      size: 11,
      color: Color(0xFF111827),
    ),
  );
}

/// De rand van een badge op een speler: wit in donker, inkt in licht.
Border _badgeBorder(BuildContext context) => AssistjeDesign.of(context).dark
    ? Border.all(color: Colors.white)
    : Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      );

/// Klein rond knopje op een kaart, met een ruimer tikvlak.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    required this.child,
    this.borderColor,
    this.selected,
  });

  final String label;
  final Color color;
  final Color? borderColor;
  final VoidCallback onTap;
  final Widget child;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.light();
        onTap();
      },
      child: Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: borderColor == null
              ? _badgeBorder(context)
              : Border.all(color: borderColor!),
        ),
        child: child,
      ),
    ),
  );
}

/// Wat onder de vinger meekomt tijdens het slepen.
class _DragPreview extends StatelessWidget {
  const _DragPreview({required this.player});

  final LineupPlayer player;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    // Licht: het stickerrondje, opgetild (schaduw 3) met de amber ring.
    child: !AssistjeDesign.of(context).dark
        ? PlayerDot(
            player: player,
            ring: lineupAmber,
            ringWidth: 3,
            lift: StickerLift.button,
          )
        : DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: AppAvatar(
              name: player.name,
              imageUrl: player.avatarUrl,
              size: 56,
              ring: lineupAmber,
            ),
          ),
  );
}

/// De sleep-preview, ook voor de bank.
Widget lineupDragPreview(LineupPlayer player) => _DragPreview(player: player);
