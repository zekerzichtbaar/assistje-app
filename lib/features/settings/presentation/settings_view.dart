import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../player_management/application/share_service.dart';
import '../../profile/presentation/widgets/settings_group.dart';
import '../application/settings_controller.dart';
import '../data/logo_picker.dart';
import '../data/models/settings_models.dart';
import 'widgets/duty_type_sheet.dart';
import 'widgets/duty_types_tab.dart';
import 'widgets/features_tab.dart';
import 'widgets/rsvp_tab.dart';
import 'widgets/season_tab.dart';
import 'widgets/settings_ui.dart';
import 'widgets/team_tab.dart';

/// De onderdelen van Instellingen. De namen zijn die van de PWA
/// (`/settings?tab=season`), zodat een link van het web hier ook landt.
enum SettingsTab {
  team,
  season,
  rsvp,
  features,
  types;

  /// Het onderdeel uit `?tab=`; `null` (de lijst) als er niets of iets
  /// onbekends staat.
  static SettingsTab? tryParse(String? name) => values.asNameMap()[name];

  /// De volgorde van de lijst: van "wat is dit team" naar "hoe werkt het",
  /// met de seizoenen als laatste.
  static const List<SettingsTab> listOrder = [
    team,
    rsvp,
    features,
    types,
    season,
  ];
}

