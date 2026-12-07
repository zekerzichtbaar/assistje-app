import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_spinner.dart';
import 'status_colors.dart';

/// Hoofdactie: pill in de teamkleur (`PrimaryButton.tsx`).
///
/// `h-10 rounded-full px-5 text-sm font-semibold`, krimpt bij indrukken
/// (`active:scale-95`) en is half doorzichtig als hij uit staat.
/// Met [loading] toont hij een spinner en negeert hij tikken.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.size = AppButtonSize.md,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final bool loading;

  /// Volle breedte (voor formulieren en sheets).
  final bool expand;

  /// `sm` (h-9) of `md` (h-11, standaard).
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return AppButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      loading: loading,
      expand: expand,
      background: t.primary,
      foreground: t.primaryContrast,
      variant: AppButtonVariant.primary,
      size: size,
    );
  }
}

/// Secundaire actie: witte pill met rand (`Button.tsx` variant secondary).
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.size = AppButtonSize.md,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final bool loading;
  final bool expand;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return AppButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      loading: loading,
      expand: expand,
      background: t.surface,
      foreground: t.ink,
      border: t.line,
      fontWeight: FontWeight.w500,
      horizontalPadding: 16,
      variant: AppButtonVariant.secondary,
      size: size,
    );
  }
}

/// Weggooien, verlaten, verwijderen (`Button.tsx` variant danger).
///
/// Nieuwe stijl: een witte stickerknop met rode letters, nooit vol rood (dat
/// botst met rode clubs); in het donker het oppervlak met een dunne lichte
/// rand en zachtrode letters. Klassiek: witte pill met een rode haarlijn.
class DangerButton extends StatelessWidget {
  const DangerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.size = AppButtonSize.md,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final bool loading;
  final bool expand;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      loading: loading,
      expand: expand,
      background: t.surface,
      // Klassiek: `text-red-700 dark:text-red-400 border-red-200`.
      foreground: dark ? StatusColors.red400 : StatusColors.red700,
      border: dark
          ? StatusColors.red500.withValues(alpha: 0.3)
          : StatusColors.red200,
      fontWeight: FontWeight.w500,
      horizontalPadding: 16,
      variant: AppButtonVariant.danger,
      size: size,
    );
  }
}

/// De minst belangrijke handeling (`Button.tsx` variant ghost): een kale
/// tekstknop zonder rand of schaduw, ook in de nieuwe stijl geen sticker.
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.size = AppButtonSize.md,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final bool loading;
  final bool expand;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return AppButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      loading: loading,
      expand: expand,
      background: Colors.transparent,
      foreground: t.inkSoft,
      fontWeight: FontWeight.w500,
      horizontalPadding: 16,
      variant: AppButtonVariant.ghost,
      size: size,
    );
  }
}

/// De vulling van een knop (`BTN_VARIANT` in `lib/buttonStyles.ts`, plus
/// ghost uit `Button.tsx`).
enum AppButtonVariant { primary, secondary, danger, ghost }

/// De maat van een knop (`BTN_SIZE`): `sm` = h-9 px-3.5 text-sm,
/// `md` = h-11 px-5 text-[15px].
enum AppButtonSize { sm, md }

