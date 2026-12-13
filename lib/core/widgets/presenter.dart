import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../l10n/generated/app_localizations.dart';
import '../shell/shell_insets.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_buttons.dart';
import 'app_sheet.dart';
import 'app_toast.dart';
import 'confetti_burst.dart';
import 'haptics.dart';

/// De presentator: wie er in de feestmomenten tegen je praat
/// (`Components/Presenter.tsx`). Op het web kiest de server
/// (`App\Support\Presenter`): Daan op een demoteam, elders de mascotte. In
/// de app praat altijd Daan; de mascotte blijft voor wie hem expliciet vraagt.
enum Presenter {
  assistje(name: 'Assistje', asset: 'assets/presenter/assistje.svg'),
  daan(name: 'Daan', asset: 'assets/presenter/daan.png');

  const Presenter({required this.name, required this.asset});

  final String name;
  final String asset;
}

/// Het gezicht. Daan staat als los, uitgesneden poppetje (de dikke inktlijn
/// zit al in de tekening, dus geen rondje of rand); de mascotte is een logo
/// en krijgt wél het groene rondje met inkrand, anders zweeft er een los
/// robotje.
class PresenterAvatar extends StatelessWidget {
  const PresenterAvatar({super.key, required this.presenter, this.size = 44});

  final Presenter presenter;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (presenter == Presenter.assistje) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AssistjeDesign.grass,
          shape: BoxShape.circle,
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: SvgPicture.asset(
          presenter.asset,
          width: size * 0.48,
          height: size * 0.6,
        ),
      );
    }
    // De tekening is 564×700: staand, dus de hoogte bepaalt de maat.
    return Image.asset(
      presenter.asset,
      width: (size * 0.81).roundToDouble(),
      height: size,
      fit: BoxFit.contain,
    );
  }
}

/// Alleen Daans gezicht, netjes in een geel rondje met inkrand (voor in een
/// kop of rij, waar het hele poppetje te veel is).
class PresenterFace extends StatelessWidget {
  const PresenterFace({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AssistjeDesign.sun,
      shape: BoxShape.circle,
      border: Border.all(color: AssistjeDesign.ink, width: 1.5),
    ),
    // Het hele hoofd past in het rondje, met wat lucht rondom.
    padding: EdgeInsets.all(size * 0.1),
    child: Image.asset(Presenter.daan.asset, fit: BoxFit.contain),
  );
}

/// Wat de presentator zegt als je net "Ik ben er" tikte
/// (`cheerForRsvp`). [count] is wie er nu komen, jij meegeteld; [type] is
/// `match`, `training` of `activity`.
({String title, String body}) presenterCheerForRsvp(
  AppLocalizations l10n,
  int count,
  String type,
) {
  if (count <= 1) {
    return (
      title: l10n.presenterCheerFirstTitle,
      body: l10n.presenterCheerFirstBody,
    );
  }
  final title = l10n.presenterCheerNumberTitle(count);
  if (type == 'match') {
    return (title: title, body: l10n.presenterCheerMatchBody);
  }
  if (type == 'activity') {
    return (title: title, body: l10n.presenterCheerActivityBody);
  }
  // In woorden: zo praat iemand, "5 tegen 5" is een scorebord.
  final half = (count ~/ 2).clamp(0, 11);
  return (
    title: title,
    body: count >= 8
        ? l10n.presenterCheerTrainingEnough('n$half')
        : l10n.presenterCheerTrainingBuilding,
  );
}

/// Wat Daan zegt als het rad [name] aanwees. De tweede regel wisselt, anders
/// is het na drie keer draaien een riedeltje.
({String title, String body}) presenterLineForWheel(
  AppLocalizations l10n,
  String name, {
  math.Random? random,
}) => (
  title: l10n.presenterWheelTitle(name),
  body: l10n.presenterWheelBody('v${(random ?? math.Random()).nextInt(4)}'),
);

/// Het grote moment: Daan groot in een sheet, met confetti en één knop.
/// Alleen voor wat echt iets is (speler van de wedstrijd, prijzen); voor een
/// reactie op een tik is er [showPresenterNote].
Future<void> showPresenterMoment(
  BuildContext context, {
  required String title,
  List<String> lines = const [],
  required String buttonLabel,
  Presenter presenter = Presenter.daan,
}) {
  hidePresenterNote();
  unawaited(Haptics.success());
  return showAppSheet<void>(
    context: context,
    builder: (_) => PresenterMoment(
      presenter: presenter,
      title: title,
      lines: lines,
      buttonLabel: buttonLabel,
    ),
  );
}

/// De inhoud van [showPresenterMoment]; de confetti gaat af zodra hij staat.
class PresenterMoment extends StatefulWidget {
  const PresenterMoment({
    super.key,
    required this.presenter,
    required this.title,
    required this.lines,
    required this.buttonLabel,
  });

  final Presenter presenter;
  final String title;
  final List<String> lines;
  final String buttonLabel;

  @override
  State<PresenterMoment> createState() => _PresenterMomentState();
}

