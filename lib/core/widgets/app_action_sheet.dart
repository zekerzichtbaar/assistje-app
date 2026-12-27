import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_card.dart';
import 'app_icon.dart';
import 'app_sheet.dart';
import 'glyph.dart';

/// Eén actie in [showAppActionSheet].
class AppAction<T> {
  const AppAction({
    required this.value,
    required this.label,
    this.key,
    this.icon,
    this.glyph,
    this.destructive = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final GlyphName? glyph;
  final Key? key;

  /// Rood, zoals "Verwijderen".
  final bool destructive;
}

/// Een actiemenu ("…"): dezelfde sheet als elke andere, met per actie een
/// [SheetActionTile]. Geeft de gekozen actie terug, of `null` bij sluiten.
Future<T?> showAppActionSheet<T>({
  required BuildContext context,
  required List<AppAction<T>> actions,
  String? title,
}) => showAppSheet<T>(
  context: context,
  title: title,
  scrollable: true,
  builder: (sheetContext) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final a in actions)
        SheetActionTile(
          key: a.key,
          icon: a.icon,
          glyph: a.glyph,
          label: a.label,
          destructive: a.destructive,
          onTap: () => Navigator.of(sheetContext).pop(a.value),
        ),
    ],
  ),
);

/// Eén actie in een sheet: een tikbare sticker met de tekening links. Voor elk
/// lijstje acties, zodat een menu er overal hetzelfde uitziet.
class SheetActionTile extends StatelessWidget {
  const SheetActionTile({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.glyph,
    this.destructive = false,
  });

  final String label;

  /// `null` = uitgeschakeld.
  final VoidCallback? onTap;
  final IconData? icon;

  /// De getekende variant van [icon], als die er is.
  final GlyphName? glyph;

  /// Rood, zoals "Verwijderen".
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? AssistjeDesign.of(context).dangerRed
        : AssistjeTokens.of(context).ink;
    final glyph = this.glyph;
    return Padding(
      // De schaduw valt in de ruimte eronder.
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: AppCard(
          radius: AssistjeDesign.buttonRadius,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 28),
            child: Row(
              children: [
                if (glyph != null || icon != null) ...[
                  SizedBox(
                    width: 26,
                    child: Center(
                      child: glyph != null
                          ? Glyph(glyph, size: 26)
                          : AppIcon(icon!, size: 21, color: color),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
