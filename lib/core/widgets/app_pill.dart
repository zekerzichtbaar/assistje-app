import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_icon.dart';
import 'glyph.dart';
import 'tap_area.dart';

/// Losse ronde chip met geselecteerd-staat (filters, keuzes).
///
/// Niet geselecteerd: `bg-sunken text-ink-soft`; geselecteerd: teamkleur met
/// contrasttekst — dezelfde verhouding als de RSVP-knoppen in de PWA.
class AppPill extends StatelessWidget {
  const AppPill({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.selectedColor,
    this.selectedForeground,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Overschrijft de teamkleur als selectiekleur (bijv. een statuskleur).
  final Color? selectedColor;
  final Color? selectedForeground;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final bg = selected ? (selectedColor ?? t.primary) : t.sunken;
    final fg = selected ? (selectedForeground ?? t.primaryContrast) : t.inkSoft;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Het tikvlak is 44 pt hoog; de pil zelf blijft compact.
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: onTap == null ? 0 : 6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  AppIcon(icon!, size: 16, color: fg),
                  const SizedBox(width: 6),
                ],
                // Lange labels breken af in plaats van over te lopen (grote
                // tekst), ook binnen een horizontaal scrollende rij.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width - 96,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Eén tab in [AppTabPills].
@immutable
class AppTabPill<T> {
  const AppTabPill({
    required this.value,
    required this.label,
    this.icon,
    this.glyph,
  });

  final T value;
  final String label;
  final IconData? icon;

  /// De tekening, als die niet uit [icon] volgt.
  final GlyphName? glyph;
}

/// Segmenten (`.seg` op de borden Agenda en Stats).
///
/// Een witte plank met inkrand 2,5 en ronding 16; de actieve optie is een gele
/// sticker (zon, inkrand, schaduw 2, ronding 11) van 40 hoog, labels in
/// hoofdletters in de smalle Archivo, inkt. Bij wisselen glijdt die ene actieve
/// pil naar de nieuwe tab (positie én breedte), in plaats van dat de knoppen
/// hard van kleur verspringen.
class AppTabPills<T> extends StatefulWidget {
  const AppTabPills({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
    this.fullWidth = false,
    this.darkTrack = false,
    this.labelSize,
    this.sidePadding = 16,
  });

  /// Room left and right of a label in a row that scrolls. A [fullWidth] row
  /// works out the room itself.
  final double sidePadding;

  final List<AppTabPill<T>> tabs;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool fullWidth;

  /// Lettergrootte van de labels (standaard 14; de formatiekeuze van het bord
  /// Opstelling heeft 15).
  final double? labelSize;

  /// Doet niets meer (de baan is altijd wit); weghalen zodra geen aanroeper
  /// hem nog meegeeft.
  final bool darkTrack;

  @override
  State<AppTabPills<T>> createState() => _AppTabPillsState<T>();
}

class _AppTabPillsState<T> extends State<AppTabPills<T>> {
  /// Zacht uitlopend glijden, zonder voorbij te schieten: de pil zit tegen
  /// de rand van de baan, een overshoot zou er aan de buitenste tabs uit
  /// steken.
  static const Curve _glide = Cubic(0.2, 0.9, 0.25, 1);
  static const Duration _slide = Duration(milliseconds: 340);
  static const Duration _fade = Duration(milliseconds: 220);

  /// De baan-marge (4 pt) die bij het tikvlak hoort, niet bij de pil.
  static const double _inset = 4;

  final _rowKey = GlobalKey();
  List<GlobalKey> _keys = const [];

  /// Waar de actieve pil staat, binnen de rij; `null` tot er gemeten is.
  Rect? _pill;

  /// Alleen een tabwissel glijdt; een nieuwe maat (draaien, grotere tekst)
  /// zet de pil direct goed.
  bool _sliding = false;

  void _syncKeys() {
    if (_keys.length != widget.tabs.length) {
      _keys = List.generate(widget.tabs.length, (_) => GlobalKey());
    }
  }

  @override
  void didUpdateWidget(AppTabPills<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected && _pill != null) {
      _sliding = true;
    }
  }

  void _measure() {
    if (!mounted) return;
    final index = widget.tabs.indexWhere((t) => t.value == widget.selected);
    final row = _rowKey.currentContext?.findRenderObject() as RenderBox?;
    final item = index < 0 || index >= _keys.length
        ? null
        : _keys[index].currentContext?.findRenderObject() as RenderBox?;
    Rect? next;
    if (row != null && item != null && row.hasSize && item.hasSize) {
      final offset = item.localToGlobal(Offset.zero, ancestor: row);
      next = Rect.fromLTWH(
        offset.dx,
        offset.dy + _inset,
        item.size.width,
        item.size.height - 2 * _inset,
      );
    }
    if (next != _pill) setState(() => _pill = next);
    // A row that scrolls: keep the chosen tab in sight.
    final shown = index < 0 || index >= _keys.length
        ? null
        : _keys[index].currentContext;
    if (shown != null && _shownIndex != index) {
      final first = _shownIndex == null;
      _shownIndex = index;
      final position = Scrollable.maybeOf(
        shown,
        axis: Axis.horizontal,
      )?.position;
      if (position != null && position.maxScrollExtent > 0) {
        unawaited(
          position.ensureVisible(
            shown.findRenderObject()!,
            alignment: 0.5,
            duration: first || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : _slide,
            curve: _glide,
          ),
        );
      }
    }
  }

  int? _shownIndex;

  /// Narrowest room beside a label before the row starts to scroll.
  static const double _minSide = 8;

  /// The width per tab in [room], or `null` when all can be equally wide.
  /// Labels never shrink or get cut off: uneven widths first, and when even
  /// that does not fit the row scrolls ([scrolls]).
  ({List<double>? widths, bool scrolls}) _fit(
    BuildContext context,
    double room,
    TextStyle style,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    double content(AppTabPill<T> tab) {
      final painter = TextPainter(
        text: TextSpan(
          text: tab.label.toUpperCase(),
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width.ceilToDouble() + 1;
      painter.dispose();
      final icon = tab.icon;
      if (icon == null) return width;
      final drawn = (tab.glyph ?? glyphForIcon(icon)) != null;
      return width + (drawn ? 24 : 16) + 6;
    }

    final contents = [for (final tab in widget.tabs) content(tab)];
    final free = room - 4 * (contents.length - 1);
    final widest = contents.fold(0.0, math.max) + 2 * _minSide;
    if (widest * contents.length <= free) return (widths: null, scrolls: false);
    final total = contents.fold(0.0, (sum, width) => sum + width);
    final spare = (free - total) / (2 * contents.length);
    var side = math.max(spare, _minSide);
    if (spare < _minSide) {
      // The row scrolls: pick the room so the edge cuts through a tab. An edge
      // between two tabs would hide that there is more.
      double cutAt(double side) {
        var left = 0.0;
        for (final width in contents) {
          final tab = width + 2 * side;
          if (left + tab > room) return (room - left) / tab;
          left += tab + 4;
        }
        return 0;
      }

      for (var tried = _minSide; tried <= 24; tried++) {
        final cut = cutAt(tried);
        if (cut < 0.3 || cut > 0.8) continue;
        side = tried;
        break;
      }
    }
    return (
      widths: [for (final width in contents) width + 2 * side],
      scrolls: spare < _minSide,
    );
  }

  @override
  Widget build(BuildContext context) {
    _syncKeys();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

    final t = AssistjeTokens.of(context);
    final labelSize = widget.labelSize ?? 14.0;
    final labelStyle = DesignType.cond(
      fontSize: labelSize,
      color: t.ink,
      height: 20 / labelSize,
      letterSpacing: labelSize * 0.06,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: widget.fullWidth
          // A fixed height: parents that ask how high this wants to be (a
          // sliver filling the rest) cannot ask a LayoutBuilder.
          ? SizedBox(
              height:
                  2 * _inset +
                  math.max(
                    40,
                    12 +
                        (MediaQuery.textScalerOf(context).scale(labelSize) *
                                20 /
                                labelSize)
                            .ceilToDouble(),
                  ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final fit = _fit(context, constraints.maxWidth, labelStyle);
                  return _track(
                    context,
                    labelStyle,
                    equal: fit.widths == null,
                    widths: fit.widths,
                    scrolls: fit.scrolls,
                  );
                },
              ),
            )
          : _track(context, labelStyle, scrolls: true),
    );
  }

  Widget _track(
    BuildContext context,
    TextStyle labelStyle, {
    required bool scrolls,
    bool equal = false,
    List<double>? widths,
  }) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final radius = BorderRadius.circular(11);
    final measured = _pill != null;

    // De actieve optie in de clubkleur met de contrastletter; als sticker met
    // inktrand en schaduw.
    final activeFill = t.primary;
    final activeFg = t.primaryContrast;
    final idleFg = t.ink;
    final activeShadow = design.shadow(StickerLift.dot);
    final activeBorder = Border.all(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    );
    Widget item(int index) {
      final tab = widget.tabs[index];
      final active = tab.value == widget.selected;
      return TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: active ? activeFg : idleFg),
        duration: reduceMotion ? Duration.zero : _fade,
        curve: Curves.easeOut,
        builder: (context, fg, _) {
          final label = Text(
            tab.label.toUpperCase(),
            maxLines: 1,
            style: labelStyle.copyWith(color: fg),
          );
          final pill = Semantics(
            button: true,
            selected: active,
            child: TapArea(
              key: _keys[index],
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onChanged(tab.value),
              // De baan-marge (4 pt) hoort bij het tikvlak: samen 44 pt hoog.
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: _inset),
                child: Container(
                  // 40 (`.seg button`).
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(
                    // In a full-width row the tab's own width decides.
                    horizontal: widget.fullWidth ? 0 : widget.sidePadding,
                    vertical: 6,
                  ),
                  // Tot de glijdende pil gemeten is (eerste frame) tekent
                  // de actieve knop zijn eigen achtergrond.
                  decoration: active && !measured
                      ? BoxDecoration(
                          color: activeFill,
                          borderRadius: radius,
                          border: activeBorder,
                          boxShadow: activeShadow,
                        )
                      : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (tab.icon case final icon?) ...[
                        if (tab.glyph ?? glyphForIcon(icon) case final drawn?)
                          // De tekening heeft een inktlijn: op de zwarte
                          // actieve pil krijgt ze een wit rondje.
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Glyph(drawn, size: 18),
                          )
                        else
                          Icon(icon, size: 16, color: fg),
                        const SizedBox(width: 6),
                      ],
                      label,
                    ],
                  ),
                ),
              ),
            ),
          );
          return pill;
        },
      );
    }

    final children = <Widget>[];
    for (var i = 0; i < widget.tabs.length; i++) {
      if (i > 0) children.add(const SizedBox(width: 4));
      final child = item(i);
      children.add(
        equal
            ? Expanded(child: child)
            : widths != null
            ? SizedBox(width: widths[i], child: child)
            : child,
      );
    }

    final row = Row(
      key: _rowKey,
      mainAxisSize: equal ? MainAxisSize.max : MainAxisSize.min,
      children: children,
    );

    final pill = _pill;
    final track = Stack(
      children: [
        if (pill != null)
          AnimatedPositioned(
            key: const ValueKey('pills-indicator'),
            duration: _sliding && !reduceMotion ? _slide : Duration.zero,
            curve: _glide,
            onEnd: () => _sliding = false,
            left: pill.left,
            top: pill.top,
            width: pill.width,
            height: pill.height,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: activeFill,
                  borderRadius: radius,
                  border: activeBorder,
                  boxShadow: activeShadow,
                ),
              ),
            ),
          ),
        row,
      ],
    );

    return scrolls
        ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: track)
        : track;
  }
}
