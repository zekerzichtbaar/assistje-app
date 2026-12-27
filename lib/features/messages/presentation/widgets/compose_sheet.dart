import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/widgets/close_keyboard.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/messages_repository.dart';
import '../../data/models/messages_models.dart';
import 'messages_ui.dart';

const _fields = ['title', 'body', 'url'];

/// Waarde in de keuzelijst voor "ik typ zelf een link" (zoals `OWN_LINK` in
/// de PWA); het dubbele-punt-voorvoegsel botst nooit met een echt pad.
const _ownLink = '::own';
const _noLink = '';

const titleMaxLength = 120;
const bodyMaxLength = 1000;

/// Nieuw bericht schrijven en (na bevestiging) versturen, zoals het formulier
/// op `Trainer/Messages/Index` in de PWA. [onSend] doet het verzoek en geeft
/// de fout terug; bij succes sluit de sheet met `true`. Met
/// [spectatorsCount] > 0 staat er een schakelaar "Ook naar toeschouwers"
/// (standaard uit).
///
/// Opzet (zoals de dienst- en boetesheets): een formulierfout zegt Daan
/// bovenin, labels in de smalle hoofdletter, stippellijnen tussen tekst, link
/// en toeschouwers, veldfouten in `dangerText` 600, de toeschouwers als crème
/// vlak met schakelaar ([SettingsToggleRow]), Versturen 52 hoog en Annuleren
/// als witte stickerknop. De bevestiging is de bevestigsheet uit de core (al
/// een sticker).
Future<bool?> showComposeSheet(
  BuildContext context, {
  required List<LinkTargetGroup> linkTargets,
  required Future<Object?> Function(MessageDraft draft) onSend,
  int spectatorsCount = 0,
  MessagesMissing missing = const MessagesMissing(),
}) {
  final guard = SheetGuard();
  final l10n = AppLocalizations.of(context);
  return showAppSheet<bool>(
    context: context,
    title: l10n.messagesComposeSheetTitle,
    scrollable: true,
    guard: guard,
    builder: (context) => ComposeMessageForm(
      linkTargets: linkTargets,
      spectatorsCount: spectatorsCount,
      missing: missing,
      guard: guard,
      onSend: onSend,
    ),
  );
}

class ComposeMessageForm extends StatefulWidget {
  const ComposeMessageForm({
    super.key,
    required this.linkTargets,
    required this.onSend,
    this.spectatorsCount = 0,
    this.missing = const MessagesMissing(),
    this.guard,
  });

  final SheetGuard? guard;

  /// Who will not get this message.
  final MessagesMissing missing;

  final List<LinkTargetGroup> linkTargets;
  final int spectatorsCount;
  final Future<Object?> Function(MessageDraft draft) onSend;

  @override
  State<ComposeMessageForm> createState() => _ComposeMessageFormState();
}

