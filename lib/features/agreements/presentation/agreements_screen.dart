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
import '../../profile/presentation/widgets/settings_group.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/agreements_controller.dart';
import '../data/models/agreements_models.dart';
import 'widgets/agreement_form_sheet.dart';
import 'widgets/agreements_ui.dart';
import 'widgets/intro_sheet.dart';

/// Teamafspraken (`Pages/Agreements/Index` in de PWA): introtekst, daarna
/// één kaart per categorie. De trainer (`can_manage`) voegt toe, wijzigt
/// (tik op een afspraak) en bewerkt de intro; anderen lezen alleen.
///
/// Licht (geen eigen bord, wel de regels van het stickervel): 18 van de
/// kant, 14 tussen de blokken; de intro is een platte kaart (hij informeert)
/// met een stickerknop om te wijzigen; een categorie ligt alleen op de grond
/// met schaduw als de trainer de rijen kan aantikken. Donker: zoals het was.
class AgreementsScreen extends ConsumerStatefulWidget {
  const AgreementsScreen({super.key});

  @override
  ConsumerState<AgreementsScreen> createState() => _AgreementsScreenState();
}

class _AgreementsScreenState extends ConsumerState<AgreementsScreen> {
  AgreementsController _controller(int teamId) =>
      ref.read(agreementsControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showAgreementsError(
        context,
        AppLocalizations.of(context).agreementsLoadError,
        error,
      );
    }
  }

  Future<void> _openForm(
    int teamId,
    AgreementsOverview overview, {
    Agreement? agreement,
  }) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller(teamId);
    var deleted = false;
    final done = await showAgreementFormSheet(
      context,
      agreement: agreement,
      categories: overview.categories,
      onSave: (draft) => agreement == null
          ? controller.createAgreement(draft)
          : controller.updateAgreement(agreement.id, draft),
      onDelete: agreement == null
          ? null
          : () async {
              final error = await controller.deleteAgreement(agreement.id);
              deleted = error == null;
              return error;
            },
    );
    if ((done ?? false) && mounted) {
      showAgreementsSuccess(
        context,
        deleted
            ? l10n.agreementsDeleted
            : agreement == null
            ? l10n.agreementsCreated
            : l10n.agreementsSaved,
      );
    }
  }

  Future<void> _editIntro(int teamId, AgreementsOverview overview) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final done = await showIntroSheet(
      context,
      intro: overview.introText,
      onSave: _controller(teamId).updateIntro,
    );
    if ((done ?? false) && mounted) {
      showAgreementsSuccess(context, l10n.agreementsSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(agreementsControllerProvider(teamId));
    final overview = async.value;

    final dark = AssistjeDesign.of(context).dark;
    final side = settingsSide(context);

    final List<Widget> content;
    if (overview != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(teamId, overview)),
        ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('agreements-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.agreementsLoadError,
            description: agreementsErrorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('agreements-retry'),
              label: l10n.retry,
              onPressed: () => _refresh(teamId),
            ),
          ),
        ),
      ];
    } else {
      content = [
        SliverToBoxAdapter(
          child: Column(
            key: const ValueKey('agreements-loading'),
            children: [
              Skeleton(
                height: 72,
                radius: dark
                    ? AssistjeTokens.radius2xl
                    : AssistjeDesign.cardRadius,
              ),
              const SizedBox(height: 12),
              const SkeletonList(count: 4),
            ],
          ),
        ),
      ];
    }

    final canManage = overview?.canManage ?? false;

    // Titel in de topbar, "nieuwe afspraak" onder de ⋯. Zelfde key als de
    // placeholder: de shell-tests lezen de schermtitel via
    // `placeholder-title`.
    return ShellBar(
      title: l10n.navAgreements,
      titleKey: const Key('placeholder-title'),
      actions: [
        if (canManage && overview != null)
          ShellAction(
            key: const ValueKey('agreements-add'),
            icon: PhosphorIconsBold.plus,
            label: l10n.agreementsAdd,
            onTap: () => _openForm(teamId, overview),
          ),
      ],
      child: Scaffold(
        key: const ValueKey('agreements-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: content,
        ),
      ),
    );
  }

  List<Widget> _content(int teamId, AgreementsOverview overview) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final canManage = overview.canManage;
    final intro = overview.introText;

    return [
      if (intro != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: dark
                ? _darkIntro(teamId, overview, intro)
                : _boardIntro(teamId, overview, intro),
          ),
        ),
      if (overview.isEmpty)
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('agreements-empty'),
            icon: PhosphorIconsDuotone.scroll,
            title: l10n.agreementsEmptyTitle,
            description: canManage
                ? l10n.agreementsEmptyManage
                : l10n.agreementsEmptyMember,
            action: canManage
                ? PrimaryButton(
                    key: const ValueKey('agreements-add-first'),
                    label: l10n.agreementsAddFirst,
                    onPressed: () => _openForm(teamId, overview),
                  )
                : null,
          ),
        )
      else
        SliverList.builder(
          itemCount: overview.groups.length,
          itemBuilder: (context, index) {
            final group = overview.groups[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _GroupCard(
                group: group,
                onEdit: canManage
                    ? (agreement) =>
                          _openForm(teamId, overview, agreement: agreement)
                    : null,
              ),
            );
          },
        ),
      if (canManage && intro == null && !overview.isEmpty)
        SliverToBoxAdapter(
          child: !dark
              // Licht: een witte stickerknop (tikbaar = schaduw).
              ? SecondaryButton(
                  key: const ValueKey('agreements-intro-add'),
                  label: l10n.agreementsIntroAdd,
                  icon: const Icon(PhosphorIconsBold.plus, size: 16),
                  expand: true,
                  onPressed: () => _editIntro(teamId, overview),
                )
              : OutlinedButton(
                  key: const ValueKey('agreements-intro-add'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.muted,
                    side: BorderSide(color: t.line),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AssistjeTokens.radius2xl,
                      ),
                    ),
                  ),
                  onPressed: () => _editIntro(teamId, overview),
                  child: Text(l10n.agreementsIntroAdd),
                ),
        ),
    ];
  }

  /// De intro zoals hij was (donker).
  Widget _darkIntro(int teamId, AgreementsOverview overview, String intro) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return AppCard(
      key: const ValueKey('agreements-intro'),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              intro,
              style: TextStyle(fontSize: 14, height: 1.5, color: t.inkSoft),
            ),
          ),
          if (overview.canManage)
            IconButton(
              key: const ValueKey('agreements-intro-edit'),
              tooltip: l10n.agreementsIntroEdit,
              color: t.muted,
              icon: const Icon(PhosphorIconsBold.pencilSimple, size: 16),
              onPressed: () => _editIntro(teamId, overview),
            ),
        ],
      ),
    );
  }

  /// De intro in licht: de tekst van de trainer in een platte kaart (hij
  /// informeert), wijzigen via een stickerknop van 44.
  Widget _boardIntro(int teamId, AgreementsOverview overview, String intro) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return AppCard(
      key: const ValueKey('agreements-intro'),
      lifted: false,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              intro,
              style: TextStyle(fontSize: 15, height: 1.5, color: t.ink),
            ),
          ),
          if (overview.canManage) ...[
            const SizedBox(width: 12),
            StickerIconButton(
              tapKey: const ValueKey('agreements-intro-edit'),
              label: l10n.agreementsIntroEdit,
              icon: const Icon(
                PhosphorIconsBold.pencilSimple,
                size: 18,
                color: AssistjeDesign.ink,
              ),
              onTap: () => _editIntro(teamId, overview),
            ),
          ],
        ],
      ),
    );
  }
}

