import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'presenter.dart';

/// Soort toast; bepaalt alleen de soortkleur.
enum AppToastVariant {
  /// Veldgroen: gelukt.
  success(AssistjeDesign.grass),

  /// Perzik: ging niet goed. Nooit rood (regel 3 van het stickervel); roze
  /// viel als schaduw weg tegen de crème grond.
  error(AssistjeDesign.peach),

  /// IJs: even kijken.
  info(AssistjeDesign.ice);

  const AppToastVariant(this.accent);

  /// De kleur van Daans vakje.
  final Color accent;
}

/// De toast van het stickervel ("Toast: Daan meldt het"): een sticker op
/// het kaartvlak met inkrand en harde inkschaduw, ronding 16, links Daan in
/// een vakje van de soortkleur (ronding 10). Een borstbeeld (een rol van
/// Daan) staat op de onderrand van het vakje; zijn hoofd zweeft in het
/// midden. Titel in inkt en vet, de regel eronder iets zachter.
///
/// Ook het kaartje van [showPresenterNote].
class DaanToast extends StatelessWidget {
  const DaanToast({
    super.key,
    required this.title,
    this.message,
    this.accent = AssistjeDesign.grass,
    this.trailing,
    this.presenter = Presenter.daan,
  });

  /// Welke Daan er in het vakje staat (zijn hoofd, of een rol).
  final Presenter presenter;

  final String title;
  final String? message;

  /// Daans vakje: veld, perzik of ijs ([AppToastVariant.accent]).
  final Color accent;

  /// Het vakje waar Daan in staat.
  static const Size faceSize = Size(44, 48);

  /// Bijv. de sluitknop; staat rechts, verticaal gecentreerd.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    // De mascotte is een svg-logo; in het vakje staat altijd een Daan.
    final who = presenter == Presenter.assistje ? Presenter.daan : presenter;
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final bust = who != Presenter.daan;
    return Container(
      constraints: const BoxConstraints(maxWidth: 384),
      padding: EdgeInsets.fromLTRB(8, 8, trailing == null ? 16 : 4, 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: design.shadow(StickerLift.card),
      ),
      child: Row(
        children: [
          Container(
            key: const ValueKey('daan-toast-face'),
            width: faceSize.width,
            height: faceSize.height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AssistjeDesign.ink, width: 1.5),
            ),
            // Een borstbeeld op de onderrand, zijn hoofd in het midden.
            alignment: bust ? Alignment.bottomCenter : Alignment.center,
            padding: bust ? null : const EdgeInsets.all(4),
            child: Image.asset(
              who.asset,
              height: bust ? faceSize.height - 6 : null,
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
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      message,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: t.inkSoft,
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
/// en eventueel [closeLabel] voor de sluitknop (schermlezer; anders "Sluiten").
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
    final mq = MediaQuery.of(context);
    final top = mq.viewPadding.top > 16 ? mq.viewPadding.top : 16.0;
    final curved = CurvedAnimation(
      parent: _controller!,
      curve: const Cubic(0.16, 1, 0.3, 1),
    );

    final close = Semantics(
      container: true,
      button: true,
      label:
          widget.closeLabel ??
          Localizations.of<AppLocalizations>(context, AppLocalizations)?.close,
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
              color: AssistjeTokens.of(context).muted,
            ),
          ),
        ),
      ),
    );

    final card = DaanToast(
      title: widget.title,
      message: widget.message,
      accent: widget.variant.accent,
      trailing: close,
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
