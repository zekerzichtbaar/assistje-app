import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Een compacte kleurkiezer in de stickertaal: een vlak voor verzadiging en
/// helderheid en daaronder een kleurtoonbalk, elk met een sleepbaar handje.
/// Geeft bij elke beweging de nieuwe kleur door via [onChanged].
///
/// De kiezer houdt zijn eigen tint vast: bij grijs, zwart of wit is de tint
/// uit de kleur niet terug te lezen, en dan zou de balk terugspringen.
class TeamColorPicker extends StatefulWidget {
  const TeamColorPicker({
    super.key,
    required this.color,
    required this.onChanged,
  });

  final Color color;

  /// `null` = alleen kijken.
  final ValueChanged<Color>? onChanged;

  @override
  State<TeamColorPicker> createState() => _TeamColorPickerState();
}

class _TeamColorPickerState extends State<TeamColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.color);

  @override
  void didUpdateWidget(TeamColorPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Van buiten veranderd (hex getypt, logo geüpload): overnemen, maar de
    // tint houden als de nieuwe kleur er geen heeft.
    if (widget.color.toARGB32() != _hsv.toColor().toARGB32()) {
      final incoming = HSVColor.fromColor(widget.color);
      _hsv = incoming.saturation == 0 || incoming.value == 0
          ? incoming.withHue(_hsv.hue)
          : incoming;
    }
  }

  void _set(HSVColor hsv) {
    setState(() => _hsv = hsv);
    widget.onChanged?.call(hsv.toColor());
  }

  String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = widget.onChanged != null;
    final hex = _hex(_hsv.toColor());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          slider: true,
          label: l10n.settingsColorPickerShade,
          value: hex,
          increasedValue: _hex(
            _hsv.withValue((_hsv.value + 0.1).clamp(0, 1)).toColor(),
          ),
          decreasedValue: _hex(
            _hsv.withValue((_hsv.value - 0.1).clamp(0, 1)).toColor(),
          ),
          onIncrease: enabled
              ? () => _set(_hsv.withValue((_hsv.value + 0.1).clamp(0, 1)))
              : null,
          onDecrease: enabled
              ? () => _set(_hsv.withValue((_hsv.value - 0.1).clamp(0, 1)))
              : null,
          child: _ShadePlane(
            key: const ValueKey('settings-color-plane'),
            hsv: _hsv,
            onChanged: enabled ? _set : null,
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          slider: true,
          label: l10n.settingsColorPickerHue,
          value: hex,
          increasedValue: _hex(_hsv.withHue((_hsv.hue + 15) % 360).toColor()),
          decreasedValue: _hex(_hsv.withHue((_hsv.hue - 15) % 360).toColor()),
          onIncrease: enabled
              ? () => _set(_hsv.withHue((_hsv.hue + 15) % 360))
              : null,
          onDecrease: enabled
              ? () => _set(_hsv.withHue((_hsv.hue - 15) % 360))
              : null,
          child: _HueBar(
            key: const ValueKey('settings-color-hue'),
            hsv: _hsv,
            onChanged: enabled ? _set : null,
          ),
        ),
      ],
    );
  }
}

/// Het vlak: links wit naar rechts de volle tint, van boven naar onder
/// donkerder. Het handje staat op (verzadiging, helderheid).
class _ShadePlane extends StatelessWidget {
  const _ShadePlane({super.key, required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor>? onChanged;

  static const double _height = 150;

  void _pick(Offset local, Size size) {
    final s = (local.dx / size.width).clamp(0.0, 1.0);
    final v = 1 - (local.dy / size.height).clamp(0.0, 1.0);
    onChanged?.call(hsv.withSaturation(s).withValue(v));
  }

  @override
  Widget build(BuildContext context) {
    final hue = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, _height);
        return GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pick(d.localPosition, size),
          onPanStart: (d) => _pick(d.localPosition, size),
          onPanUpdate: (d) => _pick(d.localPosition, size),
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  // De rand ligt bóven het verloop: als gewone decoration
                  // tekende het verloop er overheen en viel de rand weg.
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AssistjeDesign.ink,
                        width: AssistjeDesign.stickerBorder,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [Colors.white, hue]),
                      ),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: hsv.saturation * size.width - 12,
                  top: (1 - hsv.value) * size.height - 12,
                  child: _Knob(color: hsv.toColor()),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// De kleurtoonbalk: 44 pt hoog tikvlak, de balk zelf 24 pt.
class _HueBar extends StatelessWidget {
  const _HueBar({super.key, required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor>? onChanged;

  static const List<Color> _rainbow = [
    Color(0xFFFF0000),
    Color(0xFFFFFF00),
    Color(0xFF00FF00),
    Color(0xFF00FFFF),
    Color(0xFF0000FF),
    Color(0xFFFF00FF),
    Color(0xFFFF0000),
  ];

  void _pick(Offset local, double width) {
    final h = (local.dx / width).clamp(0.0, 1.0) * 360;
    // Bij grijs/zwart/wit eerst wat kleur geven, anders zie je de tint niet.
    var next = hsv.withHue(h == 360 ? 359.9 : h);
    if (next.saturation < 0.15) next = next.withSaturation(0.8);
    if (next.value < 0.15) next = next.withValue(0.8);
    onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pick(d.localPosition, width),
          onPanStart: (d) => _pick(d.localPosition, width),
          onPanUpdate: (d) => _pick(d.localPosition, width),
          child: SizedBox(
            height: 44,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 24,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(colors: _rainbow),
                    border: Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
                  ),
                ),
                Positioned(
                  left: (hsv.hue / 360) * width - 12,
                  child: _Knob(
                    color: HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Het handje: een rondje in de gekozen kleur met wit en inkrand.
class _Knob extends StatelessWidget {
  const _Knob({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: AssistjeDesign.ink, spreadRadius: 1.5),
        ],
      ),
    ),
  );
}
