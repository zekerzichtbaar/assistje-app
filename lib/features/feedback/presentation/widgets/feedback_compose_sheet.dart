import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/close_keyboard.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/feedback_image_picker.dart';
import '../../data/feedback_repository.dart';
import '../../data/models/feedback_models.dart';
import 'feedback_ui.dart';

const _fields = ['body', 'kind', 'image'];

const feedbackBodyMinLength = 3;
const feedbackBodyMaxLength = 2000;

/// Nieuwe melding maken, zoals de sheet "Wat is er?" op `Feedback/Index` in
/// de PWA. [onSubmit] doet het verzoek en geeft de fout terug; bij succes
/// sluit de sheet met `true`.
///
/// Opzet (zoals de dienst- en boetesheets): een formulierfout zegt Daan
/// bovenin; de etiketten als stickers met hun tekening (gekozen zon-geel, tik
/// nog eens = uit, dus ook gekozen met schaduw); stippellijnen tussen etiket,
/// tekst en afbeelding; de uitleg klein onder het veld; veldfouten in
/// `dangerText` 600; Versturen 52 hoog en Annuleren als witte stickerknop.
Future<bool?> showFeedbackComposeSheet(
  BuildContext context, {
  required FeedbackImagePicker picker,
  required Future<Object?> Function(FeedbackDraft draft) onSubmit,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    title: l10n.feedbackSheetTitle,
    scrollable: true,
    guard: guard,
    builder: (context) =>
        FeedbackComposeForm(picker: picker, onSubmit: onSubmit, guard: guard),
  );
}

class FeedbackComposeForm extends StatefulWidget {
  const FeedbackComposeForm({
    super.key,
    required this.picker,
    required this.onSubmit,
    this.guard,
  });

  final SheetGuard? guard;

  final FeedbackImagePicker picker;
  final Future<Object?> Function(FeedbackDraft draft) onSubmit;

  @override
  State<FeedbackComposeForm> createState() => _FeedbackComposeFormState();
}

class _FeedbackComposeFormState extends State<FeedbackComposeForm> {
  final _body = TextEditingController();
  FeedbackKind? _kind;
  PickedFeedbackImage? _image;

  /// Fout bij het kiezen (te groot, verkeerd type): lokaal, vóór de server.
  String? _imageProblem;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.guard?.unsaved = () =>
        _body.text.trim().isNotEmpty || _image != null;
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  bool get _canSend =>
      !_busy && _body.text.trim().length >= feedbackBodyMinLength;

