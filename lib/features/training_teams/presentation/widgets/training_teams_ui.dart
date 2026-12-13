import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/training_teams_models.dart';

/// Kleuren van één ploeg (`SIDES` in `lib/trainingTeams.ts`): een stip, tekst
/// en een zachte achtergrond (donker), of één stickerkleur (licht).
class SideStyle {
  const SideStyle(this.dot, this.text, this.soft, this.darkText, this.sticker);

  final Color dot;
  final Color text;
  final Color soft;
  final Color darkText;

  /// Licht: de kleur van de ploeg uit het stickervel (ijs, perzik, veld,
  /// lila, roze, zon), in dezelfde volgorde als de tinten van het web
  /// (blauw, oranje, groen, paars, roze, amber). Inkt erop haalt AA.
  final Color sticker;

  /// Zes kanten met een eigen kleur (donker: Tailwind blue/orange/emerald/
  /// violet/rose/amber), op volgorde van `sides`.
  static const List<SideStyle> palette = [
    SideStyle(
      Color(0xFF3B82F6),
      Color(0xFF1D4ED8),
      Color(0xFFEFF6FF),
      Color(0xFF93C5FD),
      AssistjeDesign.ice,
    ),
    SideStyle(
      Color(0xFFF97316),
      Color(0xFFC2410C),
      Color(0xFFFFF7ED),
      Color(0xFFFDBA74),
      AssistjeDesign.peach,
    ),
    SideStyle(
      Color(0xFF10B981),
      Color(0xFF047857),
      Color(0xFFECFDF5),
      Color(0xFF6EE7B7),
      AssistjeDesign.grass,
    ),
    SideStyle(
      Color(0xFF8B5CF6),
      Color(0xFF6D28D9),
      Color(0xFFF5F3FF),
      Color(0xFFC4B5FD),
      AssistjeDesign.lilac,
    ),
    SideStyle(
      Color(0xFFF43F5E),
      Color(0xFFBE123C),
      Color(0xFFFFF1F2),
      Color(0xFFFDA4AF),
      AssistjeDesign.chosenAbsent,
    ),
    // Amber 500/700/50/300.
    SideStyle(
      Color(0xFFF59E0B),
      Color(0xFFB45309),
      Color(0xFFFFFBEB),
      Color(0xFFFCD34D),
      AssistjeDesign.sun,
    ),
  ];

  /// De stijl van ploeg nummer [number] (1-based).
  static SideStyle of(int number) =>
      palette[(number - 1).clamp(0, palette.length - 1)];

  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// De stip (donker) of de stickerkleur (licht).
  Color dotOn(BuildContext context) => _dark(context) ? dot : sticker;

  /// Tekst op [softOn]: inkt in licht.
  Color textOn(BuildContext context) =>
      _dark(context) ? darkText : AssistjeDesign.ink;

  /// Het vlak van een knop of kaart van deze ploeg: in licht de
  /// stickerkleur zelf.
  Color softOn(BuildContext context) =>
      _dark(context) ? dot.withValues(alpha: 0.15) : sticker;
}

/// "Team n" voor ploeg [side].
String sideLabel(AppLocalizations l10n, TrainingTeams data, String side) =>
    l10n.trainingTeamsSideLabel(data.sideNumber(side));

/// Label en uitleg per basis.
(String, String) basisCopy(AppLocalizations l10n, TrainingBasis basis) =>
    switch (basis) {
      TrainingBasis.strength => (
        l10n.trainingTeamsBasisStrength,
        l10n.trainingTeamsBasisStrengthHint,
      ),
      TrainingBasis.points => (
        l10n.trainingTeamsBasisPoints,
        l10n.trainingTeamsBasisPointsHint,
      ),
      TrainingBasis.random => (
        l10n.trainingTeamsBasisRandom,
        l10n.trainingTeamsBasisRandomHint,
      ),
    };

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is,
/// anders een algemene melding.
String trainingTeamsErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      NetworkException() => l10n.errorNetwork,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };

/// Fouttoast (met trilling).
void showTrainingTeamsError(
  BuildContext context,
  Object? error, {
  String? title,
}) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title ?? l10n.trainingTeamsSaveFailed,
    message: trainingTeamsErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Succestoast (met trilling).
void showTrainingTeamsSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt bevestiging voor iets destructiefs — `true` als bevestigd.
Future<bool> confirmTrainingTeams(
  BuildContext context, {
  required String question,
  required String confirmLabel,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    message: question,
    confirmLabel: confirmLabel,
    cancelLabel: l10n.trainingTeamsCancel,
    destructive: true,
    cancelKey: const ValueKey('training-teams-confirm-cancel'),
    confirmKey: const ValueKey('training-teams-confirm-ok'),
  );
}

/// De ruimte opzij van het scherm: 18 in licht (zoals de borden), 12 in
/// donker.
double trainingSide(BuildContext context) =>
    AssistjeDesign.of(context).dark ? 12 : 18;

/// De ruimte tussen twee blokken: 14 in licht, 12 in donker.
double trainingGap(BuildContext context) =>
    AssistjeDesign.of(context).dark ? 12 : 14;

/// Kleine kop in een kaart (licht en donker): de smalle zwarte letter van
/// de agenda-sectiekoppen.
TextStyle trainingSmallHeading(BuildContext context) => DesignType.cond(
  fontSize: 12,
  color: AssistjeTokens.of(context).ink,
  height: 1.2,
  letterSpacing: 12 * 0.08,
);

