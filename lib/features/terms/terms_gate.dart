import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/config/legal_links.dart';
import '../../core/session/session_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../auth/presentation/widgets/door_board.dart';

/// Eenmalig na inloggen (en opnieuw bij een nieuwe versie): voorwaarden en
/// privacyverklaring accepteren. Ligt in de [AppShell] over alles heen zolang
/// `GET /me` `terms.accepted: false` zegt; zonder `terms` (oude server) niets.
///
/// Geen sheet: die schuift over of onder een welkom of een ander sheet, en is
/// weg te vegen. Dit is een deur, net als het inlogscherm: dezelfde grond,
/// held en witte kaart (`door_board.dart`), ook in het donkere thema.
class TermsGate extends ConsumerStatefulWidget {
  const TermsGate({super.key});

  @override
  ConsumerState<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends ConsumerState<TermsGate> {
  bool _busy = false;
  String? _error;

  Future<void> _accept(String version) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      try {
        await ref
            .read(apiClientProvider)
            .post('/profile/terms', data: {'version': version});
      } on ApiException catch (error) {
        // 409: de tekst veranderde onderweg; /me geeft de nieuwe versie.
        if (error.statusCode != 409) rethrow;
      }
      if (!mounted) return;
      ref.invalidate(meProvider);
      // Busy until this door is gone: a button that wakes up again looks like
      // it failed.
      await ref.read(meProvider.future).then((_) {}, onError: (_) {});
    } on ApiException {
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).termsFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(Uri uri) =>
      unawaited(launchUrl(uri, mode: LaunchMode.inAppBrowserView));

  @override
  Widget build(BuildContext context) {
    final terms = ref.watch(meProvider).value?.terms;
    if (terms == null || terms.accepted) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final error = _error;
    // The app stays under the door; a screen reader must not reach it.
    return BlockSemantics(
      child: DoorBoardScaffold(
        key: const Key('terms-gate'),
        hero: const DoorBoardHero(),
        card: DoorBoardCard(
          children: [
            DoorBoardHeading(title: l10n.termsTitle),
            DoorBoardNote(text: l10n.termsBody),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DoorBoardLink(
                  key: const Key('terms-open-terms'),
                  label: l10n.signupTermsLink,
                  onPressed: _busy
                      ? null
                      : () => _open(
                          Uri.tryParse(terms.termsUrl ?? '') ??
                              LegalLinks.terms,
                        ),
                ),
                DoorBoardLink(
                  key: const Key('terms-open-privacy'),
                  label: l10n.signupPrivacyLink,
                  onPressed: _busy
                      ? null
                      : () => _open(
                          Uri.tryParse(terms.privacyUrl ?? '') ??
                              LegalLinks.privacy,
                        ),
                ),
              ],
            ),
            // Daan zegt wat er mis is, zonder rood vlak (regel 6).
            if (error != null)
              DoorBoardNote(
                key: const Key('terms-error'),
                text: error,
                error: true,
              ),
            DoorBoardButton(
              key: const Key('terms-accept'),
              label: l10n.termsAccept,
              icon: PhosphorIconsBold.check,
              busy: _busy,
              onPressed: () => _accept(terms.version),
            ),
          ],
        ),
      ),
    );
  }
}
