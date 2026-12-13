import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/app_icon/app_icon_service.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Kiezen tussen het Assistje-icoon en het clublogo als app-icoon: twee
/// tegels met een voorbeeld naast elkaar, in de groep "Weergave". Alleen als
/// het wapen van deze club in de build zit. Standaard het clublogo;
/// [appIconSyncProvider] wisselt het icoon mee met het actieve team (iOS toont
/// na een wissel zelf een melding, Android wisselt als de app naar de
/// achtergrond gaat).
class AppIconChoices extends ConsumerWidget {
  const AppIconChoices({super.key, required this.club, required this.logoUrl});

  /// Staat het clublogo nu als icoon?
  final bool club;
  final String? logoUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    void choose({required bool club}) {
      unawaited(Haptics.selection());
      unawaited(
        ref.read(clubAppIconEnabledProvider.notifier).set(enabled: club),
      );
    }

    return Row(
      children: [
        Expanded(
          child: _AppIconOption(
            key: const ValueKey('profile-app-icon-default'),
            label: l10n.profileAppIconDefault,
            selected: !club,
            onTap: () => choose(club: false),
            preview: Image.asset(
              'assets/app_icon/assistje.png',
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _AppIconOption(
            key: const ValueKey('profile-app-icon-club'),
            label: l10n.profileAppIconClub,
            selected: club,
            onTap: () => choose(club: true),
            preview: _ClubIconPreview(url: logoUrl),
          ),
        ),
      ],
    );
  }
}

/// Eén keuze: icoonvoorbeeld (afgeronde hoeken zoals op het beginscherm),
/// label en een rand + vinkje als hij gekozen is.
///
/// Licht: een sticker met inkrand (ronding 14). De andere keuze is te
/// tikken en heeft schaduw 2; de gekozen is zon-geel zonder schaduw.
class _AppIconOption extends StatelessWidget {
  const _AppIconOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.preview,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  static const double _size = 60;

  Widget _board(AssistjeDesign design) {
    const ink = AssistjeDesign.ink;
    final radius = BorderRadius.circular(AssistjeDesign.buttonRadius);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      container: true,
      onTap: selected ? null : onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selected ? null : onTap,
        child: AnimatedContainer(
          key: const ValueKey('app-icon-option-face'),
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AssistjeDesign.sun : Colors.white,
            borderRadius: radius,
            border: Border.all(color: ink, width: AssistjeDesign.stickerBorder),
            boxShadow: selected ? null : design.shadow(StickerLift.dot),
          ),
          child: Column(
            children: [
              Container(
                width: _size,
                height: _size,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_size * 0.225),
                  border: Border.all(
                    color: ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_size * 0.225),
                  child: preview,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected
                        ? PhosphorIconsFill.checkCircle
                        : PhosphorIconsRegular.circle,
                    size: 18,
                    color: ink,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    if (!design.dark) return _board(design);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      container: true,
      onTap: selected ? null : onTap,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: selected ? null : onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? t.primary.withValues(alpha: 0.08) : t.sunken,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? t.primary : t.line,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: _size,
                  height: _size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_size * 0.225),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_size * 0.225),
                    child: preview,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected
                          ? PhosphorIconsFill.checkCircle
                          : PhosphorIconsRegular.circle,
                      size: 18,
                      color: selected ? t.primary : t.muted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Het clublogo zoals `tool/app_icons.dart` het icoon maakt: gecentreerd op
/// wit met wat ruimte eromheen.
class _ClubIconPreview extends StatelessWidget {
  const _ClubIconPreview({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final fallback = AppIcon(
      PhosphorIconsDuotone.shield,
      size: 28,
      color: t.muted,
    );
    final url = this.url;
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(60 * 0.14),
        child: url == null || url.isEmpty
            ? Center(child: fallback)
            : NetworkLogo(url, fallback: Center(child: fallback)),
      ),
    );
  }
}