/// Een keuze als sticker (licht): [EventChoiceSticker] met inkletter, een
/// tikvlak van minstens 44 en Semantics als knop. Tikbaar = schaduw; zonder
/// [onTap] ligt hij plat (alleen informatie, of uitgeschakeld).
class TrainingSticker extends StatelessWidget {
  const TrainingSticker({
    super.key,
    required this.child,
    required this.onTap,
    this.fill = Colors.white,
    this.radius = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.minHeight = 44,
    this.selected,
    this.lift = StickerLift.dot,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color fill;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double minHeight;

  /// Voor VoiceOver: `null` = geen keuze, alleen een knop.
  final bool? selected;
  final StickerLift lift;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: EventChoiceSticker(
      onTap: onTap,
      fill: fill,
      radius: radius,
      padding: padding,
      lift: lift,
      constraints: BoxConstraints(minHeight: minHeight),
      // Zo smal als de inhoud (in een Wrap), zo breed als de kolom (in een
      // uitgerekte Column), en altijd verticaal in het midden.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Flexible(child: child)],
      ),
    ),
  );
}

/// Daan met uitleg bovenin een sheet (licht); donker de gedempte regel van
/// altijd.
class TrainingSheetHint extends StatelessWidget {
  const TrainingSheetHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) {
      return SettingsDaan(text: text, inSheet: true);
    }
    return Text(
      text,
      style: TextStyle(fontSize: 14, color: AssistjeTokens.of(context).muted),
    );
  }
}

/// Een kaart met een kopregel en een icoon (`CardTitle` in de PWA).
///
/// Licht: een witte kaart met inkrand zónder schaduw (hij informeert; alleen
/// wat erin staat is tikbaar) en de kop in cond 14 hoofdletters in inkt,
/// zoals de sectiekoppen van het bord Profiel.
class TrainingCard extends StatelessWidget {
  const TrainingCard({
    super.key,
    required this.title,
    required this.glyph,
    required this.children,
    this.titleTrailing,
    this.glyphSize = 18,
  });

  final String title;
  final Widget? titleTrailing;
  final List<Widget> children;

  /// De getekende kop-icoon (`<Glyph name=…>`).
  final GlyphName glyph;
  final double glyphSize;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return AppCard(
      padding: EdgeInsets.zero,
      lifted: dark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Glyph(glyph, size: glyphSize),
                const SizedBox(width: 8),
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      dark ? title : title.toUpperCase(),
                      style: dark
                          ? TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: t.ink,
                            )
                          : SettingsSection.boardTitleStyle(),
                    ),
                  ),
                ),
                if (titleTrailing != null) ...[
                  const SizedBox(width: 6),
                  titleTrailing!,
                ],
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Welke stickerknop een [SoftButton] wordt
/// (`btn('primary' | 'secondary', 'sm')` in `lib/buttonStyles.ts`).
enum SoftSticker { primary, secondary }

/// Een kleine grijze knop met icoon (`bg-raised` in de PWA).
///
/// Met [sticker] wordt hij een stickerknop; zonder blijft hij de zachte knop (zoals de uitslagknoppen per ploeg op het web).
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.background,
    this.foreground,
    this.sticker,
    this.glyph,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? background;
  final Color? foreground;
  final SoftSticker? sticker;

  /// Getekend icoon in plaats van [icon] bij een stickerknop (17 pt, zoals
  /// "Iedereen gelijk").
  final GlyphName? glyph;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final sticker = this.sticker;
    if (sticker != null) {
      final primary = sticker == SoftSticker.primary;
      final fg = primary ? t.primaryContrast : t.ink;
      return AppButtonBase(
        label: label,
        onPressed: onPressed,
        background: primary ? t.primary : t.surface,
        foreground: fg,
        size: AppButtonSize.sm,
        icon: glyph != null
            ? Glyph(glyph!, size: 17)
            : icon == null
            ? null
            : PhosphorIcon(icon!, size: 15, color: fg),
      );
    }
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een tikbare sticker in [background] (wit, of de kleur van de
      // ploeg) met inkletter; de schaduw zegt "tik hier".
      return Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: TrainingSticker(
          onTap: onPressed,
          fill: background ?? Colors.white,
          radius: AssistjeDesign.buttonRadius,
          lift: StickerLift.button,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                PhosphorIcon(icon!, size: 15, color: AssistjeDesign.ink),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AssistjeDesign.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final fg = foreground ?? t.inkSoft;
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: background ?? t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            // Tikvlak minstens 44 pt hoog.
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    PhosphorIcon(icon!, size: 15, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Min/plus-knopje van de steppers.
class StepButton extends StatelessWidget {
  const StepButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een wit knopje van 44 met inkrand en de schaduw van een
      // rondje; uitgeschakeld plat en vaag.
      return Semantics(
        container: true,
        button: true,
        enabled: onPressed != null,
        label: semanticLabel,
        onTap: onPressed,
        excludeSemantics: true,
        child: Opacity(
          opacity: onPressed == null ? 0.3 : 1,
          child: EventChoiceSticker(
            onTap: onPressed,
            radius: 12,
            lift: StickerLift.dot,
            alignment: Alignment.center,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            child: PhosphorIcon(icon, size: 14, color: AssistjeDesign.ink),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      onTap: onPressed,
      excludeSemantics: true,
      child: Opacity(
        opacity: onPressed == null ? 0.3 : 1,
        child: Material(
          color: t.raised,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            // Tikvlak 44×44 pt (iOS-minimum).
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: PhosphorIcon(icon, size: 14, color: t.inkSoft),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Een tikbaar element met minstens 44 pt hoogte; [child] blijft links en
/// verticaal gecentreerd.
Widget minTapHeight(Widget child) => ConstrainedBox(
  constraints: const BoxConstraints(minHeight: 44),
  child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: child),
);
