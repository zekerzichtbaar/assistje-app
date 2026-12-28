import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../wrapped/data/wrapped_share.dart';
import '../../application/match_recap.dart';
import 'daan_chat.dart';

/// Daans nabeschouwing ín de eindstandkaart, onder het veld (zie
/// [EventMatchHero.recap]): de titel, wat Daan ervan vindt, wie er scoorden,
/// de
/// deelknop, en zodra de stemming dicht is de speler van de wedstrijd (de
/// pagina laat het losse stemblok dan weg). Het gedeelde plaatje
/// ([MatchRecapImage]) heeft ook de stand, want dat moet in de groepsapp op
/// zichzelf staan.
class EventRecapSection extends ConsumerStatefulWidget {
  const EventRecapSection({super.key, required this.recap});

  final MatchRecap recap;

  @override
  ConsumerState<EventRecapSection> createState() => _EventRecapSectionState();
}

class _EventRecapSectionState extends ConsumerState<EventRecapSection> {
  final _button = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final box = _button.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _sharing = true);
    try {
      final png = await renderMatchRecapImage(context, widget.recap);
      await ref
          .read(wrappedSharerProvider)
          .share(
            WrappedShareRequest(
              name: 'nabeschouwing.png',
              mime: 'image/png',
              bytes: png,
              title: widget.recap.shareText(l10n),
            ),
            origin: origin,
          );
    } on Object {
      if (!mounted) return;
      unawaited(Haptics.error());
      showAppToast(
        context,
        title: l10n.recapShareFailed,
        variant: AppToastVariant.error,
        closeLabel: l10n.close,
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final recap = widget.recap;
    return Padding(
      key: const ValueKey('event-recap'),
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.recapTitle.toUpperCase(),
            key: const ValueKey('event-recap-title'),
            style: DesignType.cond(
              fontSize: 13,
              color: t.ink,
              height: 1,
              letterSpacing: 13 * 0.1,
            ),
          ),
          const SizedBox(height: 10),
          DaanChat(
            key: const ValueKey('event-recap-chat'),
            lines: recapLines(l10n, recap),
          ),
          const SizedBox(height: 14),
          Center(
            child: SecondaryButton(
              key: _button,
              label: l10n.recapShare,
              size: AppButtonSize.sm,
              loading: _sharing,
              icon: const Icon(PhosphorIconsBold.shareNetwork, size: 15),
              onPressed: _sharing ? null : _share,
            ),
          ),
        ],
      ),
    );
  }
}

/// Het plaatje dat gedeeld wordt: de kaart op een kader, altijd licht.
class MatchRecapImage extends StatelessWidget {
  const MatchRecapImage({super.key, required this.recap});

  final MatchRecap recap;

  /// Breedte in logische pixels (×3 in het plaatje).
  static const double width = 380;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: _RecapFrame(child: _RecapSticker(recap: recap)),
  );
}

