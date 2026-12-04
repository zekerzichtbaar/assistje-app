import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// "+ Nieuw" naast de agendatitel (trainer): opent het event-formulier.
class AgendaAddEventButton extends StatelessWidget {
  const AgendaAddEventButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    if (AssistjeDesign.isNextOf(context)) {
      return StickerAddButton(
        key: const ValueKey('agenda-new-event'),
        label: l10n.scheduleAddEventLabel,
        onTap: () => unawaited(context.push(AppRoutes.schedule)),
      );
    }
    return Semantics(
      button: true,
      label: l10n.scheduleAddEventLabel,
      child: Material(
        color: t.primary,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('agenda-new-event'),
          onTap: () {
            unawaited(Haptics.light());
            unawaited(context.push(AppRoutes.schedule));
          },
          child: ConstrainedBox(
            // Tikvlak minstens 44×44 pt.
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhosphorIcon(
                      PhosphorIconsBold.plus,
                      size: 16,
                      color: t.primaryContrast,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.scheduleAddEvent,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.primaryContrast,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// De plusknop van de nieuwe stijl (`AddButton.tsx`): een rond stickertje
/// van 40 pt in de clubkleur met een inkrand en een harde schaduw die bij het
/// indrukken wegvalt. In het donker alleen de clubkleur. Het tikvlak is
/// 44 pt.
class StickerAddButton extends StatefulWidget {
  const StickerAddButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<StickerAddButton> createState() => _StickerAddButtonState();
}

class _StickerAddButtonState extends State<StickerAddButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final pressed = _pressed && !design.dark;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: () {
          unawaited(Haptics.light());
          widget.onTap();
        },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              width: 40,
              height: 40,
              transform: Matrix4.translationValues(0, pressed ? 2 : 0, 0),
              decoration: BoxDecoration(
                color: t.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: design.dark ? Colors.transparent : AssistjeDesign.ink,
                  width: 2,
                ),
                boxShadow: pressed ? const [] : design.hardShadow,
              ),
              alignment: Alignment.center,
              child: PhosphorIcon(
                PhosphorIconsBold.plus,
                size: 20,
                color: t.primaryContrast,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
