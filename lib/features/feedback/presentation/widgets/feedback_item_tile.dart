import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/widgets/settings_group.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/feedback_controller.dart';
import '../../data/models/feedback_models.dart';
import 'feedback_ui.dart';

/// Eén melding in "Mijn meldingen": icoon, tekst, status en datum, de
/// schermafbeelding en het gesprek met "Reageren".
///
/// Licht: de rij van Profiel (12/14), de tekening van de soort (opgelost:
/// het vinkje als tekening), de tekst in Figtree 600 15, de status als
/// labeltje in de stickerkleuren (opgepakt ijs, opgelost veld, niet nu
/// roze, nooit rood), de afbeelding met inkrand en schaduw (tikbaar) en
/// het gesprek als platte ballonnen: jouw reactie zon-geel. Donker: zoals
/// het was.
class FeedbackItemTile extends StatelessWidget {
  const FeedbackItemTile({
    super.key,
    required this.item,
    required this.onReply,
  });

  final FeedbackItem item;

  /// Verstuurt een reactie; geeft de fout terug (of `null`).
  final Future<Object?> Function(String body) onReply;

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final status = item.statusValue;
    final resolved = status == FeedbackStatus.resolved;
    final created = item.createdAtTime;
    final resolvedAt = item.resolvedAtTime;
    final image = item.image;
    final meta = TextStyle(fontSize: 13, height: 1.3, color: t.muted);

    return Padding(
      key: ValueKey('feedback-item-${item.id}'),
      padding: SettingsRow.boardPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: resolved
                  ? Glyph(
                      GlyphName.done,
                      key: ValueKey('feedback-item-${item.id}-done'),
                      size: 26,
                    )
                  : Glyph(
                      _glyph(item),
                      key: ValueKey('feedback-item-${item.id}-glyph'),
                      size: 26,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.body,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SettingsTag(
                      _statusLabel(l10n, status),
                      key: ValueKey('feedback-status-${item.id}'),
                      fill: feedbackStatusFill(status),
                    ),
                    if (created != null)
                      Text(formatFeedbackDate(created), style: meta),
                    if (resolved && resolvedAt != null)
                      Text(
                        l10n.feedbackResolvedOn(formatFeedbackDate(resolvedAt)),
                        style: meta,
                      ),
                  ],
                ),
                if (image != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: FeedbackImageThumb(itemId: item.id, url: image),
                  ),
                if (item.canReply) _Conversation(item: item, onReply: onReply),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final status = item.statusValue;
    final resolved = status == FeedbackStatus.resolved;
    final created = item.createdAtTime;
    final resolvedAt = item.resolvedAtTime;
    final image = item.image;

    return Padding(
      key: ValueKey('feedback-item-${item.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!resolved)
            // Een open melding krijgt de tekening van haar soort, zonder
            // grijs rondje; opgelost het groene vinkje.
            SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: Glyph(
                  _glyph(item),
                  key: ValueKey('feedback-item-${item.id}-glyph'),
                  size: 26,
                ),
              ),
            )
          else
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: StatusColors.emerald500.withValues(alpha: 0.15),
              ),
              child: const Icon(
                PhosphorIconsBold.check,
                size: 16,
                color: StatusColors.emerald600,
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.body,
                  style: TextStyle(fontSize: 14, height: 1.4, color: t.ink),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _StatusBadge(
                      key: ValueKey('feedback-status-${item.id}'),
                      status: status,
                    ),
                    if (created != null)
                      Text(
                        formatFeedbackDate(created),
                        style: TextStyle(fontSize: 12, color: t.muted),
                      ),
                    if (resolved && resolvedAt != null)
                      Text(
                        l10n.feedbackResolvedOn(formatFeedbackDate(resolvedAt)),
                        style: TextStyle(fontSize: 12, color: t.muted),
                      ),
                  ],
                ),
                if (image != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FeedbackImageThumb(itemId: item.id, url: image),
                  ),
                if (item.canReply) _Conversation(item: item, onReply: onReply),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static GlyphName _glyph(FeedbackItem item) => switch (item.kindValue) {
    FeedbackKind.schedule => GlyphName.calendarPlus,
    FeedbackKind.idea => GlyphName.lightbulb,
    _ => GlyphName.oops,
  };

  static String _statusLabel(AppLocalizations l10n, FeedbackStatus status) =>
      switch (status) {
        FeedbackStatus.received => l10n.feedbackStatusNew,
        FeedbackStatus.inProgress => l10n.feedbackStatusInProgress,
        FeedbackStatus.resolved => l10n.feedbackStatusResolved,
        FeedbackStatus.declined => l10n.feedbackStatusDeclined,
      };
}

