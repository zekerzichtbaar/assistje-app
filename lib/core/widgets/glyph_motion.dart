part of 'glyph.dart';

/// De bewegingsjes van de tekeningen (`playing` in `Glyph.tsx`): per
/// onderdeel een CSS-animatie uit vogels3 `tailwind.config.js`
/// (`glyph-bounce`, `glyph-grow`, …), met hetzelfde draaipunt
/// (`transform-box: fill-box` + `origin-*`) en dezelfde vertraging. De
/// tekeningen staan per laag in `glyph_motion_data.dart`.
enum _Anim {
  bounce(
    800,
    _webBounce,
    false,
    [0, .25, .45, .65, .82, 1],
    ty: [0, -5, 0, -2, 0, 0],
    sx: [1, .96, 1.08, 1, 1.03, 1],
    sy: [1, 1.04, .9, 1, .97, 1],
  ),
  shadow(
    800,
    _webBounce,
    false,
    [0, .25, .45, .65, .82, 1],
    sx: [1, .6, 1, .85, 1, 1],
    opacity: [1, .5, 1, .8, 1, 1],
  ),
  grow(500, _webSpring, true, [0, .7, 1], sy: [.15, 1.1, 1]),
  flip(
    550,
    _webSpring,
    false,
    [0, .35, .7, 1],
    rotate: [0, -12, 5, 0],
    sx: [1, 1.05, 1, 1],
    sy: [1, 1.05, 1, 1],
  ),
  swing(
    700,
    Cubic(.34, 1.4, .64, 1),
    false,
    [0, .3, .6, 1],
    rotate: [0, -14, 7, 0],
  ),
  slide(400, Cubic(.2, .8, .3, 1), true, [0, 1], tx: [-5, 0], opacity: [0, 1]),
  pop(
    450,
    _webSpring,
    true,
    [0, .7, 1],
    sx: [.2, 1.25, 1],
    sy: [.2, 1.25, 1],
    opacity: [0, 1, 1],
  );

  const _Anim(
    this.ms,
    this.curve,
    this.backwards,
    this.times, {
    this.tx,
    this.ty,
    this.sx,
    this.sy,
    this.rotate,
    this.opacity,
  });

  final int ms;

  /// De `animation-timing-function`; die geldt in CSS per stuk tussen twee
  /// keyframes, niet over het geheel.
  final Curve curve;

  /// `animation-fill-mode: backwards`: tijdens de vertraging de eerste stand.
  final bool backwards;
  final List<double> times;
  final List<double>? tx, ty, sx, sy, rotate, opacity;
}

const Cubic _webBounce = Cubic(.3, 0, .4, 1);
const Cubic _webSpring = Cubic(.34, 1.56, .64, 1);

/// De stand van [anim] op [ms] na de start (vertraging al afgetrokken).
({Matrix4 transform, double opacity})? _frame(_Anim anim, double ms) {
  if (ms < 0 && !anim.backwards) return null;
  if (ms >= anim.ms) return null;
  final t = (ms / anim.ms).clamp(0.0, 1.0);
  final times = anim.times;
  var i = 1;
  while (i < times.length - 1 && t > times[i]) {
    i++;
  }
  final f = anim.curve.transform(
    (t - times[i - 1]) / (times[i] - times[i - 1]),
  );
  double at(List<double>? v, double fallback) =>
      v == null ? fallback : v[i - 1] + (v[i] - v[i - 1]) * f;
  final transform = Matrix4.translationValues(at(anim.tx, 0), at(anim.ty, 0), 0)
    ..rotateZ(at(anim.rotate, 0) * math.pi / 180)
    ..multiply(Matrix4.diagonal3Values(at(anim.sx, 1), at(anim.sy, 1), 1));
  return (transform: transform, opacity: at(anim.opacity, 1));
}

/// Een tekening in lagen: de `<defs>` (de knipvorm van de voetbal) en de
/// lagen in tekenvolgorde.
class _Scene {
  const _Scene(this.defs, this.layers);

  final String defs;
  final List<_Layer> layers;

