import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_icon.dart';
import 'glyph.dart';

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
      child: GestureDetector(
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
/// Licht: een witte plank met inkrand 2,5 en ronding 16; de actieve optie is
/// een gele sticker (zon, inkrand, schaduw 2, ronding 11) van 40 hoog, labels
/// in hoofdletters in de smalle Archivo, inkt. Donker: de ronde baan
/// (`bg-track`) met de actieve knop in de clubkleur, zoals hij was. Bij wisselen glijdt die ene
/// actieve pil naar de nieuwe tab (positie én breedte), in plaats van dat
/// de knoppen hard van kleur verspringen.
class AppTabPills<T> extends StatefulWidget {
  const AppTabPills({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
    this.fullWidth = false,
    this.darkTrack = false,
    this.labelSize,
  });

  final List<AppTabPill<T>> tabs;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool fullWidth;

  /// Lettergrootte van de labels in licht (standaard 14; de formatiekeuze
  /// van het bord Opstelling heeft 15). Donker blijft 13.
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
  }

  @override
  Widget build(BuildContext context) {
    _syncKeys();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final dark = design.dark;
    final radius = BorderRadius.circular(dark ? AssistjeTokens.radiusFull : 11);
    final measured = _pill != null;

    // De actieve optie in de clubkleur met de contrastletter; in licht
    // als sticker met inktrand en schaduw.
    final activeFill = t.primary;
    final activeFg = t.primaryContrast;
    final idleFg = dark ? t.inkSoft : AssistjeDesign.ink;
    final activeShadow = design.shadow(StickerLift.dot);
    final activeBorder = !dark
        ? Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          )
        : null;
    final labelSize = dark ? 13.0 : (widget.labelSize ?? 14.0);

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
            style: DesignType.cond(
              fontSize: labelSize,
              color: fg,
              height: 20 / labelSize,
              letterSpacing: labelSize * (dark ? 0.08 : 0.06),
            ),
          );
          final pill = Semantics(
            button: true,
            selected: active,
            child: GestureDetector(
              key: _keys[index],
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onChanged(tab.value),
              // De baan-marge (4 pt) hoort bij het tikvlak: samen 44 pt hoog.
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: _inset),
                child: Container(
                  // Licht 40 (`.seg button`), donker 36.
                  constraints: BoxConstraints(minHeight: dark ? 36 : 40),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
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
                      if (widget.fullWidth)
                        // Vaste breedte: bij grote tekst verkleint het label
                        // binnen zijn segment, zoals een iOS-segmented control.
                        Flexible(
                          child: FittedBox(fit: BoxFit.scaleDown, child: label),
                        )
                      else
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
      children.add(widget.fullWidth ? Expanded(child: child) : child);
    }

    final row = Row(
      key: _rowKey,
      mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: dark ? t.track : Colors.white,
        borderRadius: BorderRadius.circular(
          dark ? AssistjeTokens.radiusFull : 16,
        ),
        border: dark
            ? null
            : Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
      ),
      child: widget.fullWidth
          ? track
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: track,
            ),
    );
  }
}
