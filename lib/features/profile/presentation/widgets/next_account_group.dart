import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/profile_controller.dart';
import '../../data/avatar_picker.dart';
import '../../data/models/profile_models.dart';
import 'profile_ui.dart';
import 'settings_group.dart';

/// "19 maart 1974": de datum als gewone tekst, zoals `DateField` op het web.
String formatProfileLongDate(String? value) {
  final date = parseProfileDate(value);
  if (date == null) return value ?? '';
  return DateFormat('d MMMM y', 'nl').format(date);
}

/// Het profielformulier (de eerste groep van
/// `Pages/Profile/Edit.tsx`): foto met het camera-stickerknopje, je naam in
/// de brede letter, en de velden naam, e-mail en geboortedatum als rijen met
/// een smal hoofdletterlabel. Daaronder "Opslaan".
class NextAccountGroup extends ConsumerStatefulWidget {
  const NextAccountGroup({
    super.key,
    required this.teamId,
    required this.account,
  });

  final int teamId;
  final ProfileAccount account;

  @override
  ConsumerState<NextAccountGroup> createState() => _NextAccountGroupState();
}

class _NextAccountGroupState extends ConsumerState<NextAccountGroup> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  String? _birthdate;
  Object? _error;
  String? _nameError;
  bool _saving = false;
  bool _avatarBusy = false;
  bool _resending = false;

  ProfileController get _controller =>
      ref.read(profileControllerProvider(widget.teamId).notifier);

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _email = TextEditingController();
    _reset();
  }

  @override
  void didUpdateWidget(covariant NextAccountGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.account;
    final after = widget.account;
    if (before.name != after.name ||
        before.email != after.email ||
        before.pendingEmail != after.pendingEmail ||
        before.birthdate != after.birthdate) {
      _reset();
    }
  }

  void _reset() {
    final account = widget.account;
    _name.text = account.name;
    _email.text = account.email ?? account.pendingEmail ?? '';
    _birthdate = account.birthdate;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.profileNameRequired);
      unawaited(Haptics.error());
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _nameError = null;
      _error = null;
    });
    final email = _email.text.trim();
    final result = await _controller.updateAccount(
      name: name,
      email: email.isEmpty ? null : email,
      birthdate: _birthdate,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = result.error;
    });
    final error = result.error;
    if (error != null) {
      showProfileError(context, l10n.profileSaveFailed, error);
      return;
    }
    final sentTo = result.emailClaimSentTo;
    if (sentTo != null) {
      showProfileSuccess(
        context,
        l10n.profileEmailClaimTitle,
        body: l10n.profileEmailClaimBody(sentTo),
      );
    } else {
      showProfileSuccess(context, l10n.profileSaved);
    }
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _resending = true);
    final error = await _controller.resendEmailClaim();
    if (!mounted) return;
    setState(() => _resending = false);
    if (error != null) {
      showProfileError(context, l10n.profileSaveFailed, error);
    } else {
      showProfileSuccess(context, l10n.profileEmailResent);
    }
  }

  Future<void> _pickBirthdate() async {
    unawaited(Haptics.selection());
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = parseProfileDate(_birthdate);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? DateTime(today.year - 25, today.month),
      firstDate: DateTime(1900),
      lastDate: today,
    );
    if (picked != null && mounted) {
      setState(() => _birthdate = formatProfileIsoDate(picked));
    }
  }

  Future<void> _newAvatar() async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    final source = await showAppSheet<AvatarSource>(
      context: context,
      title: l10n.profileAvatarUpload,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: const ValueKey('profile-avatar-camera'),
            leading: const Icon(PhosphorIconsRegular.camera),
            title: Text(l10n.profileAvatarCamera),
            onTap: () => Navigator.of(context).pop(AvatarSource.camera),
          ),
          ListTile(
            key: const ValueKey('profile-avatar-gallery'),
            leading: const Icon(PhosphorIconsRegular.image),
            title: Text(l10n.profileAvatarGallery),
            onTap: () => Navigator.of(context).pop(AvatarSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _avatarBusy = true);
    final result = await _controller.pickAndUploadAvatar(source);
    if (!mounted) return;
    setState(() => _avatarBusy = false);
    if (result.cancelled) return;
    final error = result.error;
    if (error != null) {
      showProfileError(context, l10n.profileAvatarFailed, error);
    } else {
      showProfileSuccess(context, l10n.profileAvatarSaved);
    }
  }

  Future<void> _removeAvatar() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmProfileAction(
      context,
      question: l10n.profileAvatarRemoveConfirm,
      confirmLabel: l10n.profileDelete,
    );
    if (!ok || !mounted) return;
    setState(() => _avatarBusy = true);
    final error = await _controller.removeAvatar();
    if (!mounted) return;
    setState(() => _avatarBusy = false);
    if (error != null) {
      showProfileError(context, l10n.profileAvatarRemoveFailed, error);
    } else {
      showProfileSuccess(context, l10n.profileAvatarRemoved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final account = widget.account;
    final pending = account.pendingEmail;
    final birthdate = _birthdate;
    final dark = AssistjeDesign.of(context).dark;
    // Licht: `.fld input` (Figtree 600 17); donker de oude 500 16.
    final fieldStyle = dark
        ? TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: t.ink)
        : SettingsFieldRow.boardValueStyle(t);
    final placeholderStyle = TextStyle(
      fontSize: dark ? 16 : 17,
      fontWeight: FontWeight.w400,
      color: t.muted,
    );

    // Een adres telt pas als je kunt laten zien dat je erbij kunt (zie
    // `EmailClaim` in vogels3); de regel onder de groep zegt wat er nog moet.
    final Widget? footer;
    if (pending != null) {
      footer = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsFooter(
            l10n.profileEmailPending(pending),
            key: const ValueKey('profile-email-pending'),
            color: profileAmber600,
          ),
          if (account.email == null)
            TextButton(
              key: const ValueKey('profile-email-resend'),
              onPressed: _resending ? null : _resend,
              style: TextButton.styleFrom(
                foregroundColor: t.ink,
                textStyle: const TextStyle(
                  // Een knopstijl erft het lettertype van het thema niet.
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12,
                  decoration: TextDecoration.underline,
                ),
              ),
              child: Text(l10n.profileEmailResend),
            ),
        ],
      );
    } else if (account.email == null) {
      footer = SettingsFooter(l10n.profileEmailMissing);
    } else {
      footer = null;
    }

    return Column(
      key: const ValueKey('profile-account'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          footer: footer,
          children: [
            if (!dark)
              _BoardAccountTop(
                name: account.name,
                url: account.avatarUrl,
                busy: _avatarBusy,
                onPick: _newAvatar,
                onRemove: _removeAvatar,
              )
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    _AvatarSticker(
                      name: account.name,
                      url: account.avatarUrl,
                      busy: _avatarBusy,
                      onPick: _newAvatar,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesignType.wide(
                              fontSize: 18,
                              color: t.ink,
                              height: 1.25,
                            ),
                          ),
                          if (account.avatarUrl != null)
                            GestureDetector(
                              key: const ValueKey('profile-avatar-remove'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _avatarBusy ? null : _removeAvatar,
                              // Tikvlak van 44 pt: de ruimte onder de regel
                              // hoort erbij (de tekst staat waar hij stond).
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 44,
                                ),
                                alignment: AlignmentDirectional.topStart,
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  l10n.profileNextAvatarRemove,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: t.muted,
                                    decoration: TextDecoration.underline,
                                    decorationColor: t.muted,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            SettingsFieldRow(
              label: l10n.profileFieldName,
              textField: true,
              error: _nameError ?? profileFieldError(_error, 'name'),
              child: TextField(
                key: const ValueKey('profile-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                style: fieldStyle,
                decoration: _bare(context, null, placeholderStyle),
              ),
            ),
            SettingsFieldRow(
              label: l10n.profileFieldEmail,
              textField: true,
              error: profileFieldError(_error, 'email'),
              child: TextField(
                key: const ValueKey('profile-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                style: fieldStyle,
                decoration: _bare(
                  context,
                  l10n.profileEmailPlaceholder,
                  placeholderStyle,
                ),
              ),
            ),
            SettingsFieldRow(
              key: const ValueKey('profile-birthdate-row'),
              label: l10n.profileFieldBirthdate,
              error: profileFieldError(_error, 'birthdate'),
              onTap: _pickBirthdate,
              child: Text(
                birthdate == null
                    ? l10n.profileBirthdatePlaceholder
                    : formatProfileLongDate(birthdate),
                key: const ValueKey('profile-birthdate'),
                style: birthdate == null ? placeholderStyle : fieldStyle,
              ),
            ),
          ],
        ),
        // Bord: 14 tussen de groep en de knop (donker 12).
        SizedBox(height: dark ? 12 : 14),
        // Bord: 52 hoog. De knop zelf is `md` (44) en groeit hier mee; de
        // letter (15/700) blijft die van [PrimaryButton].
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: dark ? 0 : 52),
          child: PrimaryButton(
            key: const ValueKey('profile-save'),
            label: l10n.profileSave,
            expand: true,
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ),
      ],
    );
  }

  static InputDecoration _bare(
    BuildContext context,
    String? hint,
    TextStyle hintStyle,
  ) => InputDecoration(
    isDense: true,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    filled: false,
    contentPadding: settingsFieldPaddingOf(context),
    hintText: hint,
    hintStyle: hintStyle,
  );
}

