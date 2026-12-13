import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../fines/application/money.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/savings_controller.dart';
import '../data/models/savings_models.dart';
import '../data/savings_repository.dart';
import 'widgets/savings_ui.dart';

/// Hoogste bedrag per maand/persoon (`amount` max 100000 euro).
const int maxSavingsAmountCents = 10000000;

/// "Nieuwe spaarpot" / "Pot bewerken" (`Pages/Savings/Form` in de PWA).
///
/// Laadt de keuzelijsten (`create`, of bij [potId] `edit` met de huidige
/// waarden). [onSubmit] doet het verzoek en geeft de fout terug; bij succes
/// sluit het scherm met `true`. Een 422 blijft in het formulier staan.
class SavingsFormScreen extends ConsumerWidget {
  const SavingsFormScreen({
    super.key,
    required this.teamId,
    required this.onSubmit,
    this.potId,
    this.eventId,
    this.today,
  });

  final int teamId;
  final int? potId;

  /// Een activiteit om voor te zetten (`?event=`), alleen bij nieuw.
  final int? eventId;
  final Future<Object?> Function(SavingsPotDraft draft) onSubmit;

  /// Voor tests: "nu" (standaard startmaand).
  final DateTime? today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final side = savingsSide(context);
    final query = (teamId: teamId, potId: potId, eventId: eventId);
    final async = ref.watch(savingsFormOptionsProvider(query));
    final options = async.value;

    final Widget body;
    if (options != null) {
      body = Reveal(
        child: _SavingsForm(
          options: options,
          onSubmit: onSubmit,
          today: today ?? DateTime.now(),
        ),
      );
    } else if (async.hasError) {
      body = ListView(
        padding: EdgeInsets.all(side),
        children: [
          EmptyState(
            key: const ValueKey('savings-form-load-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.savingsFormLoadError,
            description: savingsLoadErrorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('savings-form-retry'),
              label: l10n.retry,
              onPressed: () =>
                  ref.invalidate(savingsFormOptionsProvider(query)),
            ),
          ),
        ],
      );
    } else {
      body = Padding(
        padding: EdgeInsets.all(side),
        child: const Column(
          key: ValueKey('savings-form-loading'),
          children: [
            Skeleton(height: 220, radius: AssistjeTokens.radius2xl),
            SizedBox(height: 12),
            Skeleton(height: 160, radius: AssistjeTokens.radius2xl),
          ],
        ),
      );
    }

