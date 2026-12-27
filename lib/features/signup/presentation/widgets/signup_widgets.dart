import 'package:flutter/material.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../../../core/widgets/sticker_progress_bar.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';

/// Een e-mailadres dat er als een e-mailadres uitziet (de server
/// valideert het echt).
final RegExp signupEmailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// De tekst voor een fout op het aanmeldscherm. Een Nederlandse zin van de
/// server (422) gaat voor; verbinding, 429 en 5xx krijgen eigen copy.
String signupErrorText(AppLocalizations l10n, Object error) {
  return switch (error) {
    NetworkException() => l10n.signupNetworkError,
    ThrottledException() => l10n.signupThrottled,
    ServerException() => l10n.signupGenericError,
    ApiException(:final message?) when message.isNotEmpty => message,
    _ => l10n.signupGenericError,
  };
}

/// De ISO-weekdagen (1 = maandag) als `(kort, voluit)`.
List<(String, String)> signupDays(AppLocalizations l10n) => [
  (l10n.signupDayShortMon, l10n.signupDayMon),
  (l10n.signupDayShortTue, l10n.signupDayTue),
  (l10n.signupDayShortWed, l10n.signupDayWed),
  (l10n.signupDayShortThu, l10n.signupDayThu),
  (l10n.signupDayShortFri, l10n.signupDayFri),
  (l10n.signupDayShortSat, l10n.signupDaySat),
  (l10n.signupDayShortSun, l10n.signupDaySun),
];

/// Kop van een stap: optioneel een regel erboven (de clubnaam), de vraag
/// met een uitleg eronder, en wat Daan bij deze stap zegt.
class SignupHeading extends StatelessWidget {
  const SignupHeading({
    required this.title,
    this.text,
    this.eyebrow,
    this.daan,
    super.key,
  });

  final String title;

  /// De uitleg onder de vraag (Figtree, `inkSoft`).
  final String? text;
  final String? eyebrow;

  /// Wat Daan bij deze stap zegt: een Daan-notitie onder de kop (regel 6).
  final String? daan;

  @override
  Widget build(BuildContext context) {
    final eyebrow = this.eyebrow;
    final text = this.text;
    final daan = this.daan;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (eyebrow != null && eyebrow.isNotEmpty) ...[
          Text(
            eyebrow,
            key: const Key('signup-eyebrow'),
            style: const TextStyle(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: DoorBoardColors.inkSoft,
            ),
          ),
          const SizedBox(height: 4),
        ],
        DoorBoardHeading(
          title: title,
          text: text == null || text.isEmpty ? null : text,
        ),
        if (daan != null && daan.isNotEmpty) ...[
          const SizedBox(height: DoorBoardCard.gap),
          DoorBoardNote(key: const ValueKey('signup-daan'), text: daan),
        ],
      ],
    );
  }
}

/// "STAP 2 VAN 5" met een stickerbalk in veldgroen.
class SignupProgress extends StatelessWidget {
  const SignupProgress({
    required this.step,
    required this.total,
    this.from = 0,
    super.key,
  });

  /// The step you came from: the bar grows from there.
  final int from;

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = l10n.signupProgress(step, total);
    return Column(
      key: const Key('signup-progress'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label.toUpperCase(),
          semanticsLabel: label,
          style: DesignType.cond(
            fontSize: 13,
            color: AssistjeDesign.ink,
            letterSpacing: 13 * 0.06,
          ),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: StickerBar(
            height: 10,
            from: step == 0 ? 0 : from / step,
            parts: [(total == 0 ? 0 : step / total, AssistjeDesign.grass)],
          ),
        ),
      ],
    );
  }
}

/// Een veld van de deur: het label (cond) erboven, crème met inkrand, en
/// een fout eronder als Daan-notitie (geen rode rand). [fieldKey] staat op
/// het [TextField].
class SignupField extends StatelessWidget {
  const SignupField({
    required this.fieldKey,
    required this.controller,
    required this.label,
    this.hint,
    this.error,
    this.autofocus = false,
    this.focusNode,
    this.keyboardType,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.maxLength,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.invalid,
    this.textInputAction,
    this.suffix,
    super.key,
  }) : assert(invalid == null || focusNode != null);

  final Key fieldKey;
  final TextEditingController controller;
  final String label;

  /// Een voorbeeld in het lege veld.
  final String? hint;
  final String? error;
  final bool autofocus;

  /// Van het scherm, zodat het de focus kan zetten: bij binnenkomen van een
  /// stap, met Volgende en bij een fout van de server.
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final bool autocorrect;
  final bool enableSuggestions;
  final int? maxLength;

