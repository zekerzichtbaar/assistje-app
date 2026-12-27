import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/duties_models.dart';

/// Amber voor "afgemeld" (Tailwind amber-600/400). Lokaal tot de core-
/// opruimslice `StatusColors` uitbreidt met amber/slate.
const Color dutiesAmber600 = StatusColors.amber600;
const Color dutiesAmber400 = StatusColors.amber400;

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is,
/// anders een algemene melding.
String dutiesErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  final ApiException e when e.message != null => e.message!,
  _ => l10n.errorGeneric,
};

/// De eerste veldfout uit een 422 voor één van [fields], of `null`.
String? dutiesFieldError(Object? error, List<String> fields) {
  if (error is! ValidationException) return null;
  for (final field in fields) {
    if (error.fieldError(field) case final message?) return message;
  }
  return null;
}

/// Een 422 met een veldfout die het formulier zelf toont (een van [fields]
/// of een veld dat met een van [prefixes] begint, zoals `dates.`).
bool isDutiesFieldError(
  Object? error,
  List<String> fields, {
  List<String> prefixes = const [],
}) =>
    error is ValidationException &&
    error.errors.keys.any(
      (key) => fields.contains(key) || prefixes.any(key.startsWith),
    );

/// Fouttoast (met trilling).
void showDutiesError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: dutiesErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Succestoast (met trilling).
void showDutiesSuccess(BuildContext context, String title, {String? message}) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    message: message,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt bevestiging — `true` als bevestigd. [confirmLabel] standaard
/// "Verwijderen" (rood).
Future<bool> confirmDuties(
  BuildContext context,
  String question, {
  String? confirmLabel,
  bool destructive = true,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    message: question,
    confirmLabel: confirmLabel ?? l10n.dutiesDelete,
    cancelLabel: l10n.dutiesCancel,
    destructive: destructive,
    cancelKey: const ValueKey('duties-confirm-cancel'),
    confirmKey: const ValueKey('duties-confirm-ok'),
  );
}

/// `2026-10-12` → `zo 12 okt` (zoals `formatDate` in de PWA).
String dutiesDateLabel(String iso) {
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  return DateFormat('EEE d MMM', 'nl').format(date).replaceAll('.', '');
}

/// `14:30:00` → `14:30`.
String dutiesTimeLabel(String time) =>
    time.length > 5 ? time.substring(0, 5) : time;

/// Het label van een persoon met zijn soort erachter (`memberLabel`).
String dutiesPersonLabel(AppLocalizations l10n, DutyPerson person) {
  final kind = dutiesKindLabel(l10n, person.kind);
  return kind == null ? person.name : '${person.name} ($kind)';
}

/// "staf"/"toeschouwer"/"gast", of `null` voor een speler.
String? dutiesKindLabel(AppLocalizations l10n, String? kind) => switch (kind) {
  'staff' => l10n.dutiesKindStaff,
  'spectator' => l10n.dutiesKindSpectator,
  'guest' => l10n.dutiesKindGuest,
  _ => null,
};

/// Een kaart met een kopregel (hoofdletters) met optioneel een teller en
/// knoppen rechts, zoals `CardTitle` in de PWA.
class DutiesCard extends StatelessWidget {
  const DutiesCard({
    super.key,
    required this.title,
    required this.child,
    this.count,
    this.icon,
    this.actions = const [],
  });

  final String title;
  final int? count;

  /// Optioneel icoon vóór de titel (het diensttype).
  final IconData? icon;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: title,
    count: count,
    icon: icon,
    trailing: actions.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: actions),
    child: child,
  );
}

/// De kop van een blok op het bord Diensten: het label in smalle hoofdletters
/// van 14, het aantal als zwart pilletje erachter en rechts de stickerknoppen,
/// 8 uit elkaar. `SectionLabel` blijft voor de andere schermen zoals hij is.
class DutiesSectionTitle extends StatelessWidget {
  const DutiesSectionTitle(
    this.title, {
    super.key,
    this.count,
    this.actions = const [],
  });

  final String title;
  final int? count;
  final List<Widget> actions;