/// Tekent [MatchRecapImage] buiten beeld en geeft de PNG terug. De foto's
/// worden eerst geladen, anders staan er alleen initialen op.
Future<Uint8List> renderMatchRecapImage(
  BuildContext context,
  MatchRecap recap,
) async {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final overlay = Overlay.of(context, rootOverlay: true);
  // Dezelfde sleutel als AppAvatar (Image.network met cacheWidth).
  Future<void> warm(String? url, double size) async {
    if (url == null || url.isEmpty) return;
    await precacheImage(
      ResizeImage(NetworkImage(url), width: (size * dpr).ceil()),
      context,
      onError: (_, _) {},
    );
  }

  await Future.wait([
    for (final s in recap.scorers) warm(s.avatar, ChatFaces.size),
    for (final m in recap.motm) warm(m.avatar, ChatFaces.size),
  ]);

  final key = GlobalKey();
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: -10000,
      top: 0,
      width: MatchRecapImage.width,
      child: IgnorePointer(
        child: RepaintBoundary(
          key: key,
          child: MatchRecapImage(recap: recap),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  try {
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) throw StateError('Geen plaatje');
    return png.buffer.asUint8List();
  } finally {
    entry.remove();
  }
}

class _RecapSticker extends StatelessWidget {
  const _RecapSticker({required this.recap});

  final MatchRecap recap;

  static const _ink = AssistjeDesign.ink;
  static const _muted = Color(0xFF5B635D);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = switch (recap.result) {
      RecapResult.win => l10n.recapWin,
      RecapResult.draw => l10n.recapDraw,
      RecapResult.loss => l10n.recapLoss,
    };
    final word = [result, ?recap.shootoutLine(l10n)].join(' · ');
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
      ),
      // De rand bóven de inhoud, anders schildert de gekleurde strook over
      // de inkrand heen.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: Border.all(color: _ink, width: AssistjeDesign.stickerBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // De uitslag op het gestreepte veld, net als de eindstand in de
          // app. Geel blijft voor Daans ballon.
          CustomPaint(
            painter: const _StripesPainter(
              base: AssistjeDesign.grass,
              stripe: AssistjeDesign.grassStripe,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                children: [
                  Text(
                    l10n.recapTitle.toUpperCase(),
                    style: DesignType.cond(
                      fontSize: 12,
                      color: _ink,
                      height: 1.2,
                      letterSpacing: 12 * 0.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _team(recap.ourName, bold: true)),
                      _score(),
                      Expanded(child: _team(recap.theirName, bold: false)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _ink, width: 1.5),
                    ),
                    child: Text(
                      word.toUpperCase(),
                      style: DesignType.cond(
                        fontSize: 12,
                        color: _ink,
                        height: 1.2,
                        letterSpacing: 12 * 0.08,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(height: 2, color: _ink),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DaanChat(lines: recapLines(l10n, recap), animate: false),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'assistje',
                    style: DesignType.wide(
                      fontSize: 11,
                      color: _muted,
                      height: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Eén regel ("Valleivogels 3" breekt anders voor de 3); te lang krimpt
  // hij liever dan dat hij afbreekt, met een grens van 2 regels als vangnet.
  Widget _team(String name, {required bool bold}) {
    final style = TextStyle(
      fontSize: 14,
      height: 1.2,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      color: _ink,
    );
    final words = name.trim().split(RegExp(r'\s+'));
    // Een los volgnummer ("3", "JO13-2") blijft aan het woord ervoor plakken.
    final glued = words.length > 1 && words.last.length <= 6
        ? '${words.take(words.length - 1).join(' ')}\u00A0${words.last}'
        : name;
    // Korte namen (twee woorden): één regel, zo nodig iets kleiner.
    if (words.length <= 2) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(glued, maxLines: 1, style: style),
      );
    }
    return Text(
      glued,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }

  Widget _score() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tile('${recap.ours}'),
        const SizedBox(width: 6),
        _tile('${recap.theirs}'),
      ],
    ),
  );

  Widget _tile(String text) => Container(
    width: 44,
    height: 52,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: _ink, width: AssistjeDesign.stickerBorder),
    ),
    child: Text(
      text,
      style: DesignType.cond(fontSize: 32, color: _ink, height: 1),
    ),
  );
}

/// Het kader om de kaart in het plaatje: ijsblauw met strepen (contrast met
/// elke uitslagkleur), de
/// kaart erop met een harde inkschaduw.
class _RecapFrame extends StatelessWidget {
  const _RecapFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _StripesPainter(
      base: AssistjeDesign.ice,
      stripe: AssistjeDesign.iceStripe,
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
          boxShadow: const [
            BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 3)),
          ],
        ),
        child: child,
      ),
    ),
  );
}

class _StripesPainter extends CustomPainter {
  const _StripesPainter({required this.base, required this.stripe});

  final Color base;
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final stripe = Paint()..color = this.stripe;
    const w = 28.0;
    for (var x = 0.0; x < size.width; x += w * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), stripe);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter oldDelegate) =>
      oldDelegate.base != base || oldDelegate.stripe != stripe;
}