class _ComposeMessageFormState extends State<ComposeMessageForm> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _ownUrl = TextEditingController();
  final _titleKey = GlobalKey();
  final _bodyKey = GlobalKey();
  String _choice = _noLink;
  bool _includeSpectators = false;
  bool _busy = false;
  bool _tried = false;
  Object? _error;

  /// One per form: the very same message can be sent again on purpose.
  final _onceKey = newOnceKey();

  @override
  void initState() {
    super.initState();
    widget.guard?.unsaved = () =>
        _title.text.trim().isNotEmpty ||
        _body.text.trim().isNotEmpty ||
        _ownUrl.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _ownUrl.dispose();
    super.dispose();
  }

  String? get _url => switch (_choice) {
    _noLink => null,
    _ownLink => _ownUrl.text,
    final value => value,
  };

  /// Alleen aan te zetten als het team toeschouwers heeft.
  bool get _withSpectators => _includeSpectators && widget.spectatorsCount > 0;

  Future<bool> _confirm() async {
    final l10n = AppLocalizations.of(context);
    return showConfirmDialog(
      context,
      message: _withSpectators
          ? l10n.messagesSendConfirmWithSpectators
          : l10n.messagesSendConfirm,
      confirmLabel: l10n.messagesSendConfirmOk,
      cancelLabel: l10n.messagesCancel,
      cancelKey: const ValueKey('messages-confirm-cancel'),
      confirmKey: const ValueKey('messages-confirm-send'),
    );
  }

  Future<void> _send() async {
    setState(() => _tried = true);
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      showFirstFormError(_title.text.trim().isEmpty ? _titleKey : _bodyKey);
      return;
    }
    closeKeyboard();
    if (!await _confirm() || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSend(
      MessageDraft(
        title: _title.text,
        body: _body.text,
        url: _url,
        includeSpectators: _withSpectators,
        onceKey: _onceKey,
      ),
    );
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

  List<AppSelectOption<String>> _linkOptions() {
    final l10n = AppLocalizations.of(context);
    final seen = <String>{_noLink, _ownLink};
    return [
      AppSelectOption(value: _noLink, label: l10n.messagesLinkNone),
      for (final group in widget.linkTargets)
        for (final option in group.options)
          if (seen.add(option.value))
            AppSelectOption(
              value: option.value,
              label: option.label,
              section: group.label,
            ),
      AppSelectOption(value: _ownLink, label: l10n.messagesLinkOwn),
    ];
  }

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    const divider = Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: StickerDivider(),
    );

    return Column(
      key: const ValueKey('messages-compose-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null && !isMessagesFieldError(error, _fields))
          MessagesFormError(
            messagesErrorText(l10n, error),
            key: const ValueKey('messages-compose-error'),
          ),
        MessagesFieldLabel(
          l10n.messagesFieldTitle,
          key: _titleKey,
          field: TextField(
            key: const ValueKey('messages-compose-title'),
            controller: _title,
            enabled: !_busy,
            maxLength: titleMaxLength,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              counterText: '',
              hintText: l10n.messagesFieldTitleHint,
              errorText:
                  messagesFieldError(error, 'title') ??
                  (_tried && _title.text.trim().isEmpty
                      ? l10n.messagesFieldTitleRequired
                      : null),
              errorStyle: SettingsHint.boardErrorStyle(context),
              errorMaxLines: 3,
            ),
          ),
        ),
        const SizedBox(height: 14),
        MessagesFieldLabel(
          l10n.messagesFieldBody,
          key: _bodyKey,
          field: TextField(
            key: const ValueKey('messages-compose-body'),
            controller: _body,
            enabled: !_busy,
            maxLength: bodyMaxLength,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              counterText: l10n.messagesBodyCounter(_body.text.length),
              hintText: l10n.messagesFieldBodyHint,
              errorText:
                  messagesFieldError(error, 'body') ??
                  (_tried && _body.text.trim().isEmpty
                      ? l10n.messagesFieldBodyRequired
                      : null),
              errorStyle: SettingsHint.boardErrorStyle(context),
              errorMaxLines: 3,
            ),
          ),
        ),
        divider,
        MessagesFieldLabel(
          l10n.messagesFieldLink,
          field: AppSelectField<String>(
            key: const ValueKey('messages-compose-link'),
            value: _choice,
            sheetTitle: l10n.messagesFieldLink,
            options: _linkOptions(),
            onChanged: _busy
                ? null
                : (value) => setState(() => _choice = value),
            errorText: _choice == _ownLink
                ? null
                : messagesFieldError(error, 'url'),
          ),
        ),
        if (_choice == _ownLink) ...[
          const SizedBox(height: 10),
          Semantics(
            label: l10n.messagesLinkOwn,
            child: TextField(
              key: const ValueKey('messages-compose-own-url'),
              controller: _ownUrl,
              enabled: !_busy,
              maxLength: 255,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                counterText: '',
                hintText: l10n.messagesLinkOwnHint,
                errorText: messagesFieldError(error, 'url'),
                errorStyle: SettingsHint.boardErrorStyle(context),
                errorMaxLines: 3,
              ),
            ),
          ),
        ],
        if (widget.spectatorsCount > 0) ...[
          divider,
          SettingsToggleRow(
            switchKey: const ValueKey('messages-compose-spectators'),
            inset: true,
            title: l10n.messagesIncludeSpectators,
            subtitle: l10n.messagesSpectatorsCount(widget.spectatorsCount),
            value: _includeSpectators,
            onChanged: _busy
                ? null
                : (value) {
                    unawaited(Haptics.selection());
                    setState(() => _includeSpectators = value);
                  },
          ),
        ],
        if (widget.missing.withoutAccount.length case final count
            when count > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SettingsHint(
              l10n.messagesMissWithoutAccount(count),
              key: const ValueKey('messages-compose-missing'),
            ),
          ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('messages-compose-send'),
          label: _withSpectators
              ? l10n.messagesSendWithSpectators
              : l10n.messagesSend,
          loading: _busy,
          onPressed: _busy ? null : _send,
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