  /// De letter van het label en het aantal.
  static TextStyle style(Color color) => DesignType.cond(
    fontSize: 14,
    color: color,
    height: 1.2,
    letterSpacing: 14 * 0.06,
  );

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    return Row(
      children: [
        const SizedBox(width: 4),
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              header: true,
              // Het pilletje loopt mee in de tekst: bij grote letters staat
              // het achter het laatste woord, niet rechts van het blok.
              child: Text.rich(
                TextSpan(
                  text: title.toUpperCase(),
                  children: [
                    if (count != null)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8),
                          child: DecoratedBox(
                            key: const ValueKey('duties-count'),
                            decoration: BoxDecoration(
                              color: AssistjeDesign.ink,
                              borderRadius: BorderRadius.circular(
                                AssistjeTokens.radiusFull,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                              ),
                              // `Text.rich` schaalt het pilletje al mee met
                              // de tekst; de cijfers zelf niet nog eens.
                              child: MediaQuery.withNoTextScaling(
                                child: Text(
                                  '$count',
                                  style: style(Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                style: style(AssistjeTokens.of(context).ink),
              ),
            ),
          ),
        ),
        for (final action in actions) ...[const SizedBox(width: 8), action],
      ],
    );
  }
}

/// Een stickerknop van het bord Diensten: een vlak in [fill] met inkrand 1,5 en
/// de harde schaduw van [lift], met een tikvlak van minstens 44 × 44 eromheen.
/// Het vlak zelf mag kleiner zijn (de 40 × 40 van wijzigen en verwijderen); het
/// tikvlak groeit, niet de sticker. Ingedrukt schuift hij in zijn schaduw;
/// uitgeschakeld is hij half doorzichtig en zonder schaduw. `StickerIconButton`
/// is altijd wit en 44.
class DutiesStickerButton extends StatefulWidget {
  const DutiesStickerButton({
    super.key,
    required this.label,
    required this.child,
    required this.onTap,
    this.fill,
    this.width,
    this.height = 44,
    this.radius = AssistjeDesign.buttonRadius,
    this.lift = StickerLift.button,
    this.padding = EdgeInsets.zero,
    this.tooltip = true,
  });

  /// Wat VoiceOver voorleest (en de tooltip bij lang indrukken).
  final String label;
  final Widget child;

  /// `null` = uitgeschakeld.
  final VoidCallback? onTap;

  /// Standaard het vlak van het thema (wit).
  final Color? fill;

  /// Vaste breedte van het vlak; zonder: zo breed als [child] en [padding].
  final double? width;

  /// De hoogte van het vlak; groeit mee als [child] hoger is (grote tekst).
  final double height;
  final double radius;
  final StickerLift lift;
  final EdgeInsetsGeometry padding;

  /// Lang indrukken toont [label]: voor knoppen met alleen een icoon.
  final bool tooltip;

  /// Het kleinste tikvlak (iOS).
  static const double minTap = 44;

  @override
  State<DutiesStickerButton> createState() => _DutiesStickerButtonState();
}

class _DutiesStickerButtonState extends State<DutiesStickerButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(DutiesStickerButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final enabled = widget.onTap != null;
    final pressed = _pressed && enabled;
    final offset = design.pressedOffset(widget.lift);
    final fill = widget.fill ?? design.chip;
    final face = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      width: widget.width,
      constraints: BoxConstraints(minHeight: widget.height),
      padding: widget.padding,
      transform: pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: pressed || !enabled ? const [] : design.shadow(widget.lift),
      ),
      child: Center(widthFactor: 1, heightFactor: 1, child: widget.child),
    );

    Widget button = Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.4,
          duration: const Duration(milliseconds: 150),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: DutiesStickerButton.minTap,
              minHeight: DutiesStickerButton.minTap,
            ),
            child: Center(widthFactor: 1, heightFactor: 1, child: face),
          ),
        ),
      ),
    );
    if (widget.tooltip) {
      button = Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return button;
  }
}

/// Klein label boven een formulierveld. Smalle hoofdletters van 12 in inkt, 6
/// boven het veld (zoals VAN/TOT in de vakantiesheet).
class DutiesFieldLabel extends StatelessWidget {
  const DutiesFieldLabel(this.text, {super.key});

  final String text;

  /// De letter van het label.
  static TextStyle boardStyle(BuildContext context) => DesignType.cond(
    fontSize: 12,
    color: AssistjeTokens.of(context).ink,
    height: 1.2,
    letterSpacing: 12 * 0.06,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text.toUpperCase(), style: boardStyle(context)),
    );
  }
}

