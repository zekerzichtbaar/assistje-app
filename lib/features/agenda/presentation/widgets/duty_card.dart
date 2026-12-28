import 'package:flutter/material.dart';

import '../../data/models/agenda_models.dart';
import 'agenda_b4.dart' show B4DutySticker;

/// Een dienst als eigen rij in Mijn diensten (`BigDutyRow` in de PWA).
///
/// De perzik sticker van het bord Agenda ([B4DutySticker]), zonder datum: die
/// staat in de dagkop erboven (zie de agenda).
class DutyCard extends StatelessWidget {
  const DutyCard({super.key, required this.duty, this.onTap, this.now});

  final AgendaDuty duty;
  final VoidCallback? onTap;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return B4DutySticker(duty: duty, onTap: onTap);
  }
}
