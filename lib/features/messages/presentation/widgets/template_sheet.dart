import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/messages_models.dart';
import 'messages_ui.dart';

const _fields = ['title_template', 'body_template'];

/// De tekst van een automatische melding, zoals het uitklapblok van
/// `AutoSettingRow` in de PWA. De velden tonen wat er nu verstuurd wordt: de
/// eigen tekst, of anders de standaard, met eronder hoe dat binnenkomt. Leeg =
/// standaardtekst. [onSave] doet het verzoek en geeft de fout terug; bij
/// succes sluit de sheet met `true`.
///
/// Licht: een formulierfout zegt Daan bovenin, labels in de smalle
/// hoofdletter, veldfouten in `dangerText` 600, een stippellijn boven de
/// placeholders (witte stickers met schaduw 2), Bewaren 52 hoog en
/// terugdraaien als witte stickerknop. Donker: zoals het was.
Future<bool?> showTemplateSheet(
  BuildContext context, {
  required AutoMessageSetting setting,
  required Future<Object?> Function(String title, String body) onSave,
}) => showAppSheet<bool>(
  context: context,
  title: setting.label,
  scrollable: true,
  builder: (context) => TemplateForm(setting: setting, onSave: onSave),
);

class TemplateForm extends StatefulWidget {
  const TemplateForm({super.key, required this.setting, required this.onSave});

  final AutoMessageSetting setting;
  final Future<Object?> Function(String title, String body) onSave;

  @override
  State<TemplateForm> createState() => _TemplateFormState();
}

class _TemplateFormState extends State<TemplateForm> {
  late final _title = TextEditingController(
    text: widget.setting.effectiveTitle,
  );
  late final _body = TextEditingController(text: widget.setting.effectiveBody);
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();

