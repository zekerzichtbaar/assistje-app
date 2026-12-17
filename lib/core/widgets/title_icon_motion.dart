part of 'title_icon.dart';

/// In widgettests staat alles stil: een eindeloze animatie laat
/// `pumpAndSettle` nooit klaar zijn.
final bool _inTest =
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Hoe een titelicoon af en toe beweegt.
enum _IdleKind {
  /// Kantelt even heen en weer op zijn voet (kroon, schild, kaart).
  tilt,

  /// Knikt twee keer (geitje, Daan).
  nod,

  /// Zwaait aan zijn bovenkant (medaille, shirt aan de haak, vlag).
  swing,

  /// Springt twee keer op (munten, bal).
  hop,

  /// Wordt even groter (spierbal, doel).
  pulse,

  /// Glinstert: groter en een kwartslag gedraaid (vuurwerk).
  twinkle,

  /// Stijgt een stukje schuin op en zakt terug (raket).
  lift,

  /// Flakkert, steeds een beetje (vuur).
  flicker,

  /// Zweeft, steeds een beetje (spook).
  float,
}

_IdleKind _idleKindFor(String titleKey) {
  if (titleKey == 'bankzitter') return _IdleKind.nod;
  return switch (titleGlyphs[titleKey]) {
    GlyphName.crown ||
    GlyphName.shield ||
    GlyphName.card ||
    GlyphName.bench => _IdleKind.tilt,
    GlyphName.goat => _IdleKind.nod,
    GlyphName.medal || GlyphName.shirt || GlyphName.flag => _IdleKind.swing,
    GlyphName.coins || GlyphName.volleyball => _IdleKind.hop,
    GlyphName.muscle || GlyphName.target => _IdleKind.pulse,
    GlyphName.sparkle => _IdleKind.twinkle,
    GlyphName.rocket => _IdleKind.lift,
    GlyphName.fire => _IdleKind.flicker,
    GlyphName.ghost => _IdleKind.float,
    _ => _IdleKind.hop,
  };
}

/// Waar in de cyclus een icoon begint, vast per titel: zo bewegen de
/// iconen in een lijst om de beurt en niet allemaal tegelijk.
double _phaseOf(String key) {
  var h = 0;
  for (final c in key.codeUnits) {
    h = (h * 31 + c) & 0xFFFF;
  }
  return (h % 997) / 997;
}

/// Eén cyclus duurt [_cycle]; het bewegingsje zelf alleen het begin
/// ([_active]), daarna staat het icoon stil. Rustig genoeg voor een lijst.
const _cycle = Duration(milliseconds: 5200);
const _active = 0.16;

/// Een uitdempende golf over `t` (0..1): [waves] keer heen en weer.
double _damped(double t, int waves) =>
    math.sin(t * math.pi * 2 * waves) * (1 - t);

/// Speelt een herhalende controller, behalve in tests en bij "beperk
/// beweging".
mixin _Looping<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: _cycle,
  );

  double get startPhase;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inTest || MediaQuery.disableAnimationsOf(context)) {
      controller
        ..stop()
        ..value = 0.99;
    } else if (!controller.isAnimating) {
      controller
        ..value = startPhase
        ..repeat();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class _Idle extends StatefulWidget {
  const _Idle({
    required this.kind,
    required this.phase,
    required this.size,
    required this.child,
  });

  final _IdleKind kind;
  final double phase;
  final double size;
  final Widget child;

  @override
  State<_Idle> createState() => _IdleState();
}

class _IdleState extends State<_Idle>
    with SingleTickerProviderStateMixin, _Looping {
  @override
  double get startPhase => widget.phase;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: widget.child,
    builder: (context, child) => _frame(controller.value, child!),
  );

  Widget _frame(double v, Widget child) {
    final s = widget.size;
    // Doorlopende bewegingen: vuur en spook.
    switch (widget.kind) {
      case _IdleKind.flicker:
        final w = v * math.pi * 2;
        final f = math.sin(w * 7) * 0.6 + math.sin(w * 11 + 1) * 0.4;
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(1 - f * 0.03, 1 + f * 0.06, 1),
          child: child,
        );
      case _IdleKind.float:
        final dy = math.sin(v * math.pi * 2 * 2) * s * 0.05;
        return Transform.translate(offset: Offset(0, dy), child: child);
      default:
    }
    if (v >= _active) return child;
    final t = v / _active;
    switch (widget.kind) {
      case _IdleKind.tilt:
        return Transform.rotate(
          alignment: Alignment.bottomCenter,
          angle: _damped(t, 2) * 0.16,
          child: child,
        );
      case _IdleKind.nod:
        return Transform.rotate(
          alignment: Alignment.bottomCenter,
          angle: math.sin(t * math.pi * 4).abs() * (1 - t) * 0.14,
          child: child,
        );
      case _IdleKind.swing:
        return Transform.rotate(
          alignment: Alignment.topCenter,
          angle: _damped(t, 2) * 0.22,
          child: child,
        );
      case _IdleKind.hop:
        final dy = -math.sin(t * math.pi * 2).abs() * (1 - t * 0.5) * s * 0.14;
        return Transform.translate(offset: Offset(0, dy), child: child);
      case _IdleKind.pulse:
        return Transform.scale(
          scale: 1 + math.sin(t * math.pi) * 0.12,
          child: child,
        );
      case _IdleKind.twinkle:
        final k = math.sin(t * math.pi);
        return Transform.rotate(
          angle: k * 0.35,
          child: Transform.scale(scale: 1 + k * 0.18, child: child),
        );
      case _IdleKind.lift:
        final k = math.sin(t * math.pi);
        return Transform.translate(
          offset: Offset(k * s * 0.08, -k * s * 0.12),
          child: child,
        );
      case _IdleKind.flicker:
      case _IdleKind.float:
        return child;
    }
  }
}

