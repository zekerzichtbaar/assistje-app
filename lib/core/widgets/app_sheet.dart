import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_dialog.dart';
import 'close_keyboard.dart';
import 'presenter.dart';
import 'tap_area.dart';

/// Keeps a sheet with a half-filled form from vanishing on a swipe, a tap next
/// to it or the back button. The form sets [unsaved]; the sheet then stays and
/// asks first.
class SheetGuard {
  /// Whether the form holds something that is not saved yet.
  bool Function() unsaved = () => false;

  /// The answer to the question that is on screen now, if any.
  Future<Object?>? _question;

  /// The forms with a guard that are on screen now, the topmost last.
  static final _open = <_OpenForm>[];

  /// Clears the way for another screen: asks about every form with unsaved
  /// input, topmost first, and closes it once it is saved or thrown away.
  /// `false` = the user goes on with the form, and nothing else has changed.
  static Future<bool> leaveAll() async {
    while (true) {
      final form = _open.reversed.where((f) => f.mayLose).firstOrNull;
      if (form == null) return true;
      final guard = form.guard;
      final answer = await (guard._question ?? guard._ask(form.context()));
      if (_keeps(answer)) return false;
      form.close(answer == _Answer.discard ? null : answer);
      // Whoever opened the form may want to open something else now.
      await Future<void>.delayed(Duration.zero);
    }
  }

  static bool _keeps(Object? answer) =>
      answer == null || answer == _Answer.keep;

  /// `true` when nothing is lost, or when the user chose to throw it away.
  ///
  /// The form may finish saving while the question is open. It then closes what
  /// is on top, which is the question; [onFinished] gets its result, so the
  /// form itself still closes as saved.
  Future<bool> mayClose(
    BuildContext context, {
    void Function(Object result)? onFinished,
  }) async {
    if (!unsaved()) return true;
    if (_question != null) return false;
    final answer = await _ask(context);
    if (answer == _Answer.discard) return true;
    if (!_keeps(answer)) onFinished?.call(answer!);
    return false;
  }

  Future<Object?> _ask(BuildContext context) =>
      _question = _askOnce(context).whenComplete(() => _question = null);

  Future<Object?> _askOnce(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final answer = await askConfirm(
      context,
      title: l10n.scheduleDiscardTitle,
      message: l10n.scheduleDiscardBody,
      confirmLabel: l10n.scheduleDiscardConfirm,
      cancelLabel: l10n.scheduleDiscardBack,
      destructive: true,
      cancelKey: const ValueKey('sheet-discard-back'),
      confirmKey: const ValueKey('sheet-discard-ok'),
      confirmed: _Answer.discard,
      cancelled: _Answer.keep,
    );
    if (!_keeps(answer)) unsaved = () => false;
    return answer;
  }
}

enum _Answer { discard, keep }

/// One entry of [SheetGuard._open].
class _OpenForm {
  _OpenForm({
    required this.guard,
    required this.context,
    required this.isOpen,
    required this.close,
  });

  final SheetGuard guard;
  final BuildContext Function() context;
  final bool Function() isOpen;
  final void Function(Object? result) close;

  bool get mayLose => isOpen() && guard.unsaved();
}

/// Closes what lies on [navigator], from the top, until [stop] holds for the
/// route on top. Gives up at a route that refuses to go.
void closeDownTo(NavigatorState navigator, bool Function(Route<void>) stop) {
  Route<void>? top() {
    Route<void>? route;
    navigator.popUntil((r) {
      route = r;
      return true;
    });
    return route;
  }

  for (var route = top(); route != null && !stop(route); route = top()) {
    navigator.pop();
    if (identical(top(), route)) return;
  }
}

/// The same question for a form on a screen: the back button, the back swipe
/// and system back all ask first while there is something [unsaved].
class LeaveGuard extends StatefulWidget {
  const LeaveGuard({
    super.key,
    required this.guard,
    required this.unsaved,
    required this.fallback,
    this.busy = false,
    required this.child,
  });

  final SheetGuard guard;
  final bool unsaved;

  /// Where to go when there is nothing below this screen (opened by a link).
  final String fallback;

  /// Saving right now: going back does nothing.
  final bool busy;
  final Widget child;

  @override
  State<LeaveGuard> createState() => _LeaveGuardState();
}

class _LeaveGuardState extends State<LeaveGuard> {
  late final _form = _OpenForm(
    guard: widget.guard,
    context: () => context,
    isOpen: _isOpen,
    close: _close,
  );

  @override
  void initState() {
    super.initState();
    SheetGuard._open.add(_form);
  }

  @override
  void dispose() {
    SheetGuard._open.remove(_form);
    super.dispose();
  }

  bool _isOpen() {
    if (!mounted || !(ModalRoute.of(context)?.isActive ?? false)) return false;
    // Another tab keeps what you filled in, so there is nothing to ask there.
    return StatefulNavigationShell.maybeOf(context) == null ||
        TickerMode.getValuesNotifier(context).value.enabled;
  }