/// De kleur van het statuslabeltje in licht (stickervel regel 3): verstuurd
/// wit, opgepakt ijs (er wordt naar gekeken), opgelost veld-groen, niet nu
/// roze (afgewezen, nooit rood).
Color feedbackStatusFill(FeedbackStatus status) => switch (status) {
  FeedbackStatus.received => Colors.white,
  FeedbackStatus.inProgress => AssistjeDesign.ice,
  FeedbackStatus.resolved => AssistjeDesign.chosenPresent,
  FeedbackStatus.declined => AssistjeDesign.chosenAbsent,
};

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({super.key, required this.status});

  final FeedbackStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Een stickerlabel; opgepakt in het huisstijlgeel, opgelost in de
    // "aanwezig"-tint.
    return StickerTag(
      label: switch (status) {
        FeedbackStatus.received => l10n.feedbackStatusNew,
        FeedbackStatus.inProgress => l10n.feedbackStatusInProgress,
        FeedbackStatus.resolved => l10n.feedbackStatusResolved,
        FeedbackStatus.declined => l10n.feedbackStatusDeclined,
      },
      fill: switch (status) {
        FeedbackStatus.inProgress => AssistjeDesign.sun,
        FeedbackStatus.resolved => AssistjeDesign.chosenPresent,
        FeedbackStatus.received || FeedbackStatus.declined => Colors.white,
      },
    );
  }
}

/// De meegestuurde schermafbeelding. De bytes komen via de app-dio (met het
/// bearer-token); laden = skeleton, fout = placeholder. Tik = groot.
class FeedbackImageThumb extends ConsumerWidget {
  const FeedbackImageThumb({
    super.key,
    required this.itemId,
    required this.url,
  });

  final int itemId;
  final String url;

  /// Licht: de ronding van de afbeelding en de placeholder.
  static const double boardRadius = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final async = ref.watch(feedbackImageProvider(url));
    if (!design.dark) return _board(context, async, l10n, t, design);

    Widget placeholder() => Container(
      key: ValueKey('feedback-image-placeholder-$itemId'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: t.sunken,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
        border: Border.all(color: t.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(PhosphorIconsDuotone.imageBroken, size: 16, color: t.muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              l10n.feedbackImageUnavailable,
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          ),
        ],
      ),
    );

