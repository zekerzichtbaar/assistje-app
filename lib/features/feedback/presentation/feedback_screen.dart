import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/feedback_controller.dart';
import '../data/feedback_image_picker.dart';
import '../data/models/feedback_models.dart';
import 'widgets/feedback_compose_sheet.dart';
import 'widgets/feedback_item_tile.dart';
import 'widgets/feedback_ui.dart';

/// Feedback (`Pages/Feedback/Index` in de PWA), voor elk teamlid: een
/// melding maken (bug of idee, met optionele schermafbeelding), je eigen
/// meldingen met hun status terugzien en reageren op een antwoord.
///
/// Licht (geen eigen bord, wel de regels van het stickervel): 18 van de
/// kant en 14 tussen de blokken; Daan zegt bovenaan waar dit scherm voor is
/// (bij een laadfout praat hij alleen in de lege staat), daaronder de
/// hoofdknop van 52; "Mijn meldingen" is een platte kaart (er staan velden
/// en knoppen in) met stippellijnen. Donker: zoals het was.
class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  FeedbackController _controller(int teamId) =>
      ref.read(feedbackControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showFeedbackError(
        context,
        AppLocalizations.of(context).feedbackLoadError,
        error,
      );
    }
  }

  Future<void> _compose(int teamId) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller(teamId);
    final sent = await showFeedbackComposeSheet(
      context,
      picker: ref.read(feedbackImagePickerProvider),
      onSubmit: controller.submit,
    );
    if ((sent ?? false) && mounted) {
      showFeedbackSuccess(context, l10n.feedbackSent);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final async = ref.watch(feedbackControllerProvider(teamId));
    final items = async.value;
    final dark = AssistjeDesign.of(context).dark;
    final side = settingsSide(context);

    final Widget list;
    if (items != null) {
      list = Reveal(child: _list(teamId, items));
    } else if (async.hasError) {
      list = EmptyState(
        key: const ValueKey('feedback-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.feedbackLoadError,
        description: feedbackErrorText(l10n, async.error),
        action: PrimaryButton(
          key: const ValueKey('feedback-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      );
    } else {
      list = const SkeletonList(key: ValueKey('feedback-loading'), count: 3);
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: l10n.navFeedback,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('feedback-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: !dark
                  ? _boardIntro(
                      teamId,
                      showDaan: items != null || !async.hasError,
                    )
                  : AppCard(
                      key: const ValueKey('feedback-intro-card'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.feedbackIntro,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: t.inkSoft,
                            ),
                          ),
                          const SizedBox(height: 12),
                          PrimaryButton(
                            key: const ValueKey('feedback-create'),
                            label: l10n.feedbackCreate,
                            icon: const Icon(PhosphorIconsBold.plus, size: 16),
                            expand: true,
                            onPressed: () => _compose(teamId),
                          ),
                        ],
                      ),
                    ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: dark ? 20 : 14)),
            SliverToBoxAdapter(child: list),
          ],
        ),
      ),
    );
  }

  /// Licht: Daan legt uit (één keer op het scherm), daaronder de
  /// hoofdknop van 52.
  Widget _boardIntro(int teamId, {required bool showDaan}) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('feedback-intro-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showDaan) ...[
          SettingsDaan(
            key: const ValueKey('feedback-intro-daan'),
            text: l10n.feedbackIntro,
          ),
          const SizedBox(height: 14),
        ],
        SettingsSaveButton(
          key: const ValueKey('feedback-create'),
          label: l10n.feedbackCreate,
          onPressed: () => _compose(teamId),
        ),
      ],
    );
  }

  Widget _list(int teamId, List<FeedbackItem> items) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    if (items.isEmpty) {
      return Padding(
        key: const ValueKey('feedback-empty'),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Text(
          l10n.feedbackEmpty,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: t.muted),
        ),
      );
    }
    final controller = _controller(teamId);
    final tiles = [
      for (final (index, item) in items.indexed) ...[
        if (index > 0) const StickerDivider(),
        FeedbackItemTile(
          key: ValueKey('feedback-tile-${item.id}'),
          item: item,
          onReply: (body) => controller.respond(item.id, body),
        ),
      ],
    ];
    if (!AssistjeDesign.of(context).dark) {
      // Licht: het label met de telling boven een platte kaart (er staan
      // velden en knoppen in, de kaart zelf informeert).
      return Column(
        key: const ValueKey('feedback-list'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(l10n.feedbackMine, count: items.length),
          AppCard(
            key: const ValueKey('feedback-list-card'),
            padding: EdgeInsets.zero,
            lifted: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: tiles,
            ),
          ),
        ],
      );
    }
    return SectionCard(
      key: const ValueKey('feedback-list'),
      title: l10n.feedbackMine,
      count: items.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: tiles,
      ),
    );
  }
}
