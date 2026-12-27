import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../attendance/data/attendance_repository.dart';

/// Onder de reacties, alleen voor de trainer bij een komend event met nog
/// open plekken: "Daan port ze". Eén push naar wie nog niet reageerde; de
/// server laat dat één keer per 12 uur toe en zegt het anders zelf.
class EventNudgeButton extends ConsumerStatefulWidget {
  const EventNudgeButton({
    super.key,
    required this.teamId,
    required this.eventId,
    required this.open,
  });

  final int teamId;
  final int eventId;

  /// Hoeveel er nog open staan (voor het label).
  final int open;

  @override
  ConsumerState<EventNudgeButton> createState() => _EventNudgeButtonState();
}

class _EventNudgeButtonState extends ConsumerState<EventNudgeButton> {
  bool _busy = false;
  int? _sent;

  Future<void> _nudge() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final sent = await ref
          .read(attendanceRepositoryProvider)
          .nudge(widget.teamId, widget.eventId);
      if (!mounted) return;
      unawaited(Haptics.success());
      setState(() => _sent = sent);
      showPresenterNote(
        context,
        sent == 0 ? l10n.eventNudgeNobody : l10n.eventNudgeSent(sent),
        presenter: Presenter.daanTrainer,
      );
    } on Object catch (error) {
      if (!mounted) return;
      unawaited(Haptics.error());
      showAppToast(
        context,
        title: l10n.eventNudgeFailed,
        message: switch (error) {
          ThrottledException(:final message?) => message,
          ValidationException(:final message?) => message,
          NetworkException() => l10n.errorNetwork,
          _ => l10n.errorGeneric,
        },
        variant: AppToastVariant.error,
        closeLabel: l10n.close,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final sent = _sent;
    if (sent != null) {
      return Row(
        key: const ValueKey('event-nudge-done'),
        children: [
          const ExcludeSemantics(child: PresenterFace(size: 24)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.eventNudgeDone,
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          ),
        ],
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: SecondaryButton(
        key: const ValueKey('event-nudge'),
        label: l10n.eventNudge(widget.open),
        size: AppButtonSize.sm,
        loading: _busy,
        icon: const ExcludeSemantics(child: PresenterFace(size: 22)),
        onPressed: _busy ? null : _nudge,
      ),
    );
  }
}
