import 'package:flutter/material.dart';

import '../../../../core/widgets/widgets.dart';

/// Plaatshouders in de vorm van de eventpagina: infokaart met RSVP-knoppen,
/// de opkomst en een spelerslijst. Licht: info en opkomst plat, de lijst
/// met schaduw, net als de pagina zelf.
class EventDetailSkeleton extends StatelessWidget {
  const EventDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    // De RSVP-knoppen zijn pillen, dus het skelet ook.
    const r = 9999.0;
    return const Column(
      key: ValueKey('event-skeleton'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          lifted: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeleton(width: 110, height: 22, radius: 9999),
              SizedBox(height: 12),
              FractionallySizedBox(widthFactor: 0.6, child: Skeleton()),
              SizedBox(height: 8),
              FractionallySizedBox(widthFactor: 0.8, child: Skeleton()),
              SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: Skeleton(height: 44, radius: r)),
                  SizedBox(width: 8),
                  Expanded(child: Skeleton(height: 44, radius: r)),
                  SizedBox(width: 8),
                  Expanded(child: Skeleton(height: 44, radius: r)),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 12),
        AppCard(lifted: false, child: Skeleton(height: 8, radius: 9999)),
        SizedBox(height: 12),
        AppCard(padding: EdgeInsets.zero, child: SkeletonList(count: 4)),
      ],
    );
  }
}
