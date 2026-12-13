import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../absences/application/absences_controller.dart';
import '../../../absences/presentation/widgets/absences_ui.dart';
import '../../../settings/presentation/widgets/settings_ui.dart'
    show SettingsHint;
import '../../data/models/profile_models.dart';
import 'profile_ui.dart';
import 'settings_group.dart';

/// "20 dec" (zonder punt, zoals `toLocaleDateString('nl-NL')`).
String _short(String iso) {
  final date = parseProfileDate(iso);
  if (date == null) return iso;
  return DateFormat('d MMM', 'nl').format(date).replaceAll('.', '');
}

/// "20 dec 2026".
String _long(String iso) {
  final date = parseProfileDate(iso);
  if (date == null) return iso;
  return DateFormat('d MMM y', 'nl').format(date).replaceAll('.', '');
}

/// De groep "Afwezig" (`Profile/Edit.tsx`): blessure als schakelaarrij,
/// vakantie als rij die een sheet opent, en de vaste dagen als dagknoppen.
/// Met niets om te tonen geen groep.
///
/// Licht volgt het bord Profiel: een tekening van 26 voor elke rij en een
/// dichte inklijn ertussen.
class NextAbsenceGroup extends StatelessWidget {
  const NextAbsenceGroup({
    super.key,
    required this.teamId,
    required this.profile,
    required this.showInjury,
    required this.showVacation,
    required this.showStanding,
    required this.onInjuryChanged,
  });

  final int teamId;
  final Profile profile;
  final bool showInjury;
  final bool showVacation;
  final bool showStanding;
  final ValueChanged<bool> onInjuryChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final player = profile.player;
    final standing = profile.standingAbsences;
    return SettingsGroup(
      key: const ValueKey('profile-group-absent'),
      label: l10n.profileNextGroupAbsent,
      inkDividers: true,
      children: [
        if (showInjury && player != null)
          NextInjuryRow(injured: player.isInjured, onChanged: onInjuryChanged),
        if (showVacation)
          NextVacationRow(teamId: teamId, vacations: profile.vacations),
        if (showStanding && standing != null)
          _StandingRow(teamId: teamId, standing: standing),
      ],
    );
  }
}

/// Geblesseerd: zolang je zo staat roze (licht) of rood (donker).
class NextInjuryRow extends StatelessWidget {
  const NextInjuryRow({
    super.key,
    required this.injured,
    required this.onChanged,
  });

  final bool injured;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return SettingsRow(
      key: const ValueKey('profile-injury'),
      leading: dark ? null : const Glyph(GlyphName.injury, size: 26),
      tone: injured ? SettingsRowTone.alert : SettingsRowTone.normal,
      title: injured ? l10n.profileInjuryActive : l10n.profileInjuryLabel,
      detail: l10n.profileNextInjuryBody,
      trailing: Semantics(
        label: l10n.profileInjuryLabel,
        child: appSwitch(
          context,
          key: const ValueKey('profile-injury-switch'),
          value: injured,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Vakantie als rij met een samenvatting; de periodes en het toevoegen
/// zitten in een sheet.
class NextVacationRow extends StatelessWidget {
  const NextVacationRow({
    super.key,
    required this.teamId,
    required this.vacations,
  });

  final int teamId;
  final List<ProfileVacation> vacations;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sorted = AbsencesState.sortVacations(vacations);
    final String summary;
    if (sorted.isEmpty) {
      summary = l10n.profileNextVacationEmpty;
    } else {
      final first = sorted.first;
      final range = l10n.profileVacationRange(
        _short(first.startsOn),
        _short(first.endsOn),
      );
      summary = sorted.length > 1
          ? l10n.profileNextVacationMore(range, sorted.length - 1)
          : range;
    }
    void open() {
      unawaited(Haptics.light());
      unawaited(showNextVacationSheet(context, teamId: teamId));
    }

    if (AssistjeDesign.of(context).dark) {
      return SettingsRow(
        key: const ValueKey('profile-vacations'),
        title: l10n.profileNextVacationTitle,
        detail: summary,
        onTap: open,
      );
    }

    // Licht (bord): de eerste periode als ijs-pil naast de titel; meer
    // periodes als "+N" erachter. Zonder periode de uitleg eronder.
    final t = AssistjeTokens.of(context);
    final String? pill;
    if (sorted.isEmpty) {
      pill = null;
    } else {
      final first = sorted.first;
      final range = l10n
          .profileVacationRange(_short(first.startsOn), _short(first.endsOn))
          .toUpperCase();
      pill = sorted.length > 1 ? '$range +${sorted.length - 1}' : range;
    }
    return InkWell(
      key: const ValueKey('profile-vacations'),
      onTap: open,
      child: ConstrainedBox(
        // `min-height: 54px; padding: 0 14px`.
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Glyph(GlyphName.vacation, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: pill == null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.profileNextVacationTitle,
                            style: SettingsRow.boardTitleStyle(t),
                          ),
                          Text(summary, style: SettingsRow.boardDetailStyle(t)),
                        ],
                      )
                    // Bij grote tekst schuift de pil onder de titel.
                    : Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            l10n.profileNextVacationTitle,
                            style: SettingsRow.boardTitleStyle(t),
                          ),
                          Semantics(
                            label: summary,
                            excludeSemantics: true,
                            child: _IcePill(pill),
                          ),
                        ],
                      ),
              ),
              const SizedBox(width: 12),
              SettingsRow.boardChevron,
            ],
          ),
        ),
      ),
    );
  }
}