  void _close(Object? result) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.settings is! Page) {
      closeDownTo(route.navigator!, (r) => r == route);
      route.navigator!.pop(result);
    } else if (context.canPop()) {
      context.pop(result);
    } else {
      context.go(widget.fallback);
    }
  }

  Future<void> _ask() async {
    if (widget.busy) return;
    if (await widget.guard.mayClose(context, onFinished: _close)) _close(null);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !widget.unsaved,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_ask());
    },
    child: widget.child,
  );
}

/// A bottom sheet that consults its [guard] before it closes without a result.
/// Not a PopScope: swiping a sheet away pops without asking one.
class _GuardedSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _GuardedSheetRoute({
    required this.guard,
    required super.builder,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.backgroundColor,
    super.elevation,
    super.constraints,
    super.modalBarrierColor,
    super.isDismissible,
    super.enableDrag,
    super.useSafeArea,
  }) : super(isScrollControlled: true);

  final SheetGuard guard;

  late final _form = _OpenForm(
    guard: guard,
    context: () => navigator!.context,
    isOpen: () => isActive,
    close: _close,
  );

  @override
  void install() {
    super.install();
    SheetGuard._open.add(_form);
  }

  @override
  void dispose() {
    SheetGuard._open.remove(_form);
    super.dispose();
  }

  void _close(Object? result) {
    if (!isActive) return;
    closeDownTo(navigator!, (r) => r == this);
    navigator!.pop(result);
  }

  @override
  bool didPop(T? result) {
    // Closing with a result is the form's own doing (saved, or Cancel).
    if (result != null || !guard.unsaved()) return super.didPop(result);
    // The swipe may have moved the sheet out of view already.
    unawaited(controller?.forward());
    unawaited(_ask());
    return false;
  }

  Future<void> _ask() async {
    final navigator = this.navigator!;
    // Not during the pop itself: the navigator is still busy with it.
    await Future<void>.delayed(Duration.zero);
    if (!isActive || !navigator.mounted) return;
    if (await guard.mayClose(navigator.context, onFinished: _close)) {
      _close(null);
    }
  }
}