/// Instellingen voor de trainer (`Settings/Index.tsx`). Zonder [tab] een
/// gewone lijst van vijf onderdelen, elk met één regel uitleg, zoals de
/// instellingen van je telefoon. Een rij opent het onderdeel als eigen
/// scherm (`/settings?tab=…`): team (naam, logo, kleur, opstelling,
/// agenda-links), deadlines, functies (met gasten, trainingspunt en
/// carpool), diensttypes en seizoen (alleen-lezen, beheer op `/seasons`).
/// Trekken = verversen.
class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key, required this.title, this.tab});

  final String title;

  /// Het onderdeel op dit scherm; `null` = de lijst.
  final SettingsTab? tab;

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> {
  /// The open section says here whether it holds changes that are not saved
  /// yet; its own [LeaveGuard] asks before you go back.
  final _guard = SheetGuard();

  void _open(SettingsTab tab) {
    unawaited(Haptics.selection());
    unawaited(context.push(AppRoutes.settingsSection(tab.name)));
  }

  AppLocalizations get _l10n => AppLocalizations.of(context);

  SettingsController _controller(int teamId) =>
      ref.read(settingsControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showSettingsError(context, error, title: _l10n.settingsLoadError);
    }
  }

  Future<void> _openDutyType(
    int teamId,
    TeamSettings data,
    DutyTypeSetting? type,
  ) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    final controller = _controller(teamId);
    var deleted = false;
    final saved = await showDutyTypeSheet(
      context,
      initial: type,
      people: data.dutyPeople,
      helpersEnabled: data.featureEnabled('duty_helpers'),
      onSubmit: (input) => type == null
          ? controller.createDutyType(input)
          : controller.updateDutyType(type.id, input),
      // Verwijderen staat onderaan in het venster, niet als prullenbak in de
      // rij.
      onDelete: type == null
          ? null
          : () async {
              final error = await controller.deleteDutyType(type.id);
              deleted = error == null;
              return error;
            },
    );
    if ((saved ?? false) && mounted) {
      showSettingsSuccess(
        context,
        type == null
            ? l10n.settingsDutyAdded
            : (deleted ? l10n.settingsDutyDeleted : l10n.settingsSaved),
      );
    }
  }

  Future<Object?> _pickLogo(int teamId) async {
    final picked = await ref.read(logoPickerProvider).pick();
    if (picked == null) return null;
    return _controller(teamId).uploadLogo(picked.toDataUri());
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = _l10n;
    final async = ref.watch(settingsControllerProvider(teamId));
    final state = async.value;
    final readOnly =
        membership.team.isDemo || (state?.writesForbidden ?? false);
    // 18 van de kant en 14 tussen de blokken, zoals de borden.

    final side = settingsSide(context);
    final gap = settingsGap(context);

    final List<Widget> content;
    if (state != null) {
      content = [
        if (readOnly) ...[
          SettingsNotice(
            key: const ValueKey('settings-read-only'),
            icon: PhosphorIconsDuotone.eye,
            text: membership.team.isDemo
                ? l10n.settingsReadOnlyDemo
                : l10n.settingsReadOnlyForbidden,
          ),
          SizedBox(height: gap),
        ],
        if (widget.tab case final tab?)
          KeyedSubtree(
            key: ValueKey('settings-tab-${tab.name}'),
            child: _tabContent(
              tab,
              teamId,
              membership.team.name,
              state.data,
              readOnly,
            ),
          )
        else
          _sections(),
      ];
    } else if (async.hasError) {
      content = [_errorState(teamId, async.error)];
    } else {
      content = [
        Column(
          key: const ValueKey('settings-loading'),
          children: [
            const Skeleton(height: 72, radius: AssistjeDesign.cardRadius),
            SizedBox(height: gap),
            const SkeletonList(count: 6),
          ],
        ),
      ];
    }

    // Titel in de topbar; "nieuw diensttype" (alleen bij het onderdeel
    // Diensten) als groen plusje. Zelfde key als de placeholder: de
    // shell-tests lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: widget.title,
      titleKey: const Key('placeholder-title'),
      actions: [
        if (state != null && !readOnly && widget.tab == SettingsTab.types)
          ShellAction(
            key: const ValueKey('settings-duty-add'),
            add: true,
            icon: PhosphorIconsBold.plus,
            label: l10n.settingsDutyNew,
            onTap: () => _openDutyType(teamId, state.data, null),
          ),
      ],
      child: Scaffold(
        key: const ValueKey('settings-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: [
            if (state != null)
              SliverReveal(sliver: SliverList.list(children: content))
            else
              SliverList.list(children: content),
          ],
        ),
      ),
    );
  }

  /// De vijf onderdelen als één lijst: titel, één regel uitleg en een
  /// pijltje. De bezem blijft het plaatje van Diensten.
  Widget _sections() => SettingsGroup(
    key: const ValueKey('settings-sections'),
    children: [
      for (final tab in SettingsTab.listOrder)
        SettingsRow(
          key: ValueKey('settings-row-${tab.name}'),
          leading: Glyph(settingsTabGlyph(tab), size: 26),
          title: settingsTabLabel(_l10n, tab),
          detail: _tabHint(tab),
          onTap: () => _open(tab),
        ),
    ],
  );

  String _tabHint(SettingsTab tab) => switch (tab) {
    SettingsTab.team => _l10n.settingsRowTeamHint,
    SettingsTab.season => _l10n.settingsRowSeasonHint,
    SettingsTab.rsvp => _l10n.settingsRowRsvpHint,
    SettingsTab.features => _l10n.settingsRowFeaturesHint,
    SettingsTab.types => _l10n.settingsRowDutiesHint,
  };

  Widget _tabContent(
    SettingsTab tab,
    int teamId,
    String teamName,
    TeamSettings data,
    bool readOnly,
  ) {
    final controller = _controller(teamId);
    switch (tab) {
      case SettingsTab.team:
        final share = ref.read(shareServiceProvider);
        return SettingsTeamTab(
          settings: data,
          readOnly: readOnly,
          guard: _guard,
          webUrl: ref.read(currentMembershipProvider)?.team.url,
          actions: TeamTabActions(
            save: controller.updateTeam,
            pickLogo: () => _pickLogo(teamId),
            removeLogo: controller.removeLogo,
            copyLink: share.copy,
            shareLink: (url, origin) => share.share(
              url,
              subject: _l10n.settingsIcalShareSubject(teamName),
              origin: origin,
            ),
            rotateIcal: controller.rotateIcal,
            setMatchDuration: controller.setMatchDuration,
          ),
        );
      case SettingsTab.season:
        return SettingsSeasonTab(
          period: data.period,
          onOpenSeasons: () => unawaited(context.push(AppRoutes.seasons)),
        );
      case SettingsTab.rsvp:
        return SettingsRsvpTab(
          rsvp: data.rsvp,
          finesEnabled:
              data.featureEnabled('fines') &&
              data.automaticFines.missedRsvpMatch,
          readOnly: readOnly,
          guard: _guard,
          onSave: controller.updateRsvp,
        );
      case SettingsTab.features:
        return SettingsFeaturesTab(
          settings: data,
          readOnly: readOnly,
          actions: FeaturesTabActions(
            setFeature: (key, enabled) =>
                controller.setFeature(key, enabled: enabled),
            setCarpoolHours: controller.setCarpoolHours,
            updateGuests: controller.updateGuests,
            setAttendancePoint: (enabled) =>
                controller.setTrainingAttendancePoint(enabled: enabled),
          ),
        );
      case SettingsTab.types:
        return SettingsDutyTypesTab(
          types: data.dutyTypes,
          readOnly: readOnly,
          onCreate: () => _openDutyType(teamId, data, null),
          onEdit: (type) => _openDutyType(teamId, data, type),
        );
    }
  }

  Widget _errorState(int teamId, Object? error) {
    final l10n = _l10n;
    return switch (error) {
      ForbiddenException() => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('settings-forbidden'),
        icon: PhosphorIconsDuotone.lockSimple,
        title: l10n.settingsForbiddenTitle,
        description: l10n.settingsForbidden,
      ),
      _ => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('settings-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.settingsLoadError,
        description: settingsErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('settings-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
    };
  }
}

/// Het plaatje van een onderdeel in de lijst.
GlyphName settingsTabGlyph(SettingsTab tab) => switch (tab) {
  SettingsTab.team => GlyphName.team,
  SettingsTab.season => GlyphName.agenda,
  SettingsTab.rsvp => GlyphName.timer,
  SettingsTab.features => GlyphName.wrench,
  SettingsTab.types => GlyphName.broom,
};

/// De naam van een onderdeel: de rij in de lijst en de titel van zijn scherm.
String settingsTabLabel(AppLocalizations l10n, SettingsTab tab) =>
    switch (tab) {
      SettingsTab.team => l10n.settingsTabTeam,
      SettingsTab.season => l10n.settingsTabSeason,
      SettingsTab.rsvp => l10n.settingsTabRsvp,
      SettingsTab.features => l10n.settingsTabFeatures,
      SettingsTab.types => l10n.settingsTabDuties,
    };