/// Gedeelde pill-knop achter [PrimaryButton] en [SecondaryButton].
///
/// Publiek voor varianten (bijv. een rode destructieve knop), maar schermen
/// gebruiken bij voorkeur de twee hierboven.
class AppButtonBase extends StatefulWidget {
  const AppButtonBase({
    super.key,
    required this.label,
    required this.onPressed,
    required this.background,
    required this.foreground,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.border,
    this.fontWeight = FontWeight.w600,
    this.horizontalPadding = 20,
    this.height = 44,
    this.variant,
    this.size,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final Widget? icon;
  final bool loading;
  final bool expand;
  final Color? border;
  final FontWeight fontWeight;
  final double horizontalPadding;

  /// Minimale hoogte (44 pt = de iOS-tikvlaknorm); groeit mee met grote
  /// tekst.
  final double height;

  /// De variant, als de knop er een van [PrimaryButton], [SecondaryButton],
  /// [DangerButton] of [GhostButton] is. Zonder variant leidt de nieuwe stijl
  /// hem af uit [background] (teamkleur = primary, oppervlak = secondary).
  final AppButtonVariant? variant;

  /// De maat; zonder maat gelden [height] en [horizontalPadding] (in de
  /// nieuwe stijl, met maat, de maten van `BTN_SIZE`).
  final AppButtonSize? size;

  @override
  State<AppButtonBase> createState() => _AppButtonBaseState();
}

class _AppButtonBaseState extends State<AppButtonBase> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  /// De variant voor de nieuwe stijl: expliciet, of afgeleid van de kleur.
  AppButtonVariant _variant(AssistjeTokens t) {
    final explicit = widget.variant;
    if (explicit != null) return explicit;
    if (widget.background == t.primary) return AppButtonVariant.primary;
    return AppButtonVariant.secondary;
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final next = design.isNext;
    final t = AssistjeTokens.of(context);
    final small = widget.size == AppButtonSize.sm;
    final variant = _variant(t);
    final fg = !next
        ? widget.foreground
        : switch (variant) {
            AppButtonVariant.danger =>
              design.dark
                  ? AssistjeDesign.dangerTextDark
                  : AssistjeDesign.dangerText,
            // Lichte secundaire knoppen: inkt op wit (`text-[#0c120d]`).
            AppButtonVariant.secondary
                when !design.dark && widget.variant != null =>
              AssistjeDesign.ink,
            _ => widget.foreground,
          };
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          AppSpinner(
            key: const ValueKey('app-button-spinner'),
            size: 16,
            color: fg,
          )
        else if (widget.icon != null)
          IconTheme.merge(
            data: IconThemeData(color: fg, size: 18),
            child: widget.icon!,
          ),
        if (widget.loading || widget.icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              // Nieuwe stijl: `font-bold`, `text-[15px]` (md) of
              // `text-sm` (sm); ghost blijft `font-medium`.
              fontSize: next && !small ? 15 : 14,
              fontWeight: next && variant != AppButtonVariant.ghost
                  ? FontWeight.w700
                  : widget.fontWeight,
            ),
          ),
        ),
      ],
    );

    if (next) return _sticker(context, design, variant, content);

    // Klassieke maten: `sm` = h-9 px-3.
    final height = small ? 36.0 : widget.height;
    final padding = small ? 12.0 : widget.horizontalPadding;

    return Semantics(
      button: true,
      enabled: _enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled ? widget.onPressed : null,
        // Een lage knop (sm) houdt een tikvlak van 44 pt.
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: height < 44 ? (44 - height) / 2 : 0,
          ),
          child: AnimatedScale(
            scale: _pressed ? 0.95 : 1,
            duration: const Duration(milliseconds: 120),
            child: AnimatedOpacity(
              // Alleen "uit" is half doorzichtig; laden houdt de kleur vol.
              opacity: widget.onPressed == null ? 0.5 : 1,
              duration: const Duration(milliseconds: 150),
              child: Container(
                constraints: BoxConstraints(minHeight: height),
                width: widget.expand ? double.infinity : null,
                padding: EdgeInsets.symmetric(horizontal: padding, vertical: 6),
                decoration: BoxDecoration(
                  color: widget.background,
                  borderRadius: BorderRadius.circular(
                    AssistjeTokens.radiusFull,
                  ),
                  border: widget.border == null
                      ? null
                      : Border.all(color: widget.border!),
                ),
                alignment: widget.expand ? Alignment.center : null,
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// De stickerknop (`lib/buttonStyles.ts`): ronding 12, inkrand 2 en een
  /// harde schaduw die bij het indrukken wegvalt terwijl de knop 2 px zakt.
  /// In het donker: primary alleen de clubkleur, de rest een dunne lichte
  /// rand, en geen schaduw of zakken. Ghost is geen sticker: kaal, krimpt
  /// bij indrukken (`active:scale-95`).
  Widget _sticker(
    BuildContext context,
    AssistjeDesign design,
    AppButtonVariant variant,
    Widget content,
  ) {
    final t = AssistjeTokens.of(context);
    final ghost = variant == AppButtonVariant.ghost;
    final pressed = _pressed && !design.dark && !ghost;
    final Border? border;
    if (ghost) {
      border = null;
    } else if (!design.dark) {
      border = Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      );
    } else if (variant == AppButtonVariant.primary) {
      border = Border.all(color: Colors.transparent);
    } else {
      border = Border.all(color: t.line);
    }
    // Secondary en danger zijn wit in licht (`bg-white`), het oppervlak in
    // donker (`dark:bg-surface`).
    final Color background = switch (variant) {
      AppButtonVariant.secondary || AppButtonVariant.danger
          when widget.background == t.surface =>
        design.dark ? t.surface : Colors.white,
      _ => widget.background,
    };
    // `BTN_SIZE`: sm = h-9 px-3.5, md = h-11 px-5. Zonder maat (losse
    // aanroepen van AppButtonBase) de eigen maten van de aanroeper.
    final size = widget.size;
    final height = switch (size) {
      AppButtonSize.sm => 36.0,
      AppButtonSize.md => 44.0,
      null => widget.height,
    };
    final padding = switch (size) {
      AppButtonSize.sm => 14.0,
      AppButtonSize.md => 20.0,
      null => widget.horizontalPadding,
    };

    final Widget box = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      transform: Matrix4.translationValues(
        0,
        pressed ? AssistjeDesign.stickerDrop : 0,
        0,
      ),
      constraints: BoxConstraints(minHeight: height),
      width: widget.expand ? double.infinity : null,
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: border,
        boxShadow: pressed || ghost ? const [] : design.hardShadow,
      ),
      // Alleen bij [expand] uitlijnen: een Container met alignment vult
      // anders elke ruimere ouder (Wrap, Align) en de knop werd volle breedte.
      alignment: widget.expand ? Alignment.center : null,
      child: content,
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled ? widget.onPressed : null,
        child: AnimatedOpacity(
          opacity: widget.onPressed == null ? 0.5 : 1,
          duration: const Duration(milliseconds: 150),
          // Een lage knop (sm, h-9) krijgt boven en onder een strook
          // tikvlak erbij, zodat hij toch 44 pt hoog te raken is.
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: height < 44 ? (44 - height) / 2 : 0,
            ),
            child: ghost
                ? AnimatedScale(
                    scale: _pressed ? 0.95 : 1,
                    duration: const Duration(milliseconds: 120),
                    child: box,
                  )
                : box,
          ),
        ),
      ),
    );
  }
}