/// Eén categorie: kop met icoon, daaronder de afspraken.
class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group, this.onEdit});

  final AgreementGroup group;
  final void Function(Agreement agreement)? onEdit;

  @override
  Widget build(BuildContext context) {
    final onEdit = this.onEdit;
    if (!AssistjeDesign.of(context).dark) return _board(context, onEdit);
    final items = [
      for (final (index, item) in group.items.indexed) ...[
        if (index > 0) const StickerDivider(indent: 16, endIndent: 16),
        _row(context, item, onEdit),
      ],
    ];
    // Het label met tekening boven de kaart (SectionCard).
    return SectionCard(
      key: ValueKey('agreements-group-${group.key}'),
      title: group.label,
      glyph: agreementCategoryGlyph(group.key),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      ),
    );
  }

  /// Licht: het label met tekening boven een kaart die alleen schaduw heeft
  /// als de rijen tikbaar zijn (de trainer); stippellijnen ertussen, rijen
  /// zoals op Profiel (12/14, titel 700 16, toelichting 13 `muted`).
  Widget _board(
    BuildContext context,
    void Function(Agreement agreement)? onEdit,
  ) {
    final t = AssistjeTokens.of(context);
    return Column(
      key: ValueKey('agreements-group-${group.key}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(group.label, glyph: agreementCategoryGlyph(group.key)),
        AppCard(
          key: ValueKey('agreements-group-card-${group.key}'),
          padding: EdgeInsets.zero,
          lifted: onEdit != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, item) in group.items.indexed) ...[
                if (index > 0) const StickerDivider(),
                InkWell(
                  key: ValueKey('agreement-${item.id}'),
                  onTap: onEdit == null ? null : () => onEdit(item),
                  child: Padding(
                    padding: SettingsRow.boardPadding,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: SettingsRow.boardTitleStyle(t),
                              ),
                              if (item.body case final body?
                                  when body.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    body,
                                    style: SettingsRow.boardDetailStyle(t),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (onEdit != null) ...[
                          const SizedBox(width: 12),
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              PhosphorIconsBold.pencilSimple,
                              size: 16,
                              color: AssistjeDesign.ink,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    Agreement item,
    void Function(Agreement agreement)? onEdit,
  ) {
    final t = AssistjeTokens.of(context);
    return InkWell(
      key: ValueKey('agreement-${item.id}'),
      onTap: onEdit == null ? null : () => onEdit(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                  if (item.body case final body? when body.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        body,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: t.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (onEdit != null) ...[
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  PhosphorIconsBold.pencilSimple,
                  size: 16,
                  color: t.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