/// De periode op het bord: ijs, inkrand, cond 13, padding 2/8. Past hij
/// niet op de regel, dan krimpt hij.
class _IcePill extends StatelessWidget {
  const _IcePill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('profile-vacation-pill'),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: AssistjeDesign.ice,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        style: DesignType.cond(
          fontSize: 13,
          color: AssistjeDesign.ink,
          height: 1.2,
          letterSpacing: 13 * 0.06,
        ),
      ),
    ),
  );
}

/// De vakantiesheet: je periodes (met weghalen) en een formulier om er een
/// toe te voegen.
Future<void> showNextVacationSheet(
  BuildContext context, {
  required int teamId,
}) => showAppSheet<void>(
  context: context,
  title: AppLocalizations.of(context).profileNextVacationTitle,
  scrollable: true,
  builder: (context) => _VacationSheet(teamId: teamId),
);

class _VacationSheet extends ConsumerStatefulWidget {
  const _VacationSheet({required this.teamId});

  final int teamId;

  @override
  ConsumerState<_VacationSheet> createState() => _VacationSheetState();
}

class _VacationSheetState extends ConsumerState<_VacationSheet> {
  final _note = TextEditingController();
  String? _startsOn;
  String? _endsOn;
  String? _formError;
  Object? _error;
  bool _busy = false;
  final Set<int> _removing = {};