/// Een foutmelding (bovenin een formulier of onder een veld). Een melding
/// bovenin komt uit Daans mond ([DutiesDaan]); onder een veld (`bottom: 0`)
/// blijft het een regel in `dangerText`.
class DutiesErrorText extends StatelessWidget {
  const DutiesErrorText(this.message, {super.key, this.bottom = 12});

  final String message;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final underField = bottom == 0;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom, top: underField ? 4 : 0),
      child: underField
          ? Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AssistjeDesign.of(context).danger,
              ),
            )
          : DutiesDaan(message),
    );
  }
}

/// Daan met een ballon in een dienstsheet: meldingen en uitleg in de sheet
/// komen uit zijn mond (stickervel, regel 6). Klein (64) en links, zodat hij in
/// de sheet past.
class DutiesDaan extends StatelessWidget {
  const DutiesDaan(this.text, {super.key});

  /// Hoe groot Daan in een sheet staat.
  static const double size = 64;

  final String text;

  @override
  Widget build(BuildContext context) =>
      DaanBubble(text: text, size: size, alignment: MainAxisAlignment.start);
}

/// Een lijst om aan te vinken (wie er staat, de leden van een groep). Een witte
/// kaart met inkrand zonder schaduw (hij toont alleen; de vakjes zijn de
/// knoppen) en stippellijnen tussen de regels.
class DutiesCheckList extends StatelessWidget {
  const DutiesCheckList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    const radius = BorderRadius.all(Radius.circular(AssistjeDesign.cardRadius));
    return Container(
      key: const ValueKey('duties-check-list'),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: AppCard.border(context),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: t.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const StickerDivider(indent: 14, endIndent: 14),
                child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "gedaan" als veldgroen labeltje met inkrand, zonder schaduw (het informeert
/// alleen). Op het dienstenoverzicht en op het bord van de trainer.
class DutiesDoneTag extends StatelessWidget {
  const DutiesDoneTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('duty-overview-done'),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(
      color: AssistjeDesign.grass,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          PhosphorIconsBold.check,
          size: 12,
          color: AssistjeDesign.ink,
        ),
        const SizedBox(width: 3),
        Text(
          AppLocalizations.of(context).dutiesDone.toUpperCase(),
          style: DesignType.cond(
            fontSize: 11,
            color: AssistjeDesign.ink,
            height: 1.2,
            letterSpacing: 11 * 0.06,
          ),
        ),
      ],
    ),
  );
}

/// Het datumblok van een beurt (zoals op het bord Diensten). 52 breed, inkrand,
/// ronding 10; een band in [band] met de weekdag (smal 11), het dagcijfer in
/// Archivo Black 20 en de maand (12) eronder. Grote tekst krimpt binnen het
/// blok. VoiceOver leest de datum als "zo 8 nov".
///
/// Op `/duties` met een zon-gele band, op `/duties/overview` met perzik.
class DutiesDateBlock extends StatelessWidget {
  const DutiesDateBlock({
    super.key,
    required this.date,
    this.band = AssistjeDesign.sun,
  });

  final DateTime date;
  final Color band;

  @override
  Widget build(BuildContext context) {
    Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
    final iso =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    return Semantics(
      label: dutiesDateLabel(iso),
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('duties-date-block'),
        width: 52,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              key: const ValueKey('duties-date-block-band'),
              padding: const EdgeInsets.symmetric(vertical: 1),
              decoration: BoxDecoration(
                color: band,
                border: const Border(
                  bottom: BorderSide(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                ),
              ),
              child: fit(
                Text(
                  DateTile.weekdayLabel(date).toUpperCase(),
                  style: DesignType.cond(
                    fontSize: 11,
                    color: AssistjeDesign.ink,
                    height: 1.2,
                    letterSpacing: 11 * 0.06,
                  ),
                ),
              ),
            ),
            fit(
              Text(
                '${date.day}',
                style: DesignType.wide(
                  fontSize: 20,
                  color: AssistjeDesign.ink,
                  height: 1.15,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: fit(
                Text(
                  DateTile.monthLabel(date),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AssistjeDesign.ink,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
