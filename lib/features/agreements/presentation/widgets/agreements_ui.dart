import 'package:flutter/material.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is,
/// anders een algemene melding.
String agreementsErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      NetworkException() => l10n.errorNetwork,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };

/// De veldfout voor [field] uit een 422, of `null`.
String? agreementsFieldError(Object? error, String field) =>
    error is ValidationException ? error.fieldError(field) : null;

/// Een 422 met veldfouten hoort inline in het formulier; al het andere als
/// melding bovenin.
bool isAgreementsFieldError(Object? error, List<String> fields) =>
    error is ValidationException &&
    fields.any((field) => error.fieldError(field) != null);

/// Fouttoast (met trilling).
void showAgreementsError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: agreementsErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Succestoast (met trilling).
void showAgreementsSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt bevestiging voor verwijderen — `true` als bevestigd.
Future<bool> confirmAgreementsDelete(
  BuildContext context,
  String question,
) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    message: question,
    confirmLabel: l10n.agreementsDelete,
    cancelLabel: l10n.agreementsCancel,
    destructive: true,
    cancelKey: const ValueKey('agreements-delete-cancel'),
    confirmKey: const ValueKey('agreements-delete-confirm'),
  );
}

/// De tekening per categorie (`CATEGORY_ICON` in de PWA).
GlyphName agreementCategoryGlyph(String key) => switch (key) {
  'training' => GlyphName.muscle,
  'match' => GlyphName.football,
  'attendance' => GlyphName.agenda,
  'locker' => GlyphName.key,
  'gear' => GlyphName.shirt,
  'money' => GlyphName.coins,
  'conduct' => GlyphName.handshake,
  _ => GlyphName.scroll,
};

/// Een foutmelding bovenin een formulier. Licht: Daan zegt hem (klein,
/// links, stickervel regel 6); donker: rode tekst zoals altijd.
class AgreementsFormError extends StatelessWidget {
  const AgreementsFormError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: SettingsDaan(text: message, inSheet: true),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        message,
        style: const TextStyle(fontSize: 14, color: StatusColors.red600),
      ),
    );
  }
}

/// Een keuze als sticker (licht): wit met schaduw 2, gekozen zon-geel en
/// plat (het is al gekozen, zoals `SettingsOptionTile`). Minstens 44 hoog:
/// het tikvlak.
class AgreementsChoiceChip extends StatelessWidget {
  const AgreementsChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: EventChoiceSticker(
      onTap: selected ? null : onTap,
      fill: selected ? AssistjeDesign.sun : Colors.white,
      radius: 22,
      lift: StickerLift.dot,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      constraints: const BoxConstraints(minHeight: 44),
      // Verticaal in het midden, maar zo smal als het label.
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.25,
            color: AssistjeDesign.ink,
          ),
        ),
      ),
    ),
  );
}
