import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_spinner.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sticker_icon_button.dart';
import '../../../core/widgets/striped_background.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/wrapped_repository.dart';
import '../data/wrapped_share.dart';

/// Bouwt de webview voor [url]; [onShare] krijgt de berichten van het
/// deelkanaal, [onClose] die van het sluitkanaal. Een naad voor tests: de
/// echte webview heeft een platformimplementatie nodig die `flutter test`
/// niet heeft.
typedef WrappedWebViewBuilder =
    Widget Function(
      Uri url,
      void Function(String message) onShare,
      void Function(String message) onClose,
    );

final wrappedWebViewBuilderProvider = Provider<WrappedWebViewBuilder>(
  (ref) =>
      (url, onShare, onClose) =>
          _WrappedWebView(url: url, onShare: onShare, onClose: onClose),
);

/// Het kanaal waarmee de pagina haar eigen sluitknop meldt (`ready`) en het
/// scherm laat sluiten (`close`); vogels3 `docs/api/v1/wrapped.md`.
const String wrappedCloseChannel = 'AssistjeClose';

/// "Jouw seizoen": de webpagina `/wrapped` van het team, schermvullend.
///
/// De app bouwt de slides niet na (vogels3 `docs/api/v1/wrapped.md`). Hij
/// vraagt een eenmalige inloglink, laadt die in een webview en luistert op het
/// kanaal `AssistjeShare` naar een plaatje om te delen. Geen Wrapped (`404`):
/// een rustige lege staat, geen fout.
///
/// Zodat het er precies uitziet als op het web, tekent de pagina haar eigen
/// sluitknop: ze meldt dat met `ready` op het kanaal `AssistjeClose`, en dan
/// haalt de app haar knop weg. Een oudere pagina meldt niets; dan blijft de
/// knop van de app staan.
class WrappedScreen extends ConsumerStatefulWidget {
  const WrappedScreen({super.key});

  @override
  ConsumerState<WrappedScreen> createState() => _WrappedScreenState();
}

enum _Phase { loading, ready, missing, failed }

class _WrappedScreenState extends ConsumerState<WrappedScreen> {
  _Phase _phase = _Phase.loading;
  Uri? _url;

  /// De pagina toont haar eigen sluitknop (`ready` op het sluitkanaal).
  bool _pageCloses = false;

