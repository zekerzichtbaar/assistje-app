import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import 'agreements_ui.dart';

/// "Introtekst": vrije tekst boven de afspraken. Leeg opslaan wist hem.
/// [onSave] doet het verzoek en geeft de fout terug; bij succes sluit de
/// sheet met `true`.
///
/// Daan legt bovenin uit wat de intro is (of zegt de fout, nooit twee Daans),
/// Opslaan is de hoofdknop van 52, Annuleren een witte stickerknop eronder.
Future<bool?> showIntroSheet(
  BuildContext context, {
  String? intro,
  required Future<Object?> Function(String intro) onSave,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    title: l10n.agreementsIntroTitle,
    scrollable: true,
    guard: guard,
    builder: (context) => IntroForm(intro: intro, onSave: onSave, guard: guard),
  );
}

class IntroForm extends StatefulWidget {
  const IntroForm({super.key, this.intro, required this.onSave, this.guard});

  final SheetGuard? guard;

  final String? intro;
  final Future<Object?> Function(String intro) onSave;

  @override
  State<IntroForm> createState() => _IntroFormState();
}

class _IntroFormState extends State<IntroForm> {
  late final _intro = TextEditingController(text: widget.intro ?? '');
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.guard?.unsaved = () => _intro.text != (widget.intro ?? '');
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSave(_intro.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    unawaited(Haptics.error());
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    final fieldError = agreementsFieldError(error, 'intro');

    return Column(
      key: const ValueKey('intro-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Eén Daan: de fout gaat voor de uitleg.
        if (error != null && fieldError == null)
          AgreementsFormError(
            agreementsErrorText(l10n, error),
            key: const ValueKey('intro-form-error'),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SettingsDaan(
              key: const ValueKey('intro-form-daan'),
              text: l10n.agreementsIntroDaan,
              inSheet: true,
            ),
          ),
        Semantics(
          label: l10n.agreementsIntroTitle,
          child: TextField(
            key: const ValueKey('intro-form-text'),
            controller: _intro,
            maxLength: 2000,
            minLines: 5,
            maxLines: 10,
            textCapitalization: TextCapitalization.sentences,
            buildCounter: nearLimitCounter,
            decoration: InputDecoration(
              hintText: l10n.agreementsIntroHint,
              hintMaxLines: 4,
              errorText: fieldError,
              errorStyle: SettingsHint.boardErrorStyle(context),
              errorMaxLines: 3,
            ),
          ),
        ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('intro-form-save'),
          label: l10n.agreementsSave,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}
