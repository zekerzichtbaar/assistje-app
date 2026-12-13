import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/push/push_messaging.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../profile/presentation/widgets/next_settings_groups.dart';
import '../../profile/presentation/widgets/settings_group.dart';
import '../application/notification_preferences_controller.dart';

/// Pushvoorkeuren (`/profile/notifications`): de categorieën uit de
/// API-catalogus (`types`), in die volgorde, elk met een schakelaar.
/// Poule-categorieën alleen als het actieve team een poule heeft.
///
/// Licht: 18 van de kant (zoals Profiel), de voetnoot uit Daans mond onder
/// de lijst (stickervel, regel 6) en een fout via [EmptyState] (ook Daan).
/// Donker: 12 van de kant en de voetnoot klein onder de kaart.
class NotificationPreferencesScreen extends ConsumerWidget {
  const NotificationPreferencesScreen({super.key});

  static String _errorText(AppLocalizations l10n, Object? error) =>
      switch (error) {
        NetworkException() => l10n.errorNetwork,
        final ApiException e when e.message != null => e.message!,
        _ => l10n.errorGeneric,
      };

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final error = await ref
        .read(notificationPreferencesControllerProvider.notifier)
        .refresh();
    if (error != null && context.mounted) {
      final l10n = AppLocalizations.of(context);
      showAppToast(
        context,
        title: _errorText(l10n, error),
        variant: AppToastVariant.error,
        closeLabel: l10n.close,
      );
    }
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    String key,
    bool enabled,
  ) async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.selection());
    final error = await ref
        .read(notificationPreferencesControllerProvider.notifier)
        .toggle(key, enabled: enabled);
    if (error != null && context.mounted) {
      unawaited(Haptics.error());
      showAppToast(
        context,
        title: l10n.notificationsPreferencesSaveFailed,
        message: error is ApiException ? error.message : null,
        variant: AppToastVariant.error,
        closeLabel: l10n.close,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final side = dark ? 12.0 : 18.0;
    final async = ref.watch(notificationPreferencesControllerProvider);
    final prefs = async.value;
    // Zonder team (of `/me`) alles tonen.
    final hasPoule = ref.watch(currentMembershipProvider)?.hasPoule ?? true;

    final List<Widget> content;
    if (prefs != null) {
      // Dezelfde groep als op de Mij-tab (`Profile/Edit.tsx`),
      // met de schakelaar voor dit toestel bovenaan.
      content = [
        SliverToBoxAdapter(
          child: SettingsGroup(
            key: const ValueKey('notification-preferences-list'),
            footer: dark ? l10n.profileNextNotificationsFooter : null,
            children: [
              if (ref.watch(pushMessagingProvider) != null) const NextPushRow(),
              for (final type in prefs.types)
                if (!type.pouleOnly || hasPoule)
                  SettingsRow(
                    title: type.label,
                    detail: type.description,
                    trailing: Semantics(
                      label: type.label,
                      child: appSwitch(
                        context,
                        key: ValueKey('pref-${type.key}'),
                        value: type.enabled,
                        onChanged: (value) =>
                            _toggle(context, ref, type.key, value),
                      ),
                    ),
                  ),
            ],
          ),
        ),
        // Licht: Daan sluit de lijst af met de voetnoot.
        if (!dark)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: DaanBubble(
                key: const ValueKey('notification-preferences-daan'),
                title: l10n.profileNextNotificationsFooter,
              ),
            ),
          ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('notification-preferences-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.notificationsPreferencesLoadError,
            description: _errorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('notification-preferences-retry'),
              label: l10n.retry,
              onPressed: () => _refresh(context, ref),
            ),
          ),
        ),
      ];
    } else {
      // Laden informeert alleen: in licht een kaart (ronding 18) zonder
      // schaduw.
      content = const [
        SliverToBoxAdapter(
          child: AppCard(
            key: ValueKey('notification-preferences-skeleton'),
            padding: EdgeInsets.zero,
            lifted: false,
            child: SkeletonList(count: 6),
          ),
        ),
      ];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: l10n.screenNotificationPreferences,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('notification-preferences-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(context, ref),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: [
            if (prefs != null)
              SliverReveal(sliver: SliverMainAxisGroup(slivers: content))
            else
              ...content,
          ],
        ),
      ),
    );
  }
}
