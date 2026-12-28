import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/shell/shell_bar.dart';
import '../../../../core/shell/shell_insets.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is
/// (ook de demo-403 en "Geen spelersprofiel gekoppeld."), anders een
/// algemene melding.
String absencesErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      NetworkException() => l10n.errorNetwork,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };

/// De veldfout voor [field] uit een 422, of `null`.
String? absencesFieldError(Object? error, String field) =>
    error is ValidationException ? error.fieldError(field) : null;

/// Een 422 zonder veldfouten (bv. "Geen spelersprofiel gekoppeld."): die
/// hoort in het formulier, niet in een toast.
bool isFormLevelValidation(Object? error) =>
    error is ValidationException && error.errors.isEmpty;

/// `YYYY-MM-DD` → [DateTime] (lokaal, middernacht), of `null`.
DateTime? parseAbsenceDate(String? value) {
  if (value == null || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

/// [DateTime] → `YYYY-MM-DD`.
String isoAbsenceDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// `za 20 dec 2026`.
String formatAbsenceDate(String? value) {
  final date = parseAbsenceDate(value);
  if (date == null) return value ?? '';
  return DateFormat('EEE d MMM y', 'nl').format(date);
}

/// `maandag` … `zondag` voor een ISO-weekdag (0 telt als zondag).
String weekdayName(int weekday) {
  final iso = weekday == 0 ? 7 : weekday;
  // 1 januari 2024 was een maandag.
  return DateFormat('EEEE', 'nl').format(DateTime(2024, 1, iso.clamp(1, 7)));
}

/// Toont een fouttoast (met trilling).
void showAbsencesError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: absencesErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Toont een succestoast (met trilling).
void showAbsencesSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// De ruimte opzij van een afwezigheidsscherm: 18 (zoals de borden).
double absencesSide(BuildContext context) => 18;

/// De ruimte tussen twee blokken: 14.
double absencesGap(BuildContext context) => 14;

/// Het geraamte van een afwezigheidsscherm: ruimte voor de shell-pills,
/// pull-to-refresh, de titel in de topbar (`placeholder-title`, zodat de
/// shell-tests hem lezen) en uitleg bovenaan de inhoud.
///
/// 18 opzij en de uitleg uit Daans ballon (stickervel, regel 6). Het scherm
/// geeft hem alleen mee als er verder geen Daan staat (een lege staat is ook
/// Daan).
class AbsencesScaffold extends StatelessWidget {
  const AbsencesScaffold({
    super.key,
    required this.title,
    required this.onRefresh,
    required this.slivers,
    this.intro,
    this.introTitle,
  });

  final String title;
  final String? intro;

  /// De korte vette kop boven [intro] (een lang verhaal is niet helemaal
  /// vet).
  final String? introTitle;
  final Future<void> Function() onRefresh;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) {
    final side = absencesSide(context);
    final intro = this.intro;
    return ShellBar(
      title: title,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        body: AppRefresh(
          onRefresh: onRefresh,
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: [
            if (intro != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: DaanBubble(
                    presenter: Presenter.daanPlayer,
                    key: const ValueKey('absences-intro'),
                    title: introTitle,
                    text: intro,
                  ),
                ),
              ),
            ...slivers,
          ],
        ),
      ),
    );
  }
}

/// Laden: een paar grijze rijen (in een platte stickerkaart).
class AbsencesSkeleton extends StatelessWidget {
  const AbsencesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.all(12),
      child: SkeletonList(count: 3),
    );
  }
}