/// Opent een bottom sheet: greep, optionele titel/acties en inhoud, max. 88%
/// schermhoogte. Een sticker (bord Afmelden): wit met een inkrand rondom
/// behalve onderaan, ronding 28 en een zwarte greep.
///
/// - Omlaag slepen, op de greep of op de backdrop tikken sluit de sheet (tenzij
///   [isDismissible]/[enableDrag] uit staan).
/// - Safe-area-bewust: onderaan minstens de home-indicator-ruimte, en het
///   toetsenbord duwt de inhoud omhoog.
/// - [scrollable]: de inhoud scrolt binnen de sheet; titel en greep blijven staan.
/// - [above]: iets dat bóven de sheet staat en half over de bovenrand valt,
///   zoals Daan met zijn ballon. Niet zolang het toetsenbord open is (dan is de
///   ruimte voor het invoerveld).
///
/// - [guard]: vraagt eerst na als er iets ingevuld is dat nog niet bewaard is.
///
/// Geeft de waarde terug waarmee de sheet via `Navigator.pop` sloot.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
  List<Widget>? actions,
  Widget? above,
  bool scrollable = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = true,
  SheetGuard? guard,
}) {
  // Een sheet neemt het woord over: Daans kaartje (dat in de root-overlay
  // bóven elke route ligt) mag niet over de knoppen blijven hangen.
  hidePresenterNote();
  closeKeyboard();
  Widget sheet(BuildContext sheetContext) => AppSheet(
    title: title,
    actions: actions,
    above: above,
    scrollable: scrollable,
    child: Builder(builder: builder),
  );
  // What a screen reader says next to the sheet; Flutter's own word is "Scrim".
  final closeLabel = Localizations.of<AppLocalizations>(
    context,
    AppLocalizations,
  )?.close;
  const barrierColor = Color(0x66000000);
  const constraints = BoxConstraints(maxWidth: 640);
  if (guard != null) {
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    return navigator.push(
      _GuardedSheetRoute<T>(
        guard: guard,
        builder: sheet,
        capturedThemes: InheritedTheme.capture(
          from: context,
          to: navigator.context,
        ),
        barrierLabel: closeLabel,
        backgroundColor: Colors.transparent,
        elevation: 0,
        constraints: constraints,
        modalBarrierColor: barrierColor,
        isDismissible: isDismissible,
        enableDrag: enableDrag,
        useSafeArea: true,
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: barrierColor,
    barrierLabel: closeLabel,
    elevation: 0,
    constraints: constraints,
    builder: sheet,
  );
}

/// Het vlak van een sheet: greep, optionele titel/acties en inhoud.
///
/// Normaal via [showAppSheet]; los bruikbaar als je zelf een route bouwt.
class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.child,
    this.title,
    this.actions,
    this.above,
    this.scrollable = false,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 0),
  });

  final Widget child;
  final String? title;
  final List<Widget>? actions;

  /// Staat boven de sheet en valt er [aboveOverlap] over.
  final Widget? above;
  final bool scrollable;
  final EdgeInsets padding;

  /// Maximale hoogte als fractie van het scherm (PWA: `max-h-[88dvh]`);
  /// [above] telt mee.
  static const double maxHeightFactor = 0.88;

  /// Hoe ver [above] over de bovenrand valt (bord: `margin-bottom: -14px`).
  static const double aboveOverlap = 14;

  /// De ronding bovenaan (bord Afmelden).
  static const double stickerRadius = 28;

  /// De titel: Archivo Black, kleiner dan de 26 van het bord Afmelden zodat
  /// lange titels en acties ernaast ook passen.
  static const double stickerTitleSize = 20;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final mq = MediaQuery.of(context);
    final bottomSafe = mq.viewPadding.bottom > 20
        ? mq.viewPadding.bottom
        : 20.0;

    final header = <Widget>[
      // Room for the grabber, which lies behind the content (see below).
      const SizedBox(height: _grabberHeight + 16),
      if (title != null || (actions?.isNotEmpty ?? false))
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            children: [
              Expanded(
                child: title == null
                    ? const SizedBox.shrink()
                    : Text(
                        title!,
                        style: DesignType.wide(
                          fontSize: stickerTitleSize,
                          height: 1.1,
                          color: t.ink,
                        ),
                      ),
              ),
              ...?actions,
            ],
          ),
        ),
    ];

    // Het scrollvlak loopt door tot de rand van de sheet en neemt de zijmarge
    // zelf mee. Zo knipt het de harde schaduw van een sticker over de volle
    // breedte niet af, terwijl de inhoud op zijn plek blijft.
    final side = EdgeInsets.only(left: padding.left, right: padding.right);
    final wideScroll = scrollable;

    final body = scrollable
        ? Flexible(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                left: wideScroll ? side.left : 0,
                right: wideScroll ? side.right : 0,
                bottom: bottomSafe,
              ),
              child: child,
            ),
          )
        // Flexible: a child that scrolls by itself can keep a button in view
        // underneath.
        : Flexible(
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomSafe),
              child: child,
            ),
          );

    const stickerSide = BorderSide(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    );
    final sheet = DecoratedBox(
      key: const ValueKey('app-sheet-surface'),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(stickerRadius),
        ),
        border: const Border(
          top: stickerSide,
          left: stickerSide,
          right: stickerSide,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Behind the content: a control right below it keeps its own taps.
            Align(
              alignment: Alignment.topCenter,
              heightFactor: 1,
              child: _Grabber(top: padding.top),
            ),
            Padding(
              padding: wideScroll
                  ? EdgeInsets.only(top: padding.top, bottom: padding.bottom)
                  : padding,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wideScroll)
                    for (final part in header)
                      Padding(padding: side, child: part)
                  else
                    ...header,
                  body,
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final above = this.above;
    return GestureDetector(
      // Tapping beside a field closes the keyboard; the iPhone number pad has
      // no key for it.
      excludeFromSemantics: true,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Padding(
        // Toetsenbord duwt de sheet omhoog.
        padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                (mq.size.height - mq.viewInsets.bottom) * maxHeightFactor,
          ),
          child: above == null
              ? sheet
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Painted first, so the sheet covers the feet. Hidden while
                    // the keyboard is open. The Column itself must stay: another
                    // structure would rebuild the sheet and lose what you typed.
                    if (mq.viewInsets.bottom == 0)
                      Transform.translate(
                        key: const ValueKey('app-sheet-above'),
                        offset: const Offset(0, aboveOverlap),
                        child: above,
                      ),
                    Flexible(
                      key: const ValueKey('app-sheet-body'),
                      child: sheet,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

const double _grabberHeight = 6;

/// The black bar at the top. Swiping is not for everyone, so it is also a
/// "Sluiten" button: for a tap, a screen reader and the Tab key. It closes the
/// way a swipe does, so a [SheetGuard] still asks first.
class _Grabber extends StatelessWidget {
  const _Grabber({required this.top});

  /// Where the bar starts, below the edge of the sheet.
  final double top;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: Localizations.of<AppLocalizations>(context, AppLocalizations)?.close,
    child: TapArea(
      key: const ValueKey('app-sheet-grabber'),
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(Navigator.of(context).maybePop()),
      child: SizedBox(
        width: 88,
        height: 44,
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            width: 46,
            height: _grabberHeight,
            margin: EdgeInsets.only(top: top),
            decoration: BoxDecoration(
              color: AssistjeTokens.of(context).ink,
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
            ),
          ),
        ),
      ),
    ),
  );
}
