import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/presentation/widgets/event_match_field.dart';
import '../../application/agenda_items.dart';

/// De winterstop in de agenda: in de nieuwe stijl een stickerkaart met een
/// ijsblauw, besneeuwd veld en het aantal vrije dagen, anders een rustige kaart.
class WinterBreakCard extends StatelessWidget {
  const WinterBreakCard({super.key, required this.item});

  final AgendaBreakItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final next = AssistjeDesign.isNextOf(context);
    final until = l10n.agendaBreakUntil(
      DateFormat('EEEE d MMMM', 'nl').format(item.until),
    );
    final days = '${item.days} ${l10n.agendaBreakDays(item.days)}';

    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            until,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: t.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.agendaBreakQuiet,
            style: TextStyle(fontSize: 14, color: t.muted),
          ),
        ],
      ),
    );

    return Semantics(
      key: const ValueKey('agenda-winter-break'),
      container: true,
      label: '${l10n.agendaBreakLabel}, $days. $until',
      child: ExcludeSemantics(
        child: next
            ? MatchStickerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SnowField(days: item.days),
                    footer,
                  ],
                ),
              )
            : AppCard(
                padding: EdgeInsets.zero,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Icon(
                        PhosphorIconsBold.snowflake,
                        size: 22,
                        color: t.primary,
                      ),
                    ),
                    Expanded(child: footer),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Het veld met vallende sneeuw, de pil "Winterstop" en het aantal dagen.
class _SnowField extends StatelessWidget {
  const _SnowField({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final design = AssistjeDesign.of(context);
    return Container(
      height: 120,
      decoration: BoxDecoration(
        color: design.iceField,
        border: design.dark
            ? null
            : const Border(
                bottom: BorderSide(color: AssistjeDesign.ink, width: 2),
              ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: FieldMowPainter(stripe: design.iceFieldStripe),
            ),
          ),
          const Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Center(
              child: CustomPaint(
                size: Size(15, 48),
                painter: FieldBoxPainter(left: true),
              ),
            ),
          ),
          const Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Center(
              child: CustomPaint(
                size: Size(15, 48),
                painter: FieldBoxPainter(left: false),
              ),
            ),
          ),
          const Positioned.fill(child: _Snow()),
          Positioned(
            left: 14,
            top: 12,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    PhosphorIconsBold.snowflake,
                    size: 14,
                    color: AssistjeDesign.ink,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.agendaBreakLabel.toUpperCase(),
                    style: DesignType.cond(
                      fontSize: 12,
                      color: AssistjeDesign.ink,
                      height: 1,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, 0.4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$days',
                  key: const ValueKey('winter-break-days'),
                  style:
                      DesignType.cond(
                        fontSize: 44,
                        fontWeight: FontWeight.w800,
                        color: AssistjeDesign.ink,
                        height: 1,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.agendaBreakDays(days).toUpperCase(),
                  style: DesignType.cond(
                    fontSize: 12,
                    color: AssistjeDesign.ink,
                    height: 1,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// In widgettests staat de sneeuw stil: een eindeloze animatie laat
/// `pumpAndSettle` nooit klaar zijn.
final bool _inTest =
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Zachtjes vallende sneeuw; stil bij "beperk beweging".
class _Snow extends StatefulWidget {
  const _Snow();

  @override
  State<_Snow> createState() => _SnowState();
}

class _SnowState extends State<_Snow> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inTest || MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _SnowPainter(_controller)));
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  /// Vaste vlokken (x, startpositie, grootte, snelheid, slinger), zodat het
  /// elke keer hetzelfde rustige patroon is.
  static final List<(double, double, double, double, double)> _flakes = () {
    final random = math.Random(7);
    return [
      for (var i = 0; i < 24; i++)
        (
          random.nextDouble(),
          random.nextDouble(),
          1.2 + random.nextDouble() * 1.4,
          1 + random.nextInt(2).toDouble(),
          random.nextDouble() * math.pi * 2,
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    // Zacht wit met een klein ijsblauw schaduwtje eronder: zo blijven ze
    // zichtbaar op het lichte blauw zonder op belletjes te lijken.
    final paint = Paint()..color = Colors.white;
    final shade = Paint()
      ..color = AssistjeDesign.iceDarkStripe.withValues(alpha: 0.55);
    final t = progress.value;
    for (final (x, start, radius, speed, phase) in _flakes) {
      final y = (start + t * speed) % 1.0;
      final sway = math.sin(t * math.pi * 2 * speed + phase) * 6;
      final center = Offset(x * size.width + sway, y * (size.height + 10) - 5);
      canvas
        ..drawCircle(center.translate(0, radius * 0.45), radius, shade)
        ..drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) => false;
}
