import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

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

/// Het profielformulier in de nieuwe stijl (de eerste groep van
/// `Pages/Profile/Edit.tsx`): foto met het camera-stickerknopje, je naam in
/// de brede letter, en de velden naam, e-mail en geboortedatum als rijen met
/// een smal hoofdletterlabel. Daaronder "Opslaan".
///
/// Zelfde werking als de klassieke `AccountCard`.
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
    const fieldStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w500);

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
                            child: Padding(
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
              error: _nameError ?? profileFieldError(_error, 'name'),
              child: TextField(
                key: const ValueKey('profile-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                style: fieldStyle.copyWith(color: t.ink),
                decoration: _bare(null, t),
              ),
            ),
            SettingsFieldRow(
              label: l10n.profileFieldEmail,
              error: profileFieldError(_error, 'email'),
              child: TextField(
                key: const ValueKey('profile-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                style: fieldStyle.copyWith(color: t.ink),
                decoration: _bare(l10n.profileEmailPlaceholder, t),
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
                style: birthdate == null
                    ? TextStyle(fontSize: 16, color: t.muted)
                    : fieldStyle.copyWith(color: t.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          key: const ValueKey('profile-save'),
          label: l10n.profileSave,
          expand: true,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }

  static InputDecoration _bare(String? hint, AssistjeTokens t) =>
      InputDecoration(
        isDense: true,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        contentPadding: EdgeInsets.zero,
        hintText: hint,
        hintStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: t.muted,
        ),
      );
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
                            size: 20,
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
            boxShadow: pressed ? const [] : widget.design.hardShadow,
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