class _PresenterMomentState extends State<PresenterMoment> {
  final _confetti = GlobalKey<ConfettiBurstState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _confetti.currentState?.fire(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return ConfettiBurst(
      key: _confetti,
      numberOfParticles: 40,
      child: Padding(
        key: const Key('presenter-moment'),
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PresenterAvatar(presenter: widget.presenter, size: 120),
            const SizedBox(height: 16),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: DesignType.cond(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: t.ink,
                height: 1.05,
              ),
            ),
            for (final line in widget.lines)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  line,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: t.inkSoft),
                ),
              ),
            const SizedBox(height: 24),
            PrimaryButton(
              key: const Key('presenter-moment-ok'),
              label: widget.buttonLabel,
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

OverlayEntry? _activeNote;

/// Laat de presentator kort iets zeggen, onderin boven de tabbalk
/// (`showPresenterNote`). Een kaartje dat na 3,8 s vanzelf weggaat, of
/// eerder als je erop tikt; geen confetti en geen knop. Een nieuw kaartje
/// vervangt een vorig.
///
/// In de app praat altijd Daan (anders dan op het web, waar alleen een
/// demoteam hem krijgt): zijn gezicht hoort bij de huisstijl, het
/// robotje in een groen rondje oogde als een systeemmelding.
void showPresenterNote(
  BuildContext context,
  String title, {
  String? body,
  Presenter presenter = Presenter.daan,
}) {
  final who = presenter;
  hidePresenterNote();
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => PresenterNote(
      presenter: who,
      title: title,
      body: body,
      onGone: () {
        if (identical(_activeNote, entry)) _activeNote = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _activeNote = entry;
  overlay.insert(entry);
}

/// Haalt een zichtbaar kaartje direct weg (zonder animatie).
void hidePresenterNote() {
  final entry = _activeNote;
  _activeNote = null;
  if (entry != null && entry.mounted) entry.remove();
}

/// Het kaartje zelf, schuift 12 px omhoog in beeld. In licht de toast van
/// het stickervel ([DaanToast]); in donker avatar, vette regel en een zachte
/// tweede regel in een vlak met een rand (geen schaduw).
class PresenterNote extends StatefulWidget {
  const PresenterNote({
    super.key,
    required this.presenter,
    required this.title,
    required this.onGone,
    this.body,
  });

  final Presenter presenter;
  final String title;
  final String? body;
  final VoidCallback onGone;

  /// Hoe lang het kaartje blijft staan.
  static const Duration visibleFor = Duration(milliseconds: 3800);

  @override
  State<PresenterNote> createState() => _PresenterNoteState();
}

class _PresenterNoteState extends State<PresenterNote>
    with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..forward();
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(PresenterNote.visibleFor, _dismiss);
  }

  void _dismiss() {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    _show.reverse().whenCompleteOrCancel(() {
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final curved = CurvedAnimation(
      parent: _show,
      curve: const Cubic(0.16, 1, 0.3, 1),
    );
    // Boven de tabbalk (`bottom-[calc(5.25rem+safe)]`).
    final bottom =
        ShellInsets.tabBarBottomGap(context) + ShellInsets.tabBarHeight + 12;
    final body = widget.body;

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottom,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 384),
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, child) => Opacity(
              opacity: curved.value,
              child: Transform.translate(
                offset: Offset(0, reduceMotion ? 0 : 12 * (1 - curved.value)),
                child: child,
              ),
            ),
            child: Semantics(
              liveRegion: true,
              button: true,
              child: GestureDetector(
                key: const Key('presenter-note'),
                behavior: HitTestBehavior.opaque,
                onTap: _dismiss,
                child: Material(
                  type: MaterialType.transparency,
                  child: !dark
                      ? DaanToast(title: widget.title, message: body)
                      : Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(
                              AssistjeDesign.of(context).fieldCorner,
                            ),
                            // Geen schaduw: een rand is genoeg, ook boven de
                            // inhoud.
                            border: Border.all(color: t.line),
                          ),
                          child: Row(
                            children: [
                              PresenterAvatar(
                                presenter: widget.presenter,
                                size: 40,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.title,
                                      style: TextStyle(
                                        fontSize: 15,
                                        height: 1.25,
                                        fontWeight: FontWeight.w700,
                                        color: t.ink,
                                      ),
                                    ),
                                    if (body != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          body,
                                          style: TextStyle(
                                            fontSize: 13,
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Daan die iets zegt: het poppetje links, rechts een tekstballon met een
/// puntje naar hem toe. Voor de intro, waar hij je er persoonlijk doorheen
/// loodst. Stickertaal: vlakke ballon met inkrand, in het donker een zachte
/// lijn.
class PresenterSays extends StatelessWidget {
  const PresenterSays({
    super.key,
    required this.text,
    this.size = 84,
    this.fill,
  });

  final String text;

  /// De kleur van de ballon; standaard het kaartvlak.
  final Color? fill;

  /// Hoogte van het poppetje.
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Semantics(
      label: '${Presenter.daan.name}: $text',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          PresenterAvatar(presenter: Presenter.daan, size: size),
          const SizedBox(width: 4),
          Expanded(
            child: Padding(
              // De ballon hangt op ooghoogte, niet bij de voeten.
              padding: EdgeInsets.only(bottom: size * 0.34),
              child: CustomPaint(
                painter: _BubblePainter(
                  fill: fill ?? t.surface,
                  border: dark ? t.line : AssistjeDesign.ink,
                  radius: AssistjeDesign.of(context).fieldCorner,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    _BubblePainter.tail + 14,
                    12,
                    14,
                    13,
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      // Op een gekleurde ballon altijd inkt, ook in het
                      // donker.
                      color: fill == null ? t.ink : AssistjeDesign.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Een afgeronde ballon met links onderin een puntje.
class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.fill,
    required this.border,
    required this.radius,
  });

  final Color fill;
  final Color border;
  final double radius;

  /// Hoe ver het puntje uitsteekt.
  static const tail = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromLTRBR(
      tail,
      0,
      size.width,
      size.height,
      Radius.circular(radius),
    );
    final tip = size.height - 14;
    final outline = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      Path()
        ..moveTo(tail + 1, tip - 12)
        ..lineTo(0, tip + 4)
        ..lineTo(tail + 12, tip)
        ..close(),
    );
    canvas
      ..drawPath(outline, Paint()..color = fill)
      ..drawPath(
        outline,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.border != border ||
      oldDelegate.radius != radius;
}
