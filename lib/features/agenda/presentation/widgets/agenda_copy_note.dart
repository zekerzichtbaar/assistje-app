import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Above an agenda that comes from this device: how old it is. Keeps trying to
/// get the real one.
class AgendaCopyNote extends StatelessWidget {
  const AgendaCopyNote({required this.from, required this.onRetry, super.key});

  final DateTime from;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final time = DateFormat('HH:mm', 'nl').format(from);
    final day = DateFormat('EEE d MMM', 'nl').format(from).replaceAll('.', '');
    return RetryWhileShown(
      onRetry: onRetry,
      child: Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            key: const ValueKey('agenda-copy-note'),
            children: [
              ExcludeSemantics(
                child: Icon(
                  PhosphorIconsBold.wifiSlash,
                  size: 18,
                  color: t.inkSoft,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  DateUtils.isSameDay(from, DateTime.now())
                      ? l10n.agendaCopyToday(time)
                      : l10n.agendaCopyEarlier(day, time),
                  style: TextStyle(fontSize: 14, color: t.inkSoft),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
