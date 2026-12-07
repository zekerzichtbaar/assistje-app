import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';

/// Plaatshouders in de vorm van de eventpagina: infokaart met RSVP-knoppen,
/// de opkomst en een spelerslijst.
class EventDetailSkeleton extends StatelessWidget {
  const EventDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    // Nieuwe stijl: de RSVP-knoppen zijn pillen, dus het skelet ook.
    final r = AssistjeDesign.isNextOf(context) ? 9999.0 : 8.0;
    return Column(
      key: const ValueKey('event-skeleton'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Skeleton(width: 110, height: 22, radius: 9999),
              const SizedBox(height: 12),
              const FractionallySizedBox(widthFactor: 0.6, child: Skeleton()),
              const SizedBox(height: 8),
              const FractionallySizedBox(widthFactor: 0.8, child: Skeleton()),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: Skeleton(height: 44, radius: r)),
                  const SizedBox(width: 8),
                  Expanded(child: Skeleton(height: 44, radius: r)),
                  const SizedBox(width: 8),
                  Expanded(child: Skeleton(height: 44, radius: r)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const AppCard(child: Skeleton(height: 8, radius: 9999)),
        const SizedBox(height: 12),
        const AppCard(padding: EdgeInsets.zero, child: SkeletonList(count: 4)),
      ],
    );
  }
}