  /// Het veld waar een placeholder in komt: het laatst gefocuste.
  late TextEditingController _target = _title;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _titleFocus.addListener(() {
      if (_titleFocus.hasFocus) _target = _title;
    });
    _bodyFocus.addListener(() {
      if (_bodyFocus.hasFocus) _target = _body;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _title.text != widget.setting.effectiveTitle ||
      _body.text != widget.setting.effectiveBody;

  /// Kent de server een standaardtekst? Oudere antwoorden hebben die niet.
  bool get _hasDefault => widget.setting.defaultTitle != null;

  bool get _isDefault =>
      _title.text == widget.setting.defaultTitle &&
      _body.text == widget.setting.defaultBody;

  String get _titleHint => _hasDefault
      ? widget.setting.defaultTitle!
      : AppLocalizations.of(context).messagesTemplateDefault;

  String get _bodyHint =>
      widget.setting.defaultBody ??
      AppLocalizations.of(context).messagesTemplateDefault;

  /// Voegt [token] in op de cursor van het actieve veld (of achteraan).
  void _insert(String token) {
    unawaited(Haptics.selection());
    final controller = _target;
    final value = controller.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    final text = value.text.replaceRange(start, end, token);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    setState(() {});
  }

  void _reset() {
    _title.text = widget.setting.effectiveTitle;
    _body.text = widget.setting.effectiveBody;
    setState(() => _error = null);
  }

  void _toDefault() {
    _title.text = widget.setting.defaultTitle ?? '';
    _body.text = widget.setting.defaultBody ?? '';
    setState(() => _error = null);
  }

  /// Het voorbeeld volgt de velden; een leeg veld toont de standaard.
  Widget _preview() => _TemplatePreview(
    title: widget.setting.preview(
      _title.text.trim().isEmpty ? _titleHint : _title.text,
    ),
    body: widget.setting.preview(
      _body.text.trim().isEmpty ? _bodyHint : _body.text,
    ),
  );

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSave(_title.text, _body.text);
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
    final t = AssistjeTokens.of(context);
    final error = _error;
    final tokens = widget.setting.placeholderTokens;

    return Column(
      key: const ValueKey('messages-template-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null && !isMessagesFieldError(error, _fields))
          MessagesFormError(
            messagesErrorText(l10n, error),
            key: const ValueKey('messages-template-error'),
          ),
        if (_hasDefault && _isDefault)
          Padding(
            key: const ValueKey('messages-template-is-default'),
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              l10n.messagesTemplateIsDefault,
              style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
            ),
          ),
        MessagesFieldLabel(l10n.messagesTemplateTitle),
        TextField(
          key: const ValueKey('messages-template-title'),
          controller: _title,
          focusNode: _titleFocus,
          enabled: !_busy,
          maxLength: 200,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            counterText: '',
            hintText: _titleHint,
            errorText: messagesFieldError(error, 'title_template'),
            errorStyle: SettingsHint.boardErrorStyle,
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 14),
        MessagesFieldLabel(l10n.messagesTemplateBody),
        TextField(
          key: const ValueKey('messages-template-body'),
          controller: _body,
          focusNode: _bodyFocus,
          enabled: !_busy,
          maxLength: 1000,
          minLines: 2,
          maxLines: 6,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            counterText: '',
            hintText: _bodyHint,
            errorText: messagesFieldError(error, 'body_template'),
            errorStyle: SettingsHint.boardErrorStyle,
            errorMaxLines: 3,
          ),
        ),
        if (tokens.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: StickerDivider(),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.messagesTemplatePlaceholders,
              style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
            ),
          ),
          Wrap(
            // Ruimte voor de schaduw van 2.
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final token in tokens)
                _TokenChip(
                  key: ValueKey('messages-template-token-$token'),
                  token: token,
                  onTap: _busy ? null : () => _insert(token),
                ),
            ],
          ),
        ],
        if (_hasDefault) ...[const SizedBox(height: 18), _preview()],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('messages-template-save'),
          label: l10n.messagesTemplateSave,
          loading: _busy,
          onPressed: _busy || !_dirty ? null : _save,
        ),
        if (_dirty) ...[
          const SizedBox(height: 10),
          SecondaryButton(
            key: const ValueKey('messages-template-reset'),
            label: l10n.messagesTemplateReset,
            expand: true,
            onPressed: _busy ? null : _reset,
          ),
        ],
        if (_hasDefault && !_isDefault) ...[
          const SizedBox(height: 10),
          SecondaryButton(
            key: const ValueKey('messages-template-to-default'),
            label: l10n.messagesTemplateToDefault,
            expand: true,
            onPressed: _busy ? null : _toDefault,
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final error = _error;
    final tokens = widget.setting.placeholderTokens;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null && !isMessagesFieldError(error, _fields))
          MessagesFormError(
            messagesErrorText(l10n, error),
            key: const ValueKey('messages-template-error'),
          ),
        if (_hasDefault && _isDefault)
          Padding(
            key: const ValueKey('messages-template-is-default'),
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              l10n.messagesTemplateIsDefault,
              style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
            ),
          ),
        MessagesFieldLabel(l10n.messagesTemplateTitle),
        TextField(
          key: const ValueKey('messages-template-title'),
          controller: _title,
          focusNode: _titleFocus,
          enabled: !_busy,
          maxLength: 200,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            counterText: '',
            hintText: _titleHint,
            errorText: messagesFieldError(error, 'title_template'),
          ),
        ),
        const SizedBox(height: 12),
        MessagesFieldLabel(l10n.messagesTemplateBody),
        TextField(
          key: const ValueKey('messages-template-body'),
          controller: _body,
          focusNode: _bodyFocus,
          enabled: !_busy,
          maxLength: 1000,
          minLines: 2,
          maxLines: 6,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            counterText: '',
            hintText: _bodyHint,
            errorText: messagesFieldError(error, 'body_template'),
          ),
        ),
        if (tokens.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.messagesTemplatePlaceholders,
            style: TextStyle(fontSize: 12, color: t.muted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final token in tokens)
                AppPill(
                  key: ValueKey('messages-template-token-$token'),
                  label: token,
                  onTap: _busy ? null : () => _insert(token),
                ),
            ],
          ),
        ],
        if (_hasDefault) ...[const SizedBox(height: 16), _preview()],
        const SizedBox(height: 16),
        PrimaryButton(
          key: const ValueKey('messages-template-save'),
          label: l10n.messagesTemplateSave,
          expand: true,
          loading: _busy,
          onPressed: _busy || !_dirty ? null : _save,
        ),
        const SizedBox(height: 8),
        if (_dirty)
          TextButton(
            key: const ValueKey('messages-template-reset'),
            onPressed: _busy ? null : _reset,
            style: TextButton.styleFrom(foregroundColor: t.muted),
            child: Text(l10n.messagesTemplateReset),
          ),
        if (_hasDefault && !_isDefault)
          TextButton(
            key: const ValueKey('messages-template-to-default'),
            onPressed: _busy ? null : _toDefault,
            style: TextButton.styleFrom(foregroundColor: t.muted),
            child: Text(l10n.messagesTemplateToDefault),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// De melding zoals hij op een telefoon binnenkomt, met voorbeeldgegevens.
class _TemplatePreview extends StatelessWidget {
  const _TemplatePreview({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Column(
      key: const ValueKey('messages-template-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MessagesFieldLabel(l10n.messagesTemplatePreview),
        DecoratedBox(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: dark ? t.line : AssistjeDesign.ink,
              width: dark ? 1 : 2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: t.inkSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.messagesTemplatePreviewHint,
          style: TextStyle(fontSize: 12, height: 1.35, color: t.muted),
        ),
      ],
    );
  }
}

/// Eén placeholder om in te voegen (licht): een witte sticker met schaduw 2,
/// minstens 44 hoog (het tikvlak).
class _TokenChip extends StatelessWidget {
  const _TokenChip({super.key, required this.token, required this.onTap});

  final String token;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: EventChoiceSticker(
      onTap: onTap,
      radius: 22,
      lift: StickerLift.dot,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      constraints: const BoxConstraints(minHeight: 44),
      // Verticaal in het midden, maar zo smal als de placeholder.
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          token,
          style: const TextStyle(
            fontSize: 14,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: AssistjeDesign.ink,
          ),
        ),
      ),
    ),
  );
}
