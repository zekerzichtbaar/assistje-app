import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../fines/application/money.dart';
import '../../../fines/presentation/widgets/fines_ui.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import 'savings_ui.dart';

/// Hoogste werkelijke kosten (zelfde grens als een bedrag: 100000 euro).
const int maxSettleCents = 10000000;

/// "Afrekenen": de werkelijke kosten invullen; toont het verschil met wat er
/// betaald is. [onSubmit] doet het verzoek en geeft de fout terug; bij
/// succes sluit de sheet met `true`. Een afvinklijst ([withoutAmount]) reken
/// je niet af: dan alleen die uitleg (de API geeft er een 422 op).
Future<bool?> showSettleSheet(
  BuildContext context, {
  required int paidCents,
  required bool finesEnabled,
  bool withoutAmount = false,
  int? currentCostCents,
  required Future<Object?> Function(int costCents) onSubmit,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<bool>(
    context: context,
    title: l10n.savingsSettleTitle,
    scrollable: true,
    builder: (context) => SettleForm(
      paidCents: paidCents,
      finesEnabled: finesEnabled,
      withoutAmount: withoutAmount,
      currentCostCents: currentCostCents,
      onSubmit: onSubmit,
    ),
  );
}

class SettleForm extends StatefulWidget {
  const SettleForm({
    super.key,
    required this.paidCents,
    required this.finesEnabled,
    required this.onSubmit,
    this.withoutAmount = false,
    this.currentCostCents,
  });

  final int paidCents;
  final bool finesEnabled;

  /// Afvinklijst zonder geld: niets af te rekenen.
  final bool withoutAmount;
  final int? currentCostCents;
  final Future<Object?> Function(int costCents) onSubmit;

  @override
  State<SettleForm> createState() => _SettleFormState();
}

class _SettleFormState extends State<SettleForm> {
  late final _cost = TextEditingController(
    text: widget.currentCostCents == null
        ? ''
        : centsToInput(widget.currentCostCents!),
  );
  bool _busy = false;
  bool _tried = false;
  Object? _error;

  @override
  void dispose() {
    _cost.dispose();
    super.dispose();
  }

  int? get _costCents {
    final cents = parseEuroToCents(_cost.text);
    if (cents == null || cents < 0 || cents > maxSettleCents) return null;
    return cents;
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    final cost = _costCents;
    if (cost == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(cost);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final error = _error;
    final cost = _costCents;
    final diff = cost == null ? null : widget.paidCents - cost;
    final formMessage = savingsFormMessage(l10n, error);
    final dark = AssistjeDesign.of(context).dark;

    // Licht: uitleg en fouten zegt Daan, klein en links (in een sheet).
    if (widget.withoutAmount) {
      return SavingsFormError(
        l10n.savingsSettleWithoutAmount,
        key: const ValueKey('savings-settle-without-amount'),
        inSheet: true,
      );
    }

    final diffText = diff == null
        ? null
        : [
            diff < 0
                ? l10n.savingsSettleDiffShortage(formatCents(diff.abs()))
                : l10n.savingsSettleDiffSurplus(formatCents(diff)),
            if (widget.finesEnabled)
              diff < 0
                  ? l10n.savingsSettleDiffFromPot
                  : l10n.savingsSettleDiffToPot,
          ].join('. ');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (formMessage != null)
          SavingsFormError(
            formMessage,
            key: const ValueKey('savings-settle-error'),
            inSheet: true,
          ),
        Text(
          l10n.savingsSettlePaid(formatCents(widget.paidCents)),
          key: const ValueKey('savings-settle-paid'),
          style: dark
              ? TextStyle(fontSize: 14, color: t.muted)
              : const TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: AssistjeDesign.ink,
                ),
        ),
        SizedBox(height: dark ? 12 : 14),
        if (dark) ...[
          Text(
            l10n.savingsSettleCostLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: t.inkSoft,
            ),
          ),
          const SizedBox(height: 4),
        ] else
          SettingsFieldLabel(l10n.savingsSettleCostLabel),
        TextField(
          key: const ValueKey('savings-settle-cost'),
          controller: _cost,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: '0,00',
            errorText:
                savingsFieldError(error, 'actual_cost') ??
                (_tried && cost == null ? l10n.savingsSettleCostInvalid : null),
          ),
        ),
        if (diffText != null && dark) ...[
          const SizedBox(height: 10),
          Text(
            diffText,
            key: const ValueKey('savings-settle-diff'),
            style: TextStyle(fontSize: 14, color: t.inkSoft),
          ),
        ],
        // Licht: het verschil als paneel (informeert, geen schaduw): een
        // tekort roze met schuldinkt, een overschot groen met winstinkt.
        if (diffText != null && !dark) ...[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('savings-settle-diff-panel'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: diff! < 0
                  ? AssistjeDesign.chosenAbsent
                  : AssistjeDesign.chosenPresent,
              borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
            child: Text(
              diffText,
              key: const ValueKey('savings-settle-diff'),
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: diff < 0 ? finesOwedInk : finesGainInk,
              ),
            ),
          ),
        ],
        SizedBox(height: dark ? 16 : 18),
        if (dark)
          PrimaryButton(
            key: const ValueKey('savings-settle-submit'),
            label: l10n.savingsSettleSubmit,
            expand: true,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          )
        else
          SettingsSaveButton(
            key: const ValueKey('savings-settle-submit'),
            label: l10n.savingsSettleSubmit,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