/// De bovenrij van het bord Profiel (licht, `.grp` eerste rij): 14/16, de
/// avatar van 68 met inkrand (initialen Archivo Black 22 op lila, of de
/// foto), het camerastickertje rechtsonder over de rand, en daarnaast je naam
/// in Archivo Black 22 met "Foto verwijderen" eronder.
///
/// Het stickertje ligt in de [Stack] van de hele rij, niet in die van de
/// avatar: zo valt zijn tikvlak van 44 ook buiten de avatar binnen de rij.
/// Daarom staat de avatar bovenaan (niet gecentreerd) en wordt de tekst naast
/// hem gecentreerd.
class _BoardAccountTop extends StatelessWidget {
  const _BoardAccountTop({
    required this.name,
    required this.url,
    required this.busy,
    required this.onPick,
    required this.onRemove,
  });

  final String name;
  final String? url;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  static const double _avatar = 68;
  static const double _sticker = 34;
  static const double _tap = 44;
  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 14,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final url = this.url;
    final hasPhoto = url != null && url.isNotEmpty;

    final avatar = Semantics(
      button: true,
      label: l10n.profileNextAvatarPick,
      child: GestureDetector(
        key: const ValueKey('profile-avatar'),
        onTap: busy ? null : onPick,
        child: Container(
          key: const ValueKey('profile-avatar-circle'),
          width: _avatar,
          height: _avatar,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            color: AssistjeDesign.lilac,
            shape: BoxShape.circle,
          ),
          foregroundDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    AppAvatar.initialsOf(name),
                    key: const ValueKey('profile-avatar-initials'),
                    style: DesignType.wide(
                      fontSize: 22,
                      color: AssistjeDesign.ink,
                      height: 1,
                    ),
                  ),
                ),
              ),
              if (hasPhoto)
                Image.network(
                  url,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              if (busy)
                const ColoredBox(
                  color: Color(0x4D000000),
                  child: Center(
                    child: AppSpinner(strokeWidth: 2.5, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final text = Container(
      constraints: const BoxConstraints(minHeight: _avatar),
      alignment: AlignmentDirectional.centerStart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            key: const ValueKey('profile-account-name'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: DesignType.wide(fontSize: 22, color: t.ink, height: 1.1),
          ),
          if (hasPhoto)
            GestureDetector(
              key: const ValueKey('profile-avatar-remove'),
              behavior: HitTestBehavior.opaque,
              onTap: busy ? null : onRemove,
              // Tikvlak van 44 pt; de tekst staat waar het bord hem zet
              // (2 onder de naam, gecentreerd in 28), de rest van het
              // tikvlak loopt eronder door.
              child: Container(
                constraints: const BoxConstraints(minHeight: _tap),
                alignment: AlignmentDirectional.topStart,
                padding: const EdgeInsets.only(top: 7),
                child: Text(
                  l10n.profileNextAvatarRemove,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: t.muted,
                    decoration: TextDecoration.underline,
                    decorationColor: t.muted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return Stack(
      children: [
        Padding(
          padding: _padding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              const SizedBox(width: 16),
              Expanded(child: text),
            ],
          ),
        ),
        // Bord: `right: -10px; bottom: -6px` op de avatar; het tikvlak van
        // 44 ligt er gecentreerd omheen.
        Positioned(
          left: _padding.left + _avatar + 10 - _sticker - (_tap - _sticker) / 2,
          top: _padding.top + _avatar + 6 - _sticker - (_tap - _sticker) / 2,
          child: Semantics(
            button: true,
            label: l10n.profileNextAvatarOther,
            container: true,
            onTap: busy ? null : onPick,
            excludeSemantics: true,
            child: _BoardCameraSticker(onTap: busy ? null : onPick),
          ),
        ),
      ],
    );
  }
}

/// De camera van het bord (`Foto wijzigen`): wit huisje met inklijn.
const String _boardCameraSvg =
    '<svg viewBox="0 0 24 24"><path d="M3 9a2 2 0 0 1 2-2h2.4l1.6-2.4h6l1.6 '
    '2.4H19a2 2 0 0 1 2 2v8.4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2Z" fill="#fff" '
    'stroke="#0c120d" stroke-width="1.5" stroke-linejoin="round"/><circle '
    'cx="12" cy="13" r="3.4" fill="#fff" stroke="#0c120d" '
    'stroke-width="1.5"/><circle cx="12" cy="13" r="1.3" fill="#0c120d"/>'
    '</svg>';

/// Het camerastickertje (licht): 34, ijs, ronding 11, inkrand, schaduw 2,
/// 8 graden scheef, in een tikvlak van 44. Ingedrukt schuift het in zijn
/// schaduw.
class _BoardCameraSticker extends StatefulWidget {
  const _BoardCameraSticker({required this.onTap});

  final VoidCallback? onTap;

  @override
  State<_BoardCameraSticker> createState() => _BoardCameraStickerState();
}

class _BoardCameraStickerState extends State<_BoardCameraSticker> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final enabled = widget.onTap != null;
    final pressed = _pressed && enabled;
    final offset = design.pressedOffset(StickerLift.dot);
    return GestureDetector(
      key: const ValueKey('profile-avatar-sticker'),
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTap: widget.onTap,
      child: SizedBox.square(
        dimension: _BoardAccountTop._tap,
        child: Center(
          child: Opacity(
            opacity: enabled ? 1 : 0.6,
            child: Transform.rotate(
              key: const ValueKey('profile-avatar-sticker-tilt'),
              angle: 8 * math.pi / 180,
              child: AnimatedContainer(
                key: const ValueKey('profile-avatar-sticker-face'),
                duration: const Duration(milliseconds: 90),
                transform: pressed
                    ? Matrix4.translationValues(offset.dx, offset.dy, 0)
                    : Matrix4.identity(),
                width: _BoardAccountTop._sticker,
                height: _BoardAccountTop._sticker,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AssistjeDesign.ice,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                  boxShadow: pressed
                      ? const []
                      : design.shadow(StickerLift.dot),
                ),
                child: SvgPicture.string(
                  _boardCameraSvg,
                  width: 20,
                  height: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// De foto (72 pt, rond) met rechtsonder het camera-stickerknopje: dezelfde
/// inkrand en harde schaduw als de plusknop. In het donker een dunne lichte
/// rand zonder schaduw.
class _AvatarSticker extends StatelessWidget {
  const _AvatarSticker({
    required this.name,
    required this.url,
    required this.busy,
    required this.onPick,
  });

  final String name;
  final String? url;
  final bool busy;
  final VoidCallback onPick;

  static const double _size = 72;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final url = this.url;
    final initials = Center(
      child: Text(
        AppAvatar.initialsOf(name),
        style: DesignType.cond(fontSize: 20, color: t.muted),
      ),
    );

    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            button: true,
            label: l10n.profileNextAvatarPick,
            child: GestureDetector(
              key: const ValueKey('profile-avatar'),
              onTap: busy ? null : onPick,
              child: Container(
                width: _size,
                height: _size,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: t.raised,
                  shape: BoxShape.circle,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    initials,
                    if (url != null && url.isNotEmpty)
                      Image.network(
                        url,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    if (busy)
                      const ColoredBox(
                        color: Color(0x4D000000),
                        child: Center(
                          child: AppSpinner(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Semantics(
              button: true,
              label: l10n.profileNextAvatarOther,
              container: true,
              onTap: busy ? null : onPick,
              excludeSemantics: true,
              child: _StickerCameraButton(
                onTap: busy ? null : onPick,
                design: design,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickerCameraButton extends StatefulWidget {
  const _StickerCameraButton({required this.onTap, required this.design});

  final VoidCallback? onTap;
  final AssistjeDesign design;

  @override
  State<_StickerCameraButton> createState() => _StickerCameraButtonState();
}

class _StickerCameraButtonState extends State<_StickerCameraButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = widget.design.dark;
    final enabled = widget.onTap != null;
    final pressed = _pressed && !dark;
    return GestureDetector(
      key: const ValueKey('profile-avatar-sticker'),
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.6,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          transform: Matrix4.translationValues(0, pressed ? 2 : 0, 0),
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: dark ? t.surface : Colors.white,
            shape: BoxShape.circle,
            border: dark
                ? Border.all(color: t.line)
                : Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
            boxShadow: pressed
                ? const []
                : widget.design.shadow(StickerLift.dot),
          ),
          child: Icon(
            PhosphorIconsBold.camera,
            size: 16,
            color: dark ? t.ink : AssistjeDesign.ink,
          ),
        ),
      ),
    );
  }
}