  void _onCloseMessage(String message) {
    switch (message) {
      case 'ready':
        if (mounted) setState(() => _pageCloses = true);
      case 'close':
        _close();
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _phase = _Phase.loading);
    // Het actieve team, niet alleen het bewaarde: wie nooit van team wisselde
    // heeft geen bewaard id, en die zou anders "nog geen terugblik" zien.
    final teamId = ref.read(currentMembershipProvider)?.team.id;
    if (teamId == null) {
      setState(() => _phase = _Phase.missing);
      return;
    }
    try {
      final url = await ref.read(wrappedRepositoryProvider).session(teamId);
      if (!mounted) return;
      setState(() {
        _url = url;
        _phase = _Phase.ready;
      });
    } on NotFoundException {
      if (mounted) setState(() => _phase = _Phase.missing);
    } on ApiException {
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  Future<void> _share(String message) async {
    final request = WrappedShareRequest.tryParse(message);
    if (request == null) return;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      await ref.read(wrappedSharerProvider).share(request, origin: origin);
    } on Exception {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showAppToast(
        context,
        title: l10n.wrappedShareFailed,
        variant: AppToastVariant.error,
        closeLabel: l10n.close,
      );
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final url = _url;

    final body = switch (_phase) {
      _Phase.ready when url != null => ref.watch(wrappedWebViewBuilderProvider)(
        url,
        _share,
        _onCloseMessage,
      ),
      _Phase.missing => Center(
        child: EmptyState(
          icon: PhosphorIconsDuotone.confetti,
          title: l10n.wrappedMissingTitle,
          description: l10n.wrappedMissingText,
        ),
      ),
      _Phase.failed => Center(
        child: EmptyState(
          icon: PhosphorIconsDuotone.wifiSlash,
          title: l10n.wrappedLoadError,
          action: PrimaryButton(label: l10n.retry, onPressed: _load),
        ),
      ),
      _ => const Center(child: AppSpinner(size: 28)),
    };

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: body),
          // Tot de pagina haar eigen knop meldt (en bij laden, fout of geen
          // Wrapped) sluit de knop van de app.
          if (!(_pageCloses && _phase == _Phase.ready))
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: AssistjeDesign.of(context).dark
                    ? Padding(
                        padding: const EdgeInsets.all(8),
                        child: IconButton.filledTonal(
                          tooltip: l10n.close,
                          onPressed: _close,
                          icon: const Icon(PhosphorIconsBold.x),
                        ),
                      )
                    // Licht: de stickerknop van de shell (44, schaduw), 18
                    // van de rand zoals de kop van de borden.
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                        child: Tooltip(
                          message: l10n.close,
                          excludeFromSemantics: true,
                          child: StickerIconButton(
                            tapKey: const ValueKey('wrapped-close'),
                            label: l10n.close,
                            onTap: _close,
                            icon: const PhosphorIcon(
                              PhosphorIconsBold.x,
                              size: 20,
                              color: AssistjeDesign.ink,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

/// De echte webview. Blijft op de teamhost van de inloglink; een link naar
/// buiten (bijv. assistje.nl onder "powered by") opent in de browser.
class _WrappedWebView extends StatefulWidget {
  const _WrappedWebView({
    required this.url,
    required this.onShare,
    required this.onClose,
  });

  final Uri url;
  final void Function(String message) onShare;
  final void Function(String message) onClose;

  @override
  State<_WrappedWebView> createState() => _WrappedWebViewState();
}

class _WrappedWebViewState extends State<_WrappedWebView> {
  late final WebViewController _controller;

  /// Het laadscherm ligt over de webview tot de terugblik zelf in beeld is.
  /// De inloglink landt eerst op de webpagina "We loggen je nu in…", die zich
  /// na een kwart seconde vanzelf verzilvert: die tussenstap hoort niet in
  /// de app. Blijft hij hangen, dan komt hij na [_revealAfter] tevoorschijn,
  /// met zijn "Doorgaan"-knop.
  bool _covered = true;
  Timer? _fallback;
  static const Duration _revealAfter = Duration(seconds: 8);

  void _seen(String? url) {
    final path = url == null ? null : Uri.tryParse(url)?.path;
    if (path == null || !path.startsWith('/wrapped')) return;
    _reveal();
  }

  void _reveal() {
    _fallback?.cancel();
    if (mounted && _covered) setState(() => _covered = false);
  }

  @override
  void dispose() {
    _fallback?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _fallback = Timer(_revealAfter, _reveal);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        WrappedShareRequest.channelName,
        onMessageReceived: (message) => widget.onShare(message.message),
      )
      ..addJavaScriptChannel(
        wrappedCloseChannel,
        onMessageReceived: (message) => widget.onClose(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) {
            unawaited(_passInsetTop());
            _seen(url);
          },
          // Na het inloggen wisselt Inertia de pagina zonder nieuwe load:
          // alleen de URL verandert.
          onUrlChange: (change) => _seen(change.url),
          onNavigationRequest: (request) {
            final target = Uri.tryParse(request.url);
            if (target == null || target.host == widget.url.host) {
              return NavigationDecision.navigate;
            }
            unawaited(launchUrl(target, mode: LaunchMode.externalApplication));
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(widget.url);
  }

  double _insetTop = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _insetTop = MediaQuery.paddingOf(context).top;
  }

  /// Een webview op Android kent `env(safe-area-inset-top)` niet: de pagina
  /// leest de statusbalk dan uit `--app-inset-top`. Op iOS is hij gelijk aan
  /// de env-waarde (de pagina neemt het grootste van de twee).
  Future<void> _passInsetTop() async {
    final px = _insetTop.toStringAsFixed(1);
    try {
      await _controller.runJavaScript(
        "document.documentElement.style.setProperty('--app-inset-top', '${px}px')",
      );
    } on Exception {
      // Geen ramp: dan valt de bovenbalk iets hoger, zoals voorheen.
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: WebViewWidget(controller: _controller)),
      // De laadlaag dekt de webview af, dus hij moet dicht zijn. Licht: de
      // maaibanen zelf (zoals elke pagina), zodat het laden op de grond
      // gebeurt; donker het effen vlak van altijd.
      if (_covered)
        Positioned.fill(
          child: AssistjeDesign.of(context).dark
              ? ColoredBox(
                  key: const ValueKey('wrapped-cover'),
                  color: AssistjeTokens.of(context).sunken,
                  child: const Center(child: AppSpinner(size: 28)),
                )
              : const StripedBackground(
                  key: ValueKey('wrapped-cover'),
                  child: Center(child: AppSpinner(size: 28)),
                ),
        ),
    ],
  );
}