    final title = potId == null
        ? l10n.savingsFormNewTitle
        : l10n.savingsFormEditTitle;
    if (!dark) {
      // Licht: de stickerkop, doorzichtig zodat de maaibanen doorlopen.
      return Scaffold(
        key: const ValueKey('savings-form-screen'),
        appBar: SavingsBoardBar(title: title),
        body: SafeArea(top: false, child: body),
      );
    }
    return Scaffold(
      key: const ValueKey('savings-form-screen'),
      appBar: AppBar(
        backgroundColor: t.sunken,
        title: Text(
          potId == null ? l10n.savingsFormNewTitle : l10n.savingsFormEditTitle,
        ),
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _SavingsForm extends StatefulWidget {
  const _SavingsForm({
    required this.options,
    required this.onSubmit,
    required this.today,
  });

  final SavingsFormOptions options;
  final Future<Object?> Function(SavingsPotDraft draft) onSubmit;
  final DateTime today;

  @override
  State<_SavingsForm> createState() => _SavingsFormState();
}

class _SavingsFormState extends State<_SavingsForm> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _goal;
  late final TextEditingController _months;
  late SavingsScope _scope;
  late bool _includeGuests;
  late bool _withoutAmount;
  late String _startMonth;
  late Set<String> _members;
  int? _eventId;
  bool _busy = false;
  bool _tried = false;
  Object? _error;

  /// Laatst gekozen aantal maanden bij "Per maand" (terug van "Eenmalig").
  String _lastMonths = '11';

  List<SavingsEvent> get _activities => widget.options.activities;

  SavingsEvent? get _linked {
    final id = _eventId;
    if (id == null) return null;
    for (final a in _activities) {
      if (a.id == id) return a;
    }
    return null;
  }

  bool get _oneOff => _months.text.trim() == '1';

  @override
  void initState() {
    super.initState();
    final pot = widget.options.pot;
    SavingsEvent? preset;
    if (pot == null && widget.options.presetEventId != null) {
      for (final a in _activities) {
        if (a.id == widget.options.presetEventId) preset = a;
      }
    }
    _name = TextEditingController(text: pot?.name ?? preset?.title ?? '');
    _amount = TextEditingController(
      text: pot?.amount == null
          ? ''
          : centsToInput((pot!.amount! * 100).round()),
    );
    _withoutAmount = pot?.withoutAmount ?? false;
    final goal = pot?.goal;
    _goal = TextEditingController(
      text: goal == null ? '' : centsToInput((goal * 100).round()),
    );
    _months = TextEditingController(
      text: pot != null
          ? '${pot.months}'
          : preset != null
          ? '1'
          : '11',
    );
    _scope =
        pot?.scope ?? (preset != null ? SavingsScope.event : SavingsScope.all);
    if (_scope == SavingsScope.unknown) _scope = SavingsScope.all;
    _includeGuests = pot?.includeGuests ?? false;
    final presetStart = preset?.startsAt;
    _startMonth =
        pot?.startMonth ??
        (presetStart != null
            ? ymOf(presetStart.toLocal())
            : ymOf(widget.today));
    if (parseYm(_startMonth) == null) _startMonth = ymOf(widget.today);
    _members = {...?pot?.members};
    _eventId = pot?.eventId ?? preset?.id;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _goal.dispose();
    _months.dispose();
    super.dispose();
  }

  int? get _amountCents {
    final cents = parseEuroToCents(_amount.text);
    if (cents == null || cents <= 0 || cents > maxSavingsAmountCents) {
      return null;
    }
    return cents;
  }

  /// `null` = leeg (geen doel); `-1` = ongeldig.
  int? get _goalCents {
    if (_goal.text.trim().isEmpty) return null;
    final cents = parseEuroToCents(_goal.text);
    return cents == null || cents < 0 ? -1 : cents;
  }

  int? get _monthsValue {
    final months = int.tryParse(_months.text.trim());
    return months == null || months < 1 || months > 60 ? null : months;
  }

  void _setOneOff(bool on) {
    Haptics.selection();
    setState(() {
      if (on) {
        if (!_oneOff) _lastMonths = _months.text;
        _months.text = '1';
      } else if (_oneOff) {
        _months.text = _lastMonths == '1' ? '11' : _lastMonths;
      }
    });
  }

  /// Een activiteit kiezen zet de maand en deelnemers mee; loskoppelen haalt
  /// "Aangemeld" weg (die heeft dan geen bron meer).
  void _pickActivity(int? id) {
    SavingsEvent? activity;
    for (final a in _activities) {
      if (a.id == id) activity = a;
    }
    setState(() {
      _eventId = activity?.id;
      final startsAt = activity?.startsAt;
      if (startsAt != null) _startMonth = ymOf(startsAt.toLocal());
      if (activity != null) {
        _scope = SavingsScope.event;
        if (_name.text.trim().isEmpty) _name.text = activity.title;
      } else if (_scope == SavingsScope.event) {
        _scope = SavingsScope.all;
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    final name = _name.text.trim();
    final amount = _amountCents;
    final months = _monthsValue;
    final goal = _withoutAmount ? null : _goalCents;
    if (name.isEmpty ||
        (!_withoutAmount && amount == null) ||
        months == null ||
        goal == -1) {
      unawaited(Haptics.error());
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(
      SavingsPotDraft(
        name: name,
        scope: _scope,
        includeGuests: _includeGuests,
        withoutAmount: _withoutAmount,
        amountCents: _withoutAmount ? null : amount,
        goalCents: goal,
        startMonth: _startMonth,
        months: months,
        members: [
          for (final key in _members)
            if (_isKnownMember(key)) key,
        ],
        eventId: _eventId,
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    unawaited(Haptics.error());
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  bool _isKnownMember(String key) =>
      widget.options.people.players.any((p) => p.key == key) ||
      widget.options.people.staff.any((s) => s.key == key);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final label = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: t.inkSoft,
    );
    final error = _error;
    final oneOff = _oneOff;
    final linked = _linked;
    final people = widget.options.people;
    final scopes = [
      if (linked != null) SavingsScope.event,
      SavingsScope.all,
      SavingsScope.allStaff,
      SavingsScope.custom,
    ];
    final scope = scopes.contains(_scope) ? _scope : SavingsScope.all;
    final formMessage = savingsFormMessage(l10n, error);
    final dark = AssistjeDesign.of(context).dark;
    final side = savingsSide(context);
    final gap = savingsGap(context);
    // In de kaart: 16 tussen velden (donker), 14 in licht.
    final fieldGap = dark ? 16.0 : 14.0;

    /// Het label boven een veld: licht smalle hoofdletters in inkt.
    List<Widget> labelOf(String text) => dark
        ? [Text(text, style: label), const SizedBox(height: 4)]
        : [SettingsFieldLabel(text)];

    Widget fieldError(String field) {
      final message = savingsFieldError(error, field);
      if (message == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          message,
          key: ValueKey('savings-form-error-$field'),
          style: dark
              ? const TextStyle(fontSize: 13, color: StatusColors.red600)
              : SettingsHint.boardErrorStyle,
        ),
      );
    }

    // Wie er meedoet: in licht zegt Daan het bovenin (de enige Daan; een
    // formulierfout gaat voor), in donker het groene vlak bij de keuze.
    final scopeInfo = switch (scope) {
      SavingsScope.event =>
        _withoutAmount
            ? l10n.savingsFormEventInfoWithoutAmount(
                linked?.title ?? l10n.savingsFormEventFallback,
              )
            : l10n.savingsFormEventInfo(
                linked?.title ?? l10n.savingsFormEventFallback,
              ),
      SavingsScope.allStaff => l10n.savingsFormAllStaffInfo,
      SavingsScope.custom => l10n.savingsFormCustomInfo,
      _ => l10n.savingsFormAllInfo,
    };

    final amountField = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...labelOf(
          oneOff ? l10n.savingsFormAmountOneOff : l10n.savingsFormAmountMonthly,
        ),
        TextField(
          key: const ValueKey('savings-form-amount'),
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixText: '€ ',
            hintText: l10n.savingsFormAmountHint,
            errorText: _tried && _amountCents == null
                ? l10n.savingsFormAmountInvalid
                : null,
          ),
        ),
        fieldError('amount'),
      ],
    );

    final monthsField = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...labelOf(l10n.savingsFormMonths),
        TextField(
          key: const ValueKey('savings-form-months'),
          controller: _months,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            errorText: _tried && _monthsValue == null
                ? l10n.savingsFormMonthsInvalid
                : null,
          ),
        ),
        fieldError('months'),
      ],
    );

    return ListView(
      key: const ValueKey('savings-form'),
      padding: EdgeInsets.fromLTRB(side, 8, side, 24),
      children: [
        if (formMessage != null)
          SavingsFormError(
            formMessage,
            key: const ValueKey('savings-form-message'),
          )
        else if (!dark)
          Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: SettingsDaan(
              key: const ValueKey('savings-form-scope-info'),
              text: scopeInfo,
            ),
          ),
        // Licht: een kaart met velden heeft geen schaduw.
        AppCard(
          lifted: dark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...labelOf(l10n.savingsFormName),
              TextField(
                key: const ValueKey('savings-form-name'),
                controller: _name,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: l10n.savingsFormNameHint,
                  errorText: _tried && _name.text.trim().isEmpty
                      ? l10n.savingsFormNameRequired
                      : null,
                ),
              ),
              fieldError('name'),
              SizedBox(height: fieldGap),
              AppTabPills<bool>(
                key: const ValueKey('savings-form-frequency'),
                fullWidth: true,
                selected: oneOff,
                onChanged: _setOneOff,
                tabs: [
                  AppTabPill(value: false, label: l10n.savingsFormMonthly),
                  AppTabPill(value: true, label: l10n.savingsFormOneOff),
                ],
              ),
              if (_activities.isNotEmpty) ...[
                SizedBox(height: fieldGap),
                ...labelOf(l10n.savingsFormActivity),
                AppSelectField<int?>(
                  key: const ValueKey('savings-form-activity'),
                  value: _eventId,
                  sheetTitle: l10n.savingsFormActivity,
                  onChanged: _busy ? null : _pickActivity,
                  options: [
                    AppSelectOption(
                      value: null,
                      label: l10n.savingsFormNoActivity,
                    ),
                    for (final a in _activities)
                      AppSelectOption(
                        value: a.id,
                        label: _activityLabel(l10n, a),
                      ),
                  ],
                ),
                fieldError('event_id'),
              ],
              SizedBox(height: fieldGap),
              // Zonder bedrag wordt de pot een afvinklijst: dezelfde lijst,
              // zonder geld. Bv. wie zijn krat bier al inleverde na zijn
              // verjaardag.
              if (!dark)
                SettingsToggleRow(
                  title: l10n.savingsFormWithoutAmount,
                  subtitle: l10n.savingsFormWithoutAmountInfo,
                  value: _withoutAmount,
                  inset: true,
                  switchKey: const ValueKey('savings-form-without-amount'),
                  onChanged: _busy
                      ? null
                      : (on) {
                          Haptics.selection();
                          setState(() => _withoutAmount = on);
                        },
                )
              else
                AppCard(
                  color: t.raised,
                  radius: AssistjeTokens.radiusXl,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.savingsFormWithoutAmount,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: t.ink,
                              ),
                            ),
                            Text(
                              l10n.savingsFormWithoutAmountInfo,
                              style: TextStyle(fontSize: 12, color: t.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        label: l10n.savingsFormWithoutAmount,
                        child: appSwitch(
                          context,
                          key: const ValueKey('savings-form-without-amount'),
                          value: _withoutAmount,
                          onChanged: _busy
                              ? null
                              : (on) {
                                  Haptics.selection();
                                  setState(() => _withoutAmount = on);
                                },
                        ),
                      ),
                    ],
                  ),
                ),
              if (!(oneOff && _withoutAmount)) SizedBox(height: fieldGap),
              if (oneOff) ...[
                if (!_withoutAmount) amountField,
              ] else if (_withoutAmount)
                monthsField
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: amountField),
                    const SizedBox(width: 12),
                    Expanded(child: monthsField),
                  ],
                ),
              SizedBox(height: fieldGap),
              ...labelOf(
                oneOff ? l10n.savingsFormMonth : l10n.savingsFormStartMonth,
              ),
              _MonthPicker(
                ym: _startMonth,
                enabled: !_busy,
                onChanged: (ym) => setState(() => _startMonth = ym),
              ),
              fieldError('start_month'),
              // Een afvinklijst heeft geen doelbedrag.
              if (!_withoutAmount) ...[
                SizedBox(height: fieldGap),
                ...labelOf(l10n.savingsFormGoal),
                TextField(
                  key: const ValueKey('savings-form-goal'),
                  controller: _goal,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixText: '€ ',
                    hintText: '—',
                    errorText: _tried && _goalCents == -1
                        ? l10n.savingsFormGoalInvalid
                        : null,
                  ),
                ),
                fieldError('goal'),
              ],
            ],
          ),
        ),
        SizedBox(height: dark ? 16 : gap),
        AppCard(
          lifted: dark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (dark) ...[
                Text(
                  l10n.savingsFormParticipants.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: t.muted,
                  ),
                ),
                const SizedBox(height: 12),
              ] else
                SettingsFieldLabel(l10n.savingsFormParticipants),
              // Pills die doorlopen naar een volgende regel: vier keuzes
              // passen niet altijd naast elkaar.
              Wrap(
                key: const ValueKey('savings-form-scope'),
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in scopes)
                    StickerChoicePill(
                      key: ValueKey('savings-form-scope-${s.apiValue}'),
                      label: _scopeLabel(l10n, s),
                      selected: s == scope,
                      onTap: () {
                        Haptics.selection();
                        setState(() => _scope = s);
                      },
                    ),
                ],
              ),
              fieldError('scope'),
              // Licht: geen lege ruimte onderin als er niets meer volgt.
              if (dark ||
                  scope == SavingsScope.custom ||
                  (scope != SavingsScope.event && people.hasGuests))
                const SizedBox(height: 12),
              if (scope == SavingsScope.custom) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in people.players)
                      StickerChoicePill(
                        key: ValueKey('savings-form-member-${p.key}'),
                        label: p.shirtNumber == null
                            ? p.name
                            : '${p.shirtNumber}  ${p.name}',
                        selected: _members.contains(p.key),
                        onTap: () => _toggleMember(p.key),
                      ),
                  ],
                ),
                if (people.staff.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  if (dark) ...[
                    Text(
                      l10n.savingsFormStaff.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: t.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ] else
                    SettingsFieldLabel(l10n.savingsFormStaff),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in people.staff)
                        StickerChoicePill(
                          key: ValueKey('savings-form-member-${s.key}'),
                          label: s.name,
                          selected: _members.contains(s.key),
                          onTap: () => _toggleMember(s.key),
                        ),
                    ],
                  ),
                ],
                fieldError('members'),
              ] else ...[
                if (dark) ...[
                  _InfoBox(
                    key: const ValueKey('savings-form-scope-info'),
                    text: scopeInfo,
                  ),
                ],
                if (scope != SavingsScope.event && people.hasGuests) ...[
                  if (dark) const SizedBox(height: 12),
                  if (!dark)
                    SettingsToggleRow(
                      title: l10n.savingsFormGuests,
                      subtitle: l10n.savingsFormGuestsInfo,
                      value: _includeGuests,
                      inset: true,
                      switchKey: const ValueKey('savings-form-guests'),
                      onChanged: (on) {
                        Haptics.selection();
                        setState(() => _includeGuests = on);
                      },
                    )
                  else
                    AppCard(
                      color: t.raised,
                      radius: AssistjeTokens.radiusXl,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.savingsFormGuests,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: t.ink,
                                  ),
                                ),
                                Text(
                                  l10n.savingsFormGuestsInfo,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: t.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Semantics(
                            label: l10n.savingsFormGuests,
                            child: appSwitch(
                              context,
                              key: const ValueKey('savings-form-guests'),
                              value: _includeGuests,
                              onChanged: (on) {
                                Haptics.selection();
                                setState(() => _includeGuests = on);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
        SizedBox(height: dark ? 16 : gap),
        if (dark)
          PrimaryButton(
            key: const ValueKey('savings-form-submit'),
            label: widget.options.pot == null
                ? l10n.savingsFormCreate
                : l10n.savingsFormSave,
            expand: true,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          )
        else
          SettingsSaveButton(
            key: const ValueKey('savings-form-submit'),
            label: widget.options.pot == null
                ? l10n.savingsFormCreate
                : l10n.savingsFormSave,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
      ],
    );
  }

  void _toggleMember(String key) {
    Haptics.selection();
    setState(() {
      if (!_members.remove(key)) _members.add(key);
    });
  }

  static String _activityLabel(AppLocalizations l10n, SavingsEvent a) {
    final startsAt = a.startsAt;
    final date = startsAt == null ? '' : savingsDateLongLabel(startsAt);
    return a.cancelled
        ? l10n.savingsFormActivityCancelled(a.title, date)
        : l10n.savingsFormActivityLabel(a.title, date);
  }
}

/// Label van een scope-keuze.
String _scopeLabel(AppLocalizations l10n, SavingsScope scope) =>
    switch (scope) {
      SavingsScope.all || SavingsScope.unknown => l10n.savingsScopeAll,
      SavingsScope.allStaff => l10n.savingsScopeAllStaff,
      SavingsScope.custom => l10n.savingsScopeCustom,
      SavingsScope.event => l10n.savingsScopeEvent,
    };

/// Maandkiezer: vorige / `november 2026` / volgende.
class _MonthPicker extends StatelessWidget {
  const _MonthPicker({
    required this.ym,
    required this.onChanged,
    required this.enabled,
  });

  final String ym;
  final ValueChanged<String> onChanged;
  final bool enabled;

  /// Licht: een crème vlak met inkrand zoals een invoerveld, de pijlen als
  /// stickerknoppen (44, schaduw), de maand 700 16 in inkt.
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    const ink = AssistjeDesign.ink;
    void shift(int delta) {
      Haptics.selection();
      onChanged(shiftYm(ym, delta));
    }

    return Container(
      key: const ValueKey('savings-form-start-month'),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(color: ink, width: AssistjeDesign.stickerBorder),
      ),
      child: Row(
        children: [
          StickerIconButton(
            tapKey: const ValueKey('savings-form-month-prev'),
            label: l10n.savingsFormPrevMonth,
            haptic: false,
            onTap: enabled ? () => shift(-1) : null,
            icon: const PhosphorIcon(
              PhosphorIconsBold.caretLeft,
              size: 18,
              color: ink,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              savingsMonthLong(ym),
              key: const ValueKey('savings-form-month-label'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          StickerIconButton(
            tapKey: const ValueKey('savings-form-month-next'),
            label: l10n.savingsFormNextMonth,
            haptic: false,
            onTap: enabled ? () => shift(1) : null,
            icon: const PhosphorIcon(
              PhosphorIconsBold.caretRight,
              size: 18,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return AppCard(
      key: const ValueKey('savings-form-start-month'),
      color: t.raised,
      radius: AssistjeTokens.radiusXl,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('savings-form-month-prev'),
            tooltip: l10n.savingsFormPrevMonth,
            onPressed: enabled
                ? () {
                    Haptics.selection();
                    onChanged(shiftYm(ym, -1));
                  }
                : null,
            icon: Icon(PhosphorIconsBold.caretLeft, size: 18, color: t.inkSoft),
          ),
          Expanded(
            child: Text(
              savingsMonthLong(ym),
              key: const ValueKey('savings-form-month-label'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: t.ink,
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('savings-form-month-next'),
            tooltip: l10n.savingsFormNextMonth,
            onPressed: enabled
                ? () {
                    Haptics.selection();
                    onChanged(shiftYm(ym, 1));
                  }
                : null,
            icon: Icon(
              PhosphorIconsBold.caretRight,
              size: 18,
              color: t.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

/// Groen uitlegvlak (wie doet er mee).
class _InfoBox extends StatelessWidget {
  const _InfoBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (!dark) {
      // Het "aanwezig"-groen van de agenda met een inkrand.
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AssistjeDesign.chosenPresent,
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
          border: Border.all(color: AssistjeDesign.ink, width: 1.5),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 14, color: AssistjeDesign.ink),
        ),
      );
    }
    // In het donker: een zacht groen vlak.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: StatusColors.emerald500.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14, color: StatusColors.emerald100),
      ),
    );
  }
}
