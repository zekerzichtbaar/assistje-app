import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';

/// Een groep instellingen zoals in de iOS-instellingen (`SettingsGroup.tsx`):
/// een klein label bóven de kaart, rijen met een scheidingslijn ertussen, en
/// eventueel een uitlegregel eronder.
///
/// Alleen voor instellingenschermen. Werkschermen (stats, boetes, spelers)
/// houden hun kaartkop; zo zie je aan de vorm al of je iets instelt of iets
/// bekijkt.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    this.label,
    this.footer,
    required this.children,
  });

  /// Smal, vet, zwart, in hoofdletters: dezelfde letter als de dagkop in de
  /// agenda.
  final String? label;

  /// Onder de kaart, klein en gedempt. Een [String] wordt [SettingsFooter].
  final Object? footer;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final label = this.label;
    final footer = switch (this.footer) {
      final String text => SettingsFooter(text),
      final Widget widget => widget,
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Semantics(
              header: true,
              child: Text(
                label.toUpperCase(),
                style: DesignType.cond(
                  fontSize: 13,
                  color: t.ink,
                  height: 1,
                  letterSpacing: 13 * 0.1,
                ),
              ),
            ),
          ),
        // Hetzelfde randje als een witte [AppCard] (nieuwe stijl, licht).
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
            boxShadow:
                AssistjeDesign.isNextOf(context) &&
                    !AssistjeDesign.of(context).dark
                ? AppCard.lip
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
            child: Material(
              color: t.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, row) in children.indexed) ...[
                    if (index > 0)
                      Divider(height: 1, thickness: 1, color: t.lineSoft),
                    row,
                  ],
                ],
              ),
            ),
          ),
        ),
        ?footer,
      ],
    );
  }
}

/// De uitlegregel onder een [SettingsGroup] (`px-1 text-xs text-muted`).
class SettingsFooter extends StatelessWidget {
  const SettingsFooter(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        height: 1.35,
        color: color ?? AssistjeTokens.of(context).muted,
      ),
    ),
  );
}

/// Hoe een [SettingsRow] kleurt: gewoon, of rood als iets je aandacht vraagt
/// (je staat als geblesseerd).
enum SettingsRowTone { normal, alert }

/// Eén rij (`SettingsRow`): titel met optioneel een regel eronder, rechts een
/// schakelaar of waarde. Met [onTap] wordt de hele rij een knop met een
/// pijltje; die opent dan een sheet. [child] komt onder de titel (dagknoppen,
/// een uitklapformulier).
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.detail,
    this.trailing,
    this.onTap,
    this.child,
    this.tone = SettingsRowTone.normal,
  });

  final String title;
  final String? detail;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? child;
  final SettingsRowTone tone;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final alert = tone == SettingsRowTone.alert;
    // red-700 / red-300, de regel eronder op 80 %.
    final alertColor = dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
    final detail = this.detail;
    final trailing = this.trailing;

    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: alert ? alertColor : t.ink,
                      ),
                    ),
                    if (detail != null && detail.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          detail,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: alert
                                ? alertColor.withValues(alpha: 0.8)
                                : t.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 16), trailing],
              if (onTap != null) ...[
                const SizedBox(width: 16),
                Icon(PhosphorIconsBold.caretRight, size: 16, color: t.muted),
              ],
            ],
          ),
          ?child,
        ],
      ),
    );

    if (onTap == null) return body;
    return InkWell(onTap: onTap, child: body);
  }
}

/// Een invulveld als rij (`FieldRow` in `Profile/Edit.tsx`): het label klein
/// in smalle hoofdletters bóven de waarde, geen kader. De hele rij is het
/// label: tikken waar dan ook zet de cursor in het veld (of opent de kiezer
/// met [onTap]).
class SettingsFieldRow extends StatelessWidget {
  const SettingsFieldRow({
    super.key,
    required this.label,
    required this.child,
    this.error,
    this.onTap,
  });

  final String label;
  final Widget child;
  final String? error;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final error = this.error;
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            style: DesignType.cond(
              fontSize: 11,
              color: t.muted,
              height: 1,
              letterSpacing: 11 * 0.1,
            ),
          ),
          const SizedBox(height: 6),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                error,
                style: const TextStyle(
                  fontSize: 13,
                  color: StatusColors.red600,
                ),
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return body;
    return InkWell(onTap: onTap, child: body);
  }
}

/// De drie knopvarianten van `lib/buttonStyles.ts`.
enum SettingsButtonVariant { primary, secondary, danger }

/// Een kleine stickerknop (`btn(variant, 'sm')`: `h-9 px-3.5`) voor rechts in
/// een rij. Danger is wit met rode letters, nooit vol rood.
class SettingsButton extends StatelessWidget {
  const SettingsButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = SettingsButtonVariant.secondary,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final SettingsButtonVariant variant;
  final Widget? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final (background, foreground) = switch (variant) {
      SettingsButtonVariant.primary => (t.primary, t.primaryContrast),
      SettingsButtonVariant.secondary => (t.surface, t.ink),
      SettingsButtonVariant.danger => (
        t.surface,
        dark ? AssistjeDesign.dangerTextDark : AssistjeDesign.dangerText,
      ),
    };
    return AppButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      loading: loading,
      expand: expand,
      background: background,
      foreground: foreground,
      horizontalPadding: 14,
      height: 36,
    );
  }
}
