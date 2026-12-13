import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// De QR-code van de teamlink in een sheet: één moment in de kleedkamer —
/// ophouden, iedereen scant, weer weg.
Future<void> showTeamLinkQrSheet(
  BuildContext context, {
  required String url,
  required String teamName,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<void>(
    context: context,
    title: l10n.pmTlQrTitle,
    // Een SE met grote tekst: de uitleg onder de QR past er dan niet meer
    // onder, dus mag de sheet scrollen. Past alles, dan ziet hij er
    // hetzelfde uit.
    scrollable: true,
    builder: (context) => TeamLinkQr(url: url, teamName: teamName),
  );
}

/// De QR op een witte ondergrond (ook in dark mode: een QR op een donker
/// vlak leest geen camera).
///
/// Licht: het witte vlak als sticker met inkrand (ronding 18) zonder
/// schaduw: je tikt er niet op, je houdt hem op. De uitleg eronder 14 in
/// `inkSoft`.
class TeamLinkQr extends StatelessWidget {
  const TeamLinkQr({super.key, required this.url, required this.teamName});

  final String url;
  final String teamName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const ValueKey('tl-qr-face'),
          padding: EdgeInsets.all(dark ? 12 : 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(
              dark ? AssistjeTokens.radius2xl : AssistjeDesign.cardRadius,
            ),
            border: dark
                ? null
                : Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
          ),
          child: QrImageView(
            key: const ValueKey('tl-qr'),
            data: url,
            size: 224,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
            semanticsLabel: l10n.pmTlQrLabel(teamName),
          ),
        ),
        SizedBox(height: dark ? 12 : 14),
        Text(
          l10n.pmTlQrHint,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: dark ? null : 1.4,
            color: dark ? t.muted : t.inkSoft,
          ),
        ),
      ],
    );
  }
}
