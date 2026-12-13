import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'presenter.dart';

/// Opent een bottom sheet: greep, optionele titel/acties en inhoud, max. 88%
/// schermhoogte. In licht een sticker (bord Afmelden): wit met een inkrand
/// rondom behalve onderaan, ronding 28 en een zwarte greep. In donker de
/// vorm van `BottomSheet.tsx` in de PWA (ronding 24, haarlijn, zachte
/// schaduw).
///
/// - Omlaag slepen of op de backdrop tikken sluit de sheet (tenzij
///   [isDismissible]/[enableDrag] uit staan).
/// - Safe-area-bewust: onderaan minstens de home-indicator-ruimte, en het
///   toetsenbord duwt de inhoud omhoog.
/// - [scrollable]: de inhoud scrolt binnen de sheet; titel en greep blijven staan.
/// - [above]: iets dat bóven de sheet staat en half over de bovenrand valt,
///   zoals Daan met zijn ballon. Alleen in licht, en niet zolang het
///   toetsenbord open is (dan is de ruimte voor het invoerveld).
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
}) {
  // Een sheet neemt het woord over: Daans kaartje (dat in de root-overlay
  // bóven elke route ligt) mag niet over de knoppen blijven hangen.
  hidePresenterNote();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x66000000),
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (sheetContext) => AppSheet(
      title: title,
      actions: actions,
      above: above,
      scrollable: scrollable,
      child: Builder(builder: builder),
    ),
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

  /// Staat boven de sheet en valt er [aboveOverlap] over (licht).
  final Widget? above;
  final bool scrollable;
  final EdgeInsets padding;

  /// Maximale hoogte als fractie van het scherm (PWA: `max-h-[88dvh]`);
  /// [above] telt mee.
  static const double maxHeightFactor = 0.88;

  /// Hoe ver [above] over de bovenrand valt (bord: `margin-bottom: -14px`).
  static const double aboveOverlap = 14;

  /// De ronding bovenaan in licht (bord Afmelden).
  static const double stickerRadius = 28;

  /// De titel in licht: Archivo Black, kleiner dan de 26 van het bord
  /// Afmelden zodat lange titels en acties ernaast ook passen.
  static const double stickerTitleSize = 20;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final mq = MediaQuery.of(context);
    final bottomSafe = mq.viewPadding.bottom > 20
        ? mq.viewPadding.bottom
        : 20.0;

    final header = <Widget>[
      // Greep: in licht een zwart staafje van 46×6, in donker h-1.5 w-10
      // bg-line.
      Center(
        child: Container(
          key: const ValueKey('app-sheet-grabber'),
          width: dark ? 40 : 46,
          height: 6,
          margin: EdgeInsets.only(bottom: dark ? 12 : 16),
          decoration: BoxDecoration(
            color: dark ? t.line : AssistjeDesign.ink,
            borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
          ),
        ),
      ),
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
                        style: dark
                            ? TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: t.ink,
                              )
                            : DesignType.wide(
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

    // Licht: het scrollvlak loopt door tot de rand van de sheet en neemt de
    // zijmarge zelf mee. Zo knipt het de harde schaduw van een sticker over
    // de volle breedte niet af, terwijl de inhoud op zijn plek blijft.
    final side = EdgeInsets.only(left: padding.left, right: padding.right);
    final wideScroll = scrollable && !dark;

    final body = scrollable
        ? Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: wideScroll ? side.left : 0,
                right: wideScroll ? side.right : 0,
                bottom: bottomSafe,
              ),
              child: child,
            ),
          )
        : Padding(
            padding: EdgeInsets.only(bottom: bottomSafe),
            child: child,
          );

    const stickerSide = BorderSide(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    );
    final sheet = DecoratedBox(
      key: const ValueKey('app-sheet-surface'),
      decoration: dark
          ? BoxDecoration(
              color: t.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AssistjeTokens.radius3xl),
              ),
              border: Border(top: BorderSide(color: t.surfaceHairline)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  offset: Offset(0, -8),
                  blurRadius: 28,
                ),
              ],
            )
          // Licht: een sticker die van onderen het scherm in schuift. Geen
          // schaduw: de sheet ligt al boven alles.
          : const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(stickerRadius),
              ),
              border: Border(
                top: stickerSide,
                left: stickerSide,
                right: stickerSide,
              ),
            ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: wideScroll
              ? EdgeInsets.only(top: padding.top, bottom: padding.bottom)
              : padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wideScroll)
                for (final part in header) Padding(padding: side, child: part)
              else
                ...header,
              body,
            ],
          ),
        ),
      ),
    );

    final above = dark || mq.viewInsets.bottom > 0 ? null : this.above;
    return Padding(
      // Toetsenbord duwt de sheet omhoog.
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (mq.size.height - mq.viewInsets.bottom) * maxHeightFactor,
        ),
        child: above == null
            ? sheet
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Eerst getekend, dus de sheet ligt over de voeten heen.
                  Transform.translate(
                    key: const ValueKey('app-sheet-above'),
                    offset: const Offset(0, aboveOverlap),
                    child: above,
                  ),
                  Flexible(child: sheet),
                ],
              ),
      ),
    );
  }
}