/// De Sven van Beek-bokaal (meeste eigen doelpunten): een doel met een bal
/// erin, en een stippellijn die laat zien dat hij met een boogje van de
/// verkeerde kant kwam. Af en toe vliegt de bal dat boogje opnieuw en
/// bolt het net op. Zolang niemand hem heeft: het lege doel, grijs en stil.
class OwnGoalIcon extends StatefulWidget {
  const OwnGoalIcon({
    super.key,
    this.size = 26,
    this.muted = false,
    this.moving = true,
  });

  final double size;
  final bool muted;

  /// Of de bal af en toe opnieuw het net in gaat.
  final bool moving;

  @override
  State<OwnGoalIcon> createState() => _OwnGoalIconState();
}

class _OwnGoalIconState extends State<OwnGoalIcon>
    with SingleTickerProviderStateMixin, _Looping {
  @override
  double get startPhase => _phaseOf('sven_van_beek');

  static const _ink = '#0c120d';
  static const _coral = '#ff6b5e';
  static const _cyan = '#8be6f2';

  // De boog van de bal (viewBox 24): van rechts buiten het doel, over de
  // lat, het net in.
  static const _p0 = Offset(20.6, 17.6);
  static const _p1 = Offset(21, 7.4);
  static const _p2 = Offset(12, 5);
  static const _p3 = Offset(9.8, 16.4);

  static String _goal({
    required String ink,
    required String paper,
    required bool trail,
    String? net,
  }) =>
      '<svg viewBox="0 0 24 24" overflow="visible">'
      '${net == null ? '' : '<path d="M3 20.8V7.6h13.6v13.2Z" fill="$net"/>'}'
      '<path d="M1.2 20.8h21.6" fill="none" stroke="$ink" stroke-width="1.5" stroke-linecap="round"/>'
      '<path d="M3 12.4h13.6M3 16.6h13.6M6.4 7.6v13.2M9.8 7.6v13.2M13.2 7.6v13.2" fill="none" stroke="$ink" stroke-width="0.6" opacity="0.55"/>'
      '<path d="M3 20.8V7.6h13.6v13.2" fill="none" stroke="$ink" stroke-width="3.6" stroke-linejoin="round" stroke-linecap="round"/>'
      '<path d="M3 20.8V7.6h13.6v13.2" fill="none" stroke="$paper" stroke-width="1.2" stroke-linejoin="round" stroke-linecap="round"/>'
      '${trail ? '<path d="M${_p0.dx} ${_p0.dy}C${_p1.dx} ${_p1.dy} ${_p2.dx} ${_p2.dy} ${_p3.dx} ${_p3.dy}" fill="none" stroke="$_coral" stroke-width="1.3" stroke-linecap="round" stroke-dasharray="0.1 2.2"/>' : ''}'
      '</svg>';

  // De bal, in het midden van zijn eigen 24-vak: zo schuift hij met een
  // gewone offset.
  static const _ball =
      '<svg viewBox="0 0 24 24" overflow="visible">'
      '<circle cx="12" cy="12" r="3.2" fill="#ffffff" stroke="$_ink" stroke-width="1.2"/>'
      '<path d="M12 10.75L13.19 11.61L12.73 13.01L11.27 13.01L10.81 11.61Z" fill="$_ink"/>'
      '</svg>';

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static Offset _bezier(double t) {
    final u = 1 - t;
    return _p0 * (u * u * u) +
        _p1 * (3 * u * u * t) +
        _p2 * (3 * u * t * t) +
        _p3 * (t * t * t);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.moving || widget.muted) {
      controller
        ..stop()
        ..value = 0.99;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    if (widget.muted) {
      final t = AssistjeTokens.of(context);
      return ExcludeSemantics(
        child: SvgPicture.string(
          _goal(ink: _hex(t.muted), paper: _hex(t.surface), trail: false),
          width: size,
          height: size,
          clipBehavior: Clip.none,
        ),
      );
    }
    final goal = SvgPicture.string(
      _goal(ink: _ink, paper: '#ffffff', trail: true, net: _cyan),
      width: size,
      height: size,
      clipBehavior: Clip.none,
    );
    final ball = SvgPicture.string(
      _ball,
      width: size,
      height: size,
      clipBehavior: Clip.none,
    );
    final unit = size / 24;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            const fly = 0.13;
            const land = 0.09;
            final v = controller.value;
            var pos = _p3;
            var ballScale = 1.0;
            var net = 1.0;
            if (v < fly) {
              final p = Curves.easeIn.transform(v / fly);
              pos = _bezier(p);
              ballScale = 1.3 - 0.3 * p;
            } else if (v < fly + land) {
              final q = (v - fly) / land;
              net = 1 + math.sin(q * math.pi) * 0.05;
              pos = _p3 + Offset(0, -math.sin(q * math.pi) * 0.9);
            }
            final shift = (pos - const Offset(12, 12)) * unit;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.scale(
                  scale: net,
                  alignment: Alignment.bottomCenter,
                  child: goal,
                ),
                Transform.translate(
                  offset: shift,
                  child: Transform.scale(scale: ballScale, child: ball),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
