import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'glyph.dart';
import 'presenter.dart';

/// Soort toast; bepaalt alleen de soortkleur (licht) of het icoon (donker).
enum AppToastVariant {
  /// Veldgroen: gelukt.
  success(AssistjeDesign.grass),

  /// Perzik: ging niet goed. Nooit rood (regel 3 van het stickervel); roze
  /// viel als schaduw weg tegen de crème grond.
  error(AssistjeDesign.peach),

  /// IJs: even kijken.
  info(AssistjeDesign.ice);

  const AppToastVariant(this.accent);

  /// De kleur van de harde schaduw en van Daans vakje.
  final Color accent;
}

/// De toast van het stickervel ("Toast: Daan meldt het"): een zwart vlak
/// met ronding 16 en een harde schaduw 4 in de soortkleur, links Daan in
/// een vakje van die kleur (32×40, ronding 10), de tekst wit en vet.
///
/// Ook het kaartje van [showPresenterNote] in licht.
class DaanToast extends StatelessWidget {
  const DaanToast({
    super.key,
    required this.title,
    this.message,
    this.accent = AssistjeDesign.grass,
    this.trailing,
  });

  final String title;
  final String? message;

  /// Schaduw en vakje: veld, roze of ijs ([AppToastVariant.accent]).
  final Color accent;

  /// Bijv. de sluitknop; staat rechts, verticaal gecentreerd.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return Container(
      constraints: const BoxConstraints(maxWidth: 384),
      padding: EdgeInsets.fromLTRB(10, 10, trailing == null ? 16 : 4, 10),
      decoration: BoxDecoration(
        color: AssistjeDesign.ink,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: accent,
            offset: Offset(StickerLift.card.depth, StickerLift.card.depth),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            key: const ValueKey('daan-toast-face'),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Image.asset(
              Presenter.daan.asset,
              width: 32,
              height: 40,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      message,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: Color(0xD9FFFFFF),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Handvat om een getoonde toast eerder te sluiten.
class AppToastHandle {
  AppToastHandle._(this._key);

  final GlobalKey<_ToastHostState> _key;

  /// Start de uit-animatie en verwijdert de toast daarna.
  void dismiss() => _key.currentState?.dismiss();
}

OverlayEntry? _activeEntry;
GlobalKey<_ToastHostState>? _activeKey;

/// Toont een zwevende toast bovenaan het scherm (`Toast.tsx`), die na
/// [duration] (standaard 4 s) vanzelf verdwijnt. Een nieuwe toast vervangt
/// een eventuele vorige.
///
/// Alle tekst komt van de aanroeper: [title] (bijv. "Opgeslagen"), [message]
/// en [closeLabel] voor de sluitknop (schermlezer).
AppToastHandle showAppToast(
  BuildContext context, {
  required String title,
  String? message,
  AppToastVariant variant = AppToastVariant.success,
  Duration duration = const Duration(seconds: 4),
  String? closeLabel,
}) {
  _removeActive();
  final overlay = Overlay.of(context, rootOverlay: true);
  final key = GlobalKey<_ToastHostState>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _ToastHost(
      key: key,
      title: title,
      message: message,
      variant: variant,
      duration: duration,
      closeLabel: closeLabel,
      onGone: () {
        if (identical(_activeEntry, entry)) {
          _activeEntry = null;
          _activeKey = null;
        }
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _activeEntry = entry;
  _activeKey = key;
  overlay.insert(entry);
  return AppToastHandle._(key);
}

void _removeActive() {
  final entry = _activeEntry;
  _activeEntry = null;
  _activeKey = null;
  if (entry != null && entry.mounted) entry.remove();
}

/// Sluit de huidige toast direct (zonder animatie), bijv. bij uitloggen.
void hideAppToast() => _removeActive();

/// Is er nu een toast zichtbaar? (Vooral voor tests.)
bool get isAppToastVisible => _activeKey?.currentState != null;

class _ToastHost extends StatefulWidget {
  const _ToastHost({
    super.key,
    required this.title,
    required this.message,
    required this.variant,
    required this.duration,
    required this.closeLabel,
    required this.onGone,
  });

  final String title;
  final String? message;
  final AppToastVariant variant;
  final Duration duration;
  final String? closeLabel;
  final VoidCallback onGone;

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..forward();
    _timer = Timer(widget.duration, dismiss);
  }

  void dismiss() {
    final controller = _controller;
    if (_dismissing || controller == null || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    controller.reverse().whenCompleteOrCancel(() {
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final mq = MediaQuery.of(context);
    final top = mq.viewPadding.top > 16 ? mq.viewPadding.top : 16.0;
    final curved = CurvedAnimation(
      parent: _controller!,
      curve: const Cubic(0.16, 1, 0.3, 1),
    );

    final dark = AssistjeDesign.of(context).dark;
    final close = Semantics(
      container: true,
      button: true,
      label: widget.closeLabel,
      child: GestureDetector(
        key: const ValueKey('app-toast-close'),
        behavior: HitTestBehavior.opaque,
        onTap: dismiss,
        // Tikvlak 44×44 pt; het kruisje zelf blijft klein.
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: PhosphorIcon(
              PhosphorIconsRegular.x,
              size: 18,
              color: dark ? t.muted : const Color(0xB3FFFFFF),
            ),
          ),
        ),
      ),
    );

    final card = !dark
        ? DaanToast(
            title: widget.title,
            message: widget.message,
            accent: widget.variant.accent,
            trailing: close,
          )
        : Container(
            constraints: const BoxConstraints(maxWidth: 384),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
              border: Border.all(color: t.line),
              boxShadow: AssistjeTokens.shadowMd,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Getekend: vinkje, geschrokken gezichtje, lampje.
                Glyph(switch (widget.variant) {
                  AppToastVariant.success => GlyphName.done,
                  AppToastVariant.error => GlyphName.oops,
                  AppToastVariant.info => GlyphName.lightbulb,
                }, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      if (widget.message != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            widget.message!,
                            style: TextStyle(fontSize: 14, color: t.inkSoft),
                          ),
                        ),
                    ],
                  ),
                ),
                close,
              ],
            ),
          );

    return Positioned(
      top: top,
      left: 16,
      right: 16,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, -0.15),
                end: Offset.zero,
              ).animate(curved),
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(liveRegion: true, child: card),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