  Future<void> _pickImage() async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    PickedFeedbackImage? picked;
    try {
      picked = await widget.picker.pick();
    } on Object {
      if (mounted) setState(() => _imageProblem = l10n.feedbackImagePickError);
      return;
    }
    if (picked == null || !mounted) return;
    setState(() {
      if (!picked!.hasAllowedType) {
        _image = null;
        _imageProblem = l10n.feedbackImageWrongType;
      } else if (picked.isTooLarge) {
        _image = null;
        _imageProblem = l10n.feedbackImageTooLarge;
      } else {
        _image = picked;
        _imageProblem = null;
      }
    });
  }

  Future<void> _send() async {
    if (!_canSend) return;
    closeKeyboard();
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(
      FeedbackDraft(body: _body.text, kind: _kind, image: _image),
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

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    final imageError = _imageProblem ?? feedbackFieldError(error, 'image');
    const divider = Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: StickerDivider(),
    );

    return Column(
      key: const ValueKey('feedback-compose-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null && !isFeedbackFieldError(error, _fields))
          FeedbackFormError(
            feedbackErrorText(l10n, error),
            key: const ValueKey('feedback-compose-error'),
          ),
        // Etiket is optioneel: de drempel moet zo laag mogelijk blijven.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _BoardKindOption(
                key: const ValueKey('feedback-kind-issue'),
                label: l10n.feedbackKindIssue,
                glyph: GlyphName.oops,
                selected: _kind == FeedbackKind.issue,
                onTap: _busy ? null : () => _toggleKind(FeedbackKind.issue),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _BoardKindOption(
                key: const ValueKey('feedback-kind-idea'),
                label: l10n.feedbackKindIdea,
                glyph: GlyphName.lightbulb,
                selected: _kind == FeedbackKind.idea,
                onTap: _busy ? null : () => _toggleKind(FeedbackKind.idea),
              ),
            ),
          ],
        ),
        if (feedbackFieldError(error, 'kind') case final kindError?)
          SettingsHint(kindError, error: true),
        divider,
        HintNamedField(
          name: l10n.feedbackBodyHint,
          controller: _body,
          field: TextField(
            key: const ValueKey('feedback-compose-body'),
            controller: _body,
            enabled: !_busy,
            autofocus: true,
            maxLength: feedbackBodyMaxLength,
            minLines: 4,
            maxLines: 10,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            buildCounter: nearLimitCounter,
            decoration: InputDecoration(
              hintText: l10n.feedbackBodyHint,
              errorText: feedbackFieldError(error, 'body'),
              errorStyle: SettingsHint.boardErrorStyle(context),
              errorMaxLines: 3,
            ),
          ),
        ),
        SettingsHint(l10n.feedbackContextNote),
        divider,
        if (_image case final image?)
          _BoardImagePreview(
            image: image,
            onRemove: _busy
                ? null
                : () => setState(() {
                    _image = null;
                    _imageProblem = null;
                  }),
          )
        else
          SecondaryButton(
            key: const ValueKey('feedback-add-image'),
            label: l10n.feedbackAddImage,
            icon: const Glyph(GlyphName.camera, size: 22),
            expand: true,
            onPressed: _busy ? null : _pickImage,
          ),
        if (imageError != null)
          SettingsHint(
            imageError,
            key: const ValueKey('feedback-image-error'),
            error: true,
          ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('feedback-compose-send'),
          label: l10n.feedbackSend,
          loading: _busy,
          onPressed: _canSend ? _send : null,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }

  void _toggleKind(FeedbackKind kind) {
    unawaited(Haptics.selection());
    setState(() => _kind = _kind == kind ? null : kind);
  }
}

/// Eén etiket: een sticker met de tekening van de soort, gekozen zon-geel. Tik
/// nog eens = uit, dus ook gekozen houdt hij zijn schaduw.
class _BoardKindOption extends StatelessWidget {
  const _BoardKindOption({
    super.key,
    required this.label,
    required this.glyph,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final GlyphName glyph;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: EventChoiceSticker(
      onTap: onTap,
      fill: selected ? AssistjeDesign.sun : null,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Glyph(glyph, size: 22),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AssistjeDesign.ink
                    : AssistjeTokens.of(context).ink,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Voorbeeld van de gekozen afbeelding: een crème paneel met inkrand (het
/// informeert), het plaatje met inkrand en weghalen als stickerknop van 44.
class _BoardImagePreview extends StatelessWidget {
  const _BoardImagePreview({required this.image, required this.onRemove});

  final PickedFeedbackImage image;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final ink = Border.all(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    );
    return Container(
      key: const ValueKey('feedback-image-preview'),
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
      decoration: BoxDecoration(
        color: t.raised,
        border: ink,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
      ),
      child: Row(
        children: [
          DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: ink,
              borderRadius: BorderRadius.circular(10),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                image.bytes,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (context, _, _) => Container(
                  width: 56,
                  height: 56,
                  color: t.surface,
                  child: const Center(child: Glyph(GlyphName.camera, size: 26)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              image.name,
              maxLines: fitLines(context),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: t.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          StickerIconButton(
            tapKey: const ValueKey('feedback-remove-image'),
            label: l10n.feedbackRemoveImage,
            icon: Icon(PhosphorIconsBold.x, size: 16, color: t.ink),
            onTap: onRemove,
          ),
        ],
      ),
    );
  }
}