  AbsencesController get _controller =>
      ref.read(absencesControllerProvider(widget.teamId).notifier);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool start}) async {
    unawaited(Haptics.selection());
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = parseProfileDate(start ? _startsOn : _endsOn);
    final from = parseProfileDate(_startsOn);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? (start ? today : from ?? today),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 3, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final iso = formatProfileIsoDate(picked);
      if (start) {
        _startsOn = iso;
      } else {
        _endsOn = iso;
      }
      _formError = null;
    });
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final startsOn = _startsOn;
    final endsOn = _endsOn;
    if (startsOn == null || endsOn == null) {
      unawaited(Haptics.error());
      setState(() => _formError = l10n.absencesVacationDatesRequired);
      return;
    }
    if (endsOn.compareTo(startsOn) < 0) {
      unawaited(Haptics.error());
      setState(() => _formError = l10n.absencesVacationEndBeforeStart);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _formError = null;
      _error = null;
    });
    final note = _note.text.trim();
    final error = await _controller.addVacation(
      startsOn: startsOn,
      endsOn: endsOn,
      note: note.isEmpty ? null : note,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      unawaited(Haptics.success());
      setState(() {
        _startsOn = null;
        _endsOn = null;
        _note.clear();
      });
    } else if (absencesFieldError(error, 'starts_on') == null &&
        absencesFieldError(error, 'ends_on') == null) {
      showAbsencesError(context, l10n.absencesSaveFailed, error);
    }
  }

  Future<void> _remove(ProfileVacation vacation) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      message: l10n.absencesVacationRemoveConfirm,
      confirmLabel: l10n.absencesDelete,
      cancelLabel: l10n.absencesCancel,
      destructive: true,
      cancelKey: const ValueKey('vacation-remove-cancel'),
      confirmKey: const ValueKey('vacation-remove-confirm'),
    );
    if (!ok || !mounted) return;
    unawaited(Haptics.light());
    setState(() => _removing.add(vacation.id));
    final error = await _controller.removeVacation(vacation.id);
    if (!mounted) return;
    setState(() => _removing.remove(vacation.id));
    if (error != null) {
      showAbsencesError(context, l10n.absencesRemoveFailed, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final vacations =
        ref.watch(absencesControllerProvider(widget.teamId)).value?.vacations ??
        const <ProfileVacation>[];
    final dark = AssistjeDesign.of(context).dark;
    // Licht: zoals het invoerveld van het thema (crème, inkrand, 14).
    final fieldRadius = BorderRadius.circular(
      dark ? AssistjeTokens.radiusXl : AssistjeDesign.buttonRadius,
    );
    final inputDecoration = BoxDecoration(
      color: dark ? t.surface : t.raised,
      borderRadius: fieldRadius,
      border: dark
          ? Border.all(color: t.line)
          : Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
    );

    Widget dateField({
      required Key key,
      required String label,
      required String? value,
      required String? error,
      required VoidCallback onTap,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dark)
          Text(label, style: TextStyle(fontSize: 12, color: t.muted))
        else
          Text(label.toUpperCase(), style: SettingsFieldRow.boardLabelStyle(t)),
        SizedBox(height: dark ? 4 : 6),
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: key,
            onTap: _busy ? null : onTap,
            borderRadius: fieldRadius,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: inputDecoration,
              child: Text(
                value == null
                    ? l10n.absencesVacationPickDate
                    : formatProfileDate(value),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: value == null || dark
                      ? FontWeight.w400
                      : FontWeight.w600,
                  color: value == null ? t.muted : t.ink,
                ),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              error,
              style: dark
                  ? const TextStyle(fontSize: 13, color: StatusColors.red600)
                  : SettingsHint.boardErrorStyle,
            ),
          ),
      ],
    );

    return Column(
      key: const ValueKey('profile-vacation-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.profileNextVacationIntro,
          style: TextStyle(fontSize: 14, color: t.muted),
        ),
        const SizedBox(height: 20),
        if (vacations.isNotEmpty) ...[
          // Licht: een witte kaart met inkrand zonder schaduw (hij toont
          // alleen; de prullenbakjes zijn de knoppen).
          Container(
            key: const ValueKey('profile-vacation-list'),
            foregroundDecoration: dark
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      AssistjeDesign.cardRadius,
                    ),
                    border: AppCard.border(context),
                  ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                dark ? AssistjeTokens.radius2xl : AssistjeDesign.cardRadius,
              ),
              child: ColoredBox(
                color: dark ? t.raised : t.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, vacation) in vacations.indexed) ...[
                      if (index > 0) const StickerDivider(),
                      _VacationLine(
                        vacation: vacation,
                        removing: _removing.contains(vacation.id),
                        onRemove: () => _remove(vacation),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: dateField(
                key: const ValueKey('profile-vacation-from'),
                label: l10n.absencesVacationFrom,
                value: _startsOn,
                error: absencesFieldError(_error, 'starts_on'),
                onTap: () => _pick(start: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: dateField(
                key: const ValueKey('profile-vacation-to'),
                label: l10n.absencesVacationTo,
                value: _endsOn,
                error: absencesFieldError(_error, 'ends_on'),
                onTap: () => _pick(start: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l10n.profileNextVacationNote,
          style: TextStyle(fontSize: dark ? 12 : 13, color: t.muted),
        ),
        const SizedBox(height: 4),
        TextField(
          key: const ValueKey('profile-vacation-note'),
          controller: _note,
          maxLength: 80,
          enabled: !_busy,
          decoration: InputDecoration(
            hintText: l10n.profileNextVacationNoteHint,
            counterText: '',
          ),
        ),
        if (_formError != null || isFormLevelValidation(_error))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _formError ?? absencesErrorText(l10n, _error),
              key: const ValueKey('profile-vacation-error'),
              style: dark
                  ? const TextStyle(fontSize: 13, color: StatusColors.red600)
                  : SettingsHint.boardErrorStyle,
            ),
          ),
        const SizedBox(height: 12),
        PrimaryButton(
          key: const ValueKey('profile-vacation-add'),
          label: l10n.profileNextVacationAdd,
          expand: true,
          loading: _busy,
          onPressed: _busy ? null : _submit,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _VacationLine extends StatelessWidget {
  const _VacationLine({
    required this.vacation,
    required this.removing,
    required this.onRemove,
  });

  final ProfileVacation vacation;
  final bool removing;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final note = vacation.note?.trim();
    final dark = AssistjeDesign.of(context).dark;
    return Padding(
      key: ValueKey('profile-vacation-${vacation.id}'),
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.profileVacationRange(
                      _long(vacation.startsOn),
                      _long(vacation.endsOn),
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: dark ? null : FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                  if (note != null && note.isNotEmpty)
                    Text(
                      note,
                      style: TextStyle(
                        fontSize: dark ? 12 : 13,
                        color: t.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (removing)
            const Padding(padding: EdgeInsets.all(12), child: AppSpinner())
          else
            IconButton(
              key: ValueKey('profile-vacation-remove-${vacation.id}'),
              tooltip: l10n.absencesDelete,
              onPressed: onRemove,
              icon: Icon(PhosphorIconsRegular.trash, size: 18, color: t.muted),
            ),
        ],
      ),
    );
  }
}

/// "Vaste dagen dat je niet kunt": de trainingsdagen als knoppen; aantikken
/// zet de trainingen op die dag meteen op afwezig, nog eens tikken draait dat
/// terug (`StandingAbsenceDays.tsx`).
class _StandingRow extends ConsumerStatefulWidget {
  const _StandingRow({required this.teamId, required this.standing});

  final int teamId;
  final StandingAbsences standing;

  @override
  ConsumerState<_StandingRow> createState() => _StandingRowState();
}

class _StandingRowState extends ConsumerState<_StandingRow> {
  static const _names = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];

  int? _busy;

  /// Wat er net getikt is, tot het profiel opnieuw binnen is.
  final Map<int, bool> _optimistic = {};

  @override
  void didUpdateWidget(covariant _StandingRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.standing != widget.standing) _optimistic.clear();
  }

  static String _name(int weekday) {
    final iso = weekday == 0 ? 7 : weekday;
    return iso >= 1 && iso <= 7 ? _names[iso - 1] : '$weekday';
  }

  Future<void> _toggle(int weekday) async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    final before = _isOn(weekday);
    setState(() {
      _busy = weekday;
      _optimistic[weekday] = !before;
    });
    // Zorgen dat de afwezigheidscontroller er is (hij leest het profiel).
    try {
      await ref.read(absencesControllerProvider(widget.teamId).future);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _optimistic.remove(weekday);
      });
      showAbsencesError(context, l10n.absencesSaveFailed, error);
      return;
    }
    if (!mounted) return;
    final result = await ref
        .read(absencesControllerProvider(widget.teamId).notifier)
        .toggleStandingDay(weekday);
    if (!mounted) return;
    setState(() {
      _busy = null;
      _optimistic[weekday] = result.on;
    });
    if (result.error != null) {
      showAbsencesError(context, l10n.absencesSaveFailed, result.error);
    }
  }

  bool _isOn(int weekday) =>
      _optimistic[weekday] ?? widget.standing.isAbsentOn(weekday);

  /// Licht: een stickerpil van 40 met inkrand; aan = roze (afwezig) met
  /// schaduw 2, uit = wit zonder. Tikvlak 44.
  Widget _boardDay(int weekday, {required bool on}) => Semantics(
    button: true,
    toggled: on,
    child: Opacity(
      opacity: _busy != null ? 0.6 : 1,
      child: GestureDetector(
        key: ValueKey('profile-standing-$weekday'),
        behavior: HitTestBehavior.opaque,
        onTap: _busy != null ? null : () => _toggle(weekday),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: AnimatedContainer(
            key: ValueKey('profile-standing-$weekday-face'),
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: on ? AssistjeDesign.chosenAbsent : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
              boxShadow: on
                  ? AssistjeDesign.of(context).shadow(StickerLift.dot)
                  : null,
            ),
            // Niet uitrekken: de pil is zo breed als zijn dag.
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                _name(weekday),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AssistjeDesign.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _darkDay(int weekday, {required bool on}) {
    final t = AssistjeTokens.of(context);
    return Semantics(
      button: true,
      toggled: on,
      child: Opacity(
        opacity: _busy != null ? 0.6 : 1,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('profile-standing-$weekday'),
            customBorder: const StadiumBorder(),
            onTap: _busy != null ? null : () => _toggle(weekday),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Ink(
                decoration: ShapeDecoration(
                  color: on ? t.primary : t.raised,
                  shape: const StadiumBorder(),
                ),
                child: Container(
                  height: 40,
                  constraints: const BoxConstraints(minWidth: 48),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _name(weekday),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: on ? t.primaryContrast : t.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return SettingsRow(
      key: const ValueKey('profile-standing'),
      leading: dark ? null : const Glyph(GlyphName.agenda, size: 26),
      title: l10n.profileStandingTitle,
      detail: l10n.profileNextStandingBody,
      // Een pil is 40 pt hoog; het tikvlak 44 pt (2 pt erboven en eronder,
      // die van de tussenruimte afgaan, zodat alles blijft staan). In licht
      // onder de titel, naast de tekening.
      child: Padding(
        padding: EdgeInsets.only(top: 10, left: dark ? 0 : 26 + 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final weekday in widget.standing.choices)
              dark
                  ? _darkDay(weekday, on: _isOn(weekday))
                  : _boardDay(weekday, on: _isOn(weekday)),
          ],
        ),
      ),
    );
  }
}