  int get totalMs => _longest(layers);

  /// Een stilstaand stuk als losse tekening.
  String svgOf(_SvgLayer layer) =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
      'overflow="visible">$defs${layer.body}</svg>';

  /// Alle losse tekeningen waaruit het bewegingsje bestaat.
  Iterable<String> get svgs => _svgsIn(layers);

  Iterable<String> _svgsIn(List<_Layer> layers) sync* {
    for (final layer in layers) {
      switch (layer) {
        case _SvgLayer():
          yield svgOf(layer);
        case _AnimLayer(:final children):
          yield* _svgsIn(children);
      }
    }
  }

  static int _longest(List<_Layer> layers) {
    var most = 0;
    for (final layer in layers) {
      if (layer is _AnimLayer) {
        most = math.max(most, layer.delay + layer.anim.ms);
        most = math.max(most, _longest(layer.children));
      }
    }
    return most;
  }
}

sealed class _Layer {
  const _Layer();
}

/// Een stuk tekening dat stilstaat.
class _SvgLayer extends _Layer {
  const _SvgLayer(this.body);

  final String body;
}

/// Een onderdeel dat beweegt, om zijn draaipunt ([ox], [oy] in de
/// tekencoördinaten van 24×24).
class _AnimLayer extends _Layer {
  const _AnimLayer(this.anim, this.ox, this.oy, this.delay, this.children);

  final _Anim anim;
  final double ox;
  final double oy;
  final int delay;
  final List<_Layer> children;
}

/// Speelt het bewegingsje één keer af en toont daarna de gewone tekening
/// ([still]), zoals `NavGlyph` op het web de animatie er na afloop weer af
/// haalt.
class _MovingGlyph extends StatefulWidget {
  const _MovingGlyph({
    required this.scene,
    required this.size,
    required this.still,
  });

  final _Scene scene;
  final double size;
  final Widget still;

  @override
  State<_MovingGlyph> createState() => _MovingGlyphState();
}

class _MovingGlyphState extends State<_MovingGlyph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.scene.totalMs),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clock.status == AnimationStatus.dismissed &&
        !MediaQuery.disableAnimationsOf(context)) {
      unawaited(_clock.forward());
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (context, still) {
      if (!_clock.isAnimating) return still!;
      final ms = _clock.value * widget.scene.totalMs;
      return SizedBox.square(
        dimension: widget.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: _paint(widget.scene.layers, ms),
        ),
      );
    },
    child: widget.still,
  );

  List<Widget> _paint(List<_Layer> layers, double ms) {
    final k = widget.size / 24;
    return [
      for (final layer in layers)
        switch (layer) {
          _SvgLayer() => Positioned.fill(
            child: SvgPicture.string(
              widget.scene.svgOf(layer),
              width: widget.size,
              height: widget.size,
              clipBehavior: Clip.none,
            ),
          ),
          _AnimLayer() => _moved(layer, ms, k),
        },
    ];
  }

  Widget _moved(_AnimLayer layer, double ms, double k) {
    final children = Stack(
      clipBehavior: Clip.none,
      children: _paint(layer.children, ms),
    );
    final frame = _frame(layer.anim, ms - layer.delay);
    if (frame == null) return Positioned.fill(child: children);
    // CSS rekent in tekeneenheden (1px = 1 eenheid); hier `k` pixels per
    // eenheid, om het draaipunt heen.
    final ox = layer.ox * k;
    final oy = layer.oy * k;
    final scaled = Matrix4.diagonal3Values(k, k, 1)
      ..multiply(frame.transform)
      ..multiply(Matrix4.diagonal3Values(1 / k, 1 / k, 1));
    final transform = Matrix4.translationValues(ox, oy, 0)
      ..multiply(scaled)
      ..multiply(Matrix4.translationValues(-ox, -oy, 0));
    return Positioned.fill(
      child: Opacity(
        opacity: frame.opacity.clamp(0.0, 1.0),
        child: Transform(transform: transform, child: children),
      ),
    );
  }
}