  /// Grows with the text up to this many lines.
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Empty callback = the keyboard stays open after the action key, for a
  /// field whose [onSubmitted] moves on to the next one.
  final VoidCallback? onEditingComplete;

  /// Like [error], but only shown once you left the field: nobody wants to
  /// hear that an address is wrong while still typing it.
  final String? invalid;
  final TextInputAction? textInputAction;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    final hint = this.hint;
    final error = this.error;
    // Altijd een kolom: verschijnt de fout, dan blijft het veld (en de
    // focus) staan.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DoorBoardField(
          label: label,
          field: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => TextField(
              key: fieldKey,
              controller: controller,
              autofocus: autofocus,
              focusNode: focusNode,
              keyboardType: keyboardType,
              autofillHints: autofillHints,
              textCapitalization: textCapitalization,
              autocorrect: autocorrect,
              enableSuggestions: enableSuggestions,
              maxLength: maxLength,
              minLines: 1,
              maxLines: maxLines,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              onEditingComplete: onEditingComplete,
              textInputAction: textInputAction,
              style: doorBoardInputStyle,
              cursorColor: AssistjeDesign.ink,
              // Leeg: de vraag erboven blijft in beeld. Zodra je typt schuift
              // de knop eronder boven het toetsenbord. Boven: het label.
              scrollPadding: EdgeInsets.fromLTRB(
                20,
                56,
                20,
                controller.text.isEmpty ? 24 : doorBoardButtonRoom(context),
              ),
              decoration: doorBoardInputDecoration(
                hint: hint == null || hint.isEmpty ? null : hint,
              ).copyWith(suffixIcon: suffix),
            ),
          ),
        ),
        if (error != null)
          _note(error)
        else if (invalid case final invalid?)
          ListenableBuilder(
            listenable: focusNode!,
            builder: (context, _) =>
                focusNode!.hasFocus ? const SizedBox.shrink() : _note(invalid),
          ),
      ],
    );
  }

  static Widget _note(String text) => Padding(
    padding: const EdgeInsets.only(top: DoorBoardCard.gap),
    child: DoorBoardNote(text: text, error: true),
  );
}

/// Zet de focus op [node] zodra de route-overgang van [context] klaar is
/// en het frame staat. Niet `autofocus`: tijdens de overgang ruimt het
/// vorige scherm (met zijn AutofillGroup) nog op en sluit dan de
/// toetsenbordverbinding, zodat het toetsenbord meteen weer dichtklapt
/// (zoals bij de inlogcode). [mounted] zegt of het scherm er nog is.
void focusWhenSettled(
  BuildContext context,
  FocusNode node, {
  required bool Function() mounted,
}) {
  void focus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted() && node.context != null && !node.hasFocus) {
      node.requestFocus();
    }
  });
  final animation = ModalRoute.of(context)?.animation;
  if (animation == null || animation.isCompleted) {
    focus();
    return;
  }
  late final AnimationStatusListener listener;
  listener = (status) {
    if (status != AnimationStatus.completed) return;
    animation.removeStatusListener(listener);
    focus();
  };
  animation.addStatusListener(listener);
}

/// Het logo van een club in een vast vak; zonder logo de beginletter in een
/// crème rondje met inkrand.
class SignupClubMark extends StatelessWidget {
  const SignupClubMark({
    required this.name,
    this.logoUrl,
    this.size = 40,
    super.key,
  });

  final String name;
  final String? logoUrl;
  final double size;

  static final RegExp _prefix = RegExp(
    r'^(v\.?v\.?|s\.?v\.?|fc|de)\s+',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final initial = name.replaceFirst(_prefix, '').trim();
    final letter = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * 0.18),
      decoration: BoxDecoration(
        color: DoorBoardColors.input,
        shape: BoxShape.circle,
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      // De letter groeit niet mee met grote tekst: hij past in het rondje.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          initial.isEmpty ? '' : initial.characters.first.toUpperCase(),
          style: DesignType.wide(
            fontSize: size * 0.4,
            height: 1,
            color: AssistjeDesign.ink,
          ),
        ),
      ),
    );
    final url = logoUrl;
    // Het logo zegt niets wat de naam ernaast niet al zegt.
    return ExcludeSemantics(
      child: url == null || url.isEmpty
          ? letter
          : SizedBox.square(
              dimension: size,
              child: NetworkLogo(url, fallback: letter),
            ),
    );
  }
}
