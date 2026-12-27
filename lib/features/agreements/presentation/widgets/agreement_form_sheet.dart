import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/agreements_repository.dart';
import '../../data/models/agreements_models.dart';
import 'agreements_ui.dart';

const _fields = ['category', 'title', 'body'];

/// Afspraak toevoegen of (met [agreement]) wijzigen of verwijderen, zoals
/// `AgreementSheet.tsx`. [onSave]/[onDelete] doen het verzoek en geven de
/// fout terug; bij succes sluit de sheet met `true`.
///
/// Opzet (zoals de dienst- en boetesheets): een formulierfout zegt Daan
/// bovenin, labels in de smalle hoofdletter, de categorieën als stickers
/// (gekozen zon-geel), een stippellijn tussen categorie en tekst, veldfouten
/// klein onder het veld, Opslaan 52 hoog en daaronder Verwijderen (danger) of
/// Annuleren als witte stickerknop.
Future<bool?> showAgreementFormSheet(
  BuildContext context, {
  Agreement? agreement,
  required List<AgreementCategory> categories,
  required Future<Object?> Function(AgreementDraft draft) onSave,
  Future<Object?> Function()? onDelete,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    title: agreement == null
        ? l10n.agreementsFormTitleNew
        : l10n.agreementsFormTitleEdit,
    scrollable: true,
    guard: guard,
    builder: (context) => AgreementForm(
      agreement: agreement,
      categories: categories,
      onSave: onSave,
      onDelete: onDelete,
      guard: guard,
    ),
  );
}

class AgreementForm extends StatefulWidget {
  const AgreementForm({
    super.key,
    this.agreement,
    required this.categories,
    required this.onSave,
    this.onDelete,
    this.guard,
  });

  final SheetGuard? guard;

  final Agreement? agreement;
  final List<AgreementCategory> categories;
  final Future<Object?> Function(AgreementDraft draft) onSave;
  final Future<Object?> Function()? onDelete;

  @override
  State<AgreementForm> createState() => _AgreementFormState();
}

class _AgreementFormState extends State<AgreementForm> {
  late String _category =
      widget.agreement?.category ??
      (widget.categories.isEmpty ? 'other' : widget.categories.first.key);
  late final _title = TextEditingController(
    text: widget.agreement?.title ?? '',
  );
  late final _body = TextEditingController(text: widget.agreement?.body ?? '');
  bool _busy = false;
  bool _tried = false;
  Object? _error;
  final _titleKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final savedCategory = _category;
    widget.guard?.unsaved = () =>
        _title.text != (widget.agreement?.title ?? '') ||
        _body.text != (widget.agreement?.body ?? '') ||
        (widget.agreement != null && _category != savedCategory);
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _run(Future<Object?> Function() request) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await request();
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

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_title.text.trim().isEmpty) {
      showFirstFormError(_titleKey);
      return;
    }
    await _run(
      () => widget.onSave(
        AgreementDraft(
          category: _category,
          title: _title.text,
          body: _body.text,
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final onDelete = widget.onDelete;
    final agreement = widget.agreement;
    if (onDelete == null || agreement == null) return;
    final l10n = AppLocalizations.of(context);
    if (!await confirmAgreementsDelete(
      context,
      l10n.agreementsDeleteConfirm(agreement.title),
    )) {
      return;
    }
    await _run(onDelete);
  }

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    final isEdit = widget.agreement != null;
    final titleError =
        agreementsFieldError(error, 'title') ??
        (_tried && _title.text.trim().isEmpty
            ? l10n.agreementsFormTitleRequired
            : null);

    return Column(
      key: const ValueKey('agreement-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null && !isAgreementsFieldError(error, _fields))
          AgreementsFormError(
            agreementsErrorText(l10n, error),
            key: const ValueKey('agreement-form-error'),
          ),
        SettingsFieldLabel(l10n.agreementsFormCategory),
        Wrap(
          // Ruimte voor de schaduw van 2.
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in widget.categories)
              AgreementsChoiceChip(
                key: ValueKey('agreement-form-category-${category.key}'),
                label: category.label,
                selected: category.key == _category,
                onTap: _busy
                    ? null
                    : () {
                        Haptics.selection();
                        setState(() => _category = category.key);
                      },
              ),
          ],
        ),
        if (agreementsFieldError(error, 'category') case final message?)
          SettingsHint(message, error: true),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: StickerDivider(),
        ),
        SettingsFieldLabel(
          l10n.agreementsFormTitle,
          key: _titleKey,
          field: TextField(
            key: const ValueKey('agreement-form-title'),
            controller: _title,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            buildCounter: nearLimitCounter,
            decoration: InputDecoration(
              hintText: l10n.agreementsFormTitleHint,
              errorText: titleError,
              errorStyle: SettingsHint.boardErrorStyle(context),
              errorMaxLines: 3,
            ),
          ),
        ),
        const SizedBox(height: 14),
        SettingsFieldLabel(
          l10n.agreementsFormBody,
          field: TextField(
            key: const ValueKey('agreement-form-body'),
            controller: _body,
            maxLength: 2000,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            buildCounter: nearLimitCounter,
            decoration: InputDecoration(
              hintText: l10n.agreementsFormBodyHint,
              errorText: agreementsFieldError(error, 'body'),
              errorStyle: SettingsHint.boardErrorStyle(context),
              errorMaxLines: 3,
            ),
          ),
        ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('agreement-form-save'),
          label: isEdit ? l10n.agreementsSave : l10n.agreementsCreate,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
        const SizedBox(height: 10),
        if (widget.onDelete != null)
          DangerButton(
            key: const ValueKey('agreement-form-delete'),
            label: l10n.agreementsDelete,
            expand: true,
            onPressed: _busy ? null : _delete,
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