    return switch (async) {
      AsyncData(:final value) => Semantics(
        image: true,
        label: l10n.feedbackImageAlt,
        child: GestureDetector(
          key: ValueKey('feedback-image-$itemId'),
          onTap: () {
            unawaited(Haptics.light());
            unawaited(_openFull(context, value, l10n.close));
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160, maxWidth: 240),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: t.line),
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
                child: Image.memory(
                  value,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (context, _, _) => placeholder(),
                ),
              ),
            ),
          ),
        ),
      ),
      AsyncError() => placeholder(),
      _ => Skeleton(
        key: ValueKey('feedback-image-loading-$itemId'),
        width: 120,
        height: 90,
        radius: AssistjeTokens.radiusXl,
      ),
    };
  }

  /// Licht: de afbeelding als sticker (inkrand, schaduw 3: je tikt hem
  /// groot); niet beschikbaar is een crème paneel met inkrand zonder
  /// schaduw.
  Widget _board(
    BuildContext context,
    AsyncValue<Uint8List> async,
    AppLocalizations l10n,
    AssistjeTokens t,
    AssistjeDesign design,
  ) {
    final radius = BorderRadius.circular(boardRadius);
    final ink = Border.all(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    );

    Widget placeholder() => Container(
      key: ValueKey('feedback-image-placeholder-$itemId'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: radius,
        border: ink,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(PhosphorIconsBold.imageBroken, size: 16, color: t.muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              l10n.feedbackImageUnavailable,
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          ),
        ],
      ),
    );

    return switch (async) {
      AsyncData(:final value) => Semantics(
        image: true,
        label: l10n.feedbackImageAlt,
        child: GestureDetector(
          key: ValueKey('feedback-image-$itemId'),
          onTap: () {
            unawaited(Haptics.light());
            unawaited(_openFull(context, value, l10n.close));
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160, maxWidth: 240),
            child: DecoratedBox(
              key: ValueKey('feedback-image-face-$itemId'),
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: design.shadow(StickerLift.button),
              ),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(border: ink, borderRadius: radius),
                child: ClipRRect(
                  borderRadius: radius,
                  child: Image.memory(
                    value,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (context, _, _) => placeholder(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      AsyncError() => placeholder(),
      _ => Skeleton(
        key: ValueKey('feedback-image-loading-$itemId'),
        width: 120,
        height: 90,
        radius: boardRadius,
      ),
    };
  }

  static Future<void> _openFull(
    BuildContext context,
    Uint8List bytes,
    String closeLabel,
  ) => showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 5,
              child: Center(child: Image.memory(bytes)),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: IconButton(
                key: const ValueKey('feedback-image-close'),
                tooltip: closeLabel,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(PhosphorIconsBold.x, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Het gesprek onder een melding en het veld om erop te reageren. Zonder dat
/// veld liep het dood (PWA-commentaar): je las het antwoord en kon er niets
/// mee terug.
class _Conversation extends StatefulWidget {
  const _Conversation({required this.item, required this.onReply});

  final FeedbackItem item;
  final Future<Object?> Function(String body) onReply;

  @override
  State<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<_Conversation> {
  final _body = TextEditingController();
  bool _replying = false;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  void _cancel() => setState(() {
    _body.clear();
    _replying = false;
    _error = null;
  });

  Future<void> _send() async {
    if (_busy || _body.text.trim().isEmpty) return;
    final l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onReply(_body.text);
    if (!mounted) return;
    if (error == null) {
      setState(() {
        _busy = false;
        _replying = false;
        _body.clear();
      });
      showFeedbackSuccess(context, l10n.feedbackReplySent);
      return;
    }
    unawaited(Haptics.error());
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  /// Licht: platte ballonnen met inkrand (ze informeren; jouw reactie
  /// zon-geel, het antwoord wit), het label in de smalle hoofdletter; een
  /// fout klein boven het veld (Daan praat al bovenaan het scherm),
  /// Versturen in de clubkleur en Annuleren als witte stickerknop.
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final id = widget.item.id;
    final error = _error;
    final fieldError = feedbackFieldError(error, 'body');

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final message in widget.item.messages)
            Container(
              key: ValueKey('feedback-message-${message.id}'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: message.isMine ? AssistjeDesign.sun : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (message.isMine
                            ? l10n.feedbackYourReply
                            : l10n.feedbackAnswer)
                        .toUpperCase(),
                    style: DesignType.cond(
                      fontSize: 11,
                      color: AssistjeDesign.ink,
                      height: 1.2,
                      letterSpacing: 11 * 0.06,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message.body,
                    style: TextStyle(fontSize: 14, height: 1.4, color: t.ink),
                  ),
                ],
              ),
            ),
          if (_replying) ...[
            const SizedBox(height: 4),
            if (error != null && fieldError == null)
              FeedbackFormError(
                feedbackErrorText(l10n, error),
                key: ValueKey('feedback-reply-error-$id'),
                inline: true,
              ),
            TextField(
              key: ValueKey('feedback-reply-body-$id'),
              controller: _body,
              enabled: !_busy,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                counterText: '',
                hintText: l10n.feedbackReplyHint,
                errorText: fieldError,
                errorStyle: SettingsHint.boardErrorStyle,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    key: ValueKey('feedback-reply-send-$id'),
                    label: l10n.feedbackReplySend,
                    expand: true,
                    loading: _busy,
                    onPressed: _busy || _body.text.trim().isEmpty
                        ? null
                        : _send,
                  ),
                ),
                const SizedBox(width: 10),
                SecondaryButton(
                  key: ValueKey('feedback-reply-cancel-$id'),
                  label: l10n.feedbackCancel,
                  onPressed: _busy ? null : _cancel,
                ),
              ],
            ),
          ] else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: SecondaryButton(
                  key: ValueKey('feedback-reply-$id'),
                  label: l10n.feedbackReply,
                  size: AppButtonSize.sm,
                  onPressed: () {
                    unawaited(Haptics.light());
                    setState(() => _replying = true);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final id = widget.item.id;
    final error = _error;
    final fieldError = feedbackFieldError(error, 'body');

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final message in widget.item.messages)
            Container(
              key: ValueKey('feedback-message-${message.id}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: message.isMine
                    ? t.sunken.withValues(alpha: 0.7)
                    : t.raised,
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (message.isMine
                            ? l10n.feedbackYourReply
                            : l10n.feedbackAnswer)
                        .toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      color: t.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message.body,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: t.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
          if (_replying) ...[
            const SizedBox(height: 4),
            if (error != null && fieldError == null)
              FeedbackFormError(
                feedbackErrorText(l10n, error),
                key: ValueKey('feedback-reply-error-$id'),
              ),
            TextField(
              key: ValueKey('feedback-reply-body-$id'),
              controller: _body,
              enabled: !_busy,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                counterText: '',
                hintText: l10n.feedbackReplyHint,
                errorText: fieldError,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    key: ValueKey('feedback-reply-send-$id'),
                    label: l10n.feedbackReplySend,
                    expand: true,
                    loading: _busy,
                    onPressed: _busy || _body.text.trim().isEmpty
                        ? null
                        : _send,
                  ),
                ),
                const SizedBox(width: 8),
                GhostButton(
                  key: ValueKey('feedback-reply-cancel-$id'),
                  label: l10n.feedbackCancel,
                  onPressed: _busy ? null : _cancel,
                ),
              ],
            ),
          ] else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: SecondaryButton(
                  key: ValueKey('feedback-reply-$id'),
                  label: l10n.feedbackReply,
                  size: AppButtonSize.sm,
                  onPressed: () {
                    unawaited(Haptics.light());
                    setState(() => _replying = true);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
