import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/analytics/meta_app_events.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/module_themes.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../shared/widgets/error_banner.dart';
import '../../domain/nikah_labels.dart';
import '../../state/nikah_controller.dart';
import 'wizard_nav.dart';

class NikahReviewScreen extends ConsumerStatefulWidget {
  const NikahReviewScreen({super.key});

  @override
  ConsumerState<NikahReviewScreen> createState() => _NikahReviewScreenState();
}

class _NikahReviewScreenState extends ConsumerState<NikahReviewScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(nikahControllerProvider.notifier).submit();
      // Fired right after a successful submit, using the gender already on
      // the cached profile from before this call — the real "signed up for
      // the thing we advertise" moment for Meta's campaign optimization.
      await logNikahProfileCompleted(gender: ref.read(nikahControllerProvider).profile?.gender);
      // submit() only flips verification_status server-side and doesn't
      // update the cached profile — refresh so anything reading it after
      // this (including a user backing out before paying) sees the real
      // state instead of what was cached before submission. The refreshed
      // profile also reflects the server's lazy fee-waiver (see
      // Api\V1\NikahProfileController::show()) — a 0-fee/disabled-payment
      // profile already comes back with payment_status: 'confirmed', same
      // as the web wizard, which never shows its payment page in that case
      // either (see NikahPaymentController::show()).
      await ref.read(nikahControllerProvider.notifier).refresh();
      if (!mounted) return;

      final profile = ref.read(nikahControllerProvider).profile;
      if (profile?.paymentStatus == 'confirmed') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.nikahNoFeeRequiredMessage)),
        );
        context.go('/nikah');
      } else {
        context.go('/nikah/payment');
      }
    } on ApiException catch (e) {
      setState(() => _error = e.displayMessage);
    } catch (_) {
      setState(() => _error = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(nikahControllerProvider).profile;
    final l10n = AppLocalizations.of(context)!;

    if (profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Required fields only: the photo is optional, so it no longer blocks
    // Submit (that was the "go back and finish verification" error).
    final missing = profile.incompleteSteps;

    return Theme(
      data: ModuleThemes.forModule('nikah'),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.nikahReviewProfileTitle)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    if (_error != null) ...[
                      ErrorBanner(message: _error!),
                      const SizedBox(height: 16),
                    ],
                    LinearProgressIndicator(
                      value: profile.completenessPercentage / 100,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.nikahCompletenessPercent(profile.completenessPercentage),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _section(1, l10n.nikahBasicInfoTitle, missing, [
                      _row(l10n.genderLabel, profile.gender == 'male' ? l10n.genderMale : (profile.gender == 'female' ? l10n.genderFemale : null)),
                      _row(l10n.ageLabel, '${profile.age}'),
                      _row(l10n.heightLabel, heightLabel(l10n, profile.height)),
                      _row(l10n.maritalStatusLabel, maritalStatusLabel(l10n, profile.maritalStatus)),
                      _row(l10n.cityLabel, '${profile.city}${profile.state != null ? ', ${profile.state}' : ''}'),
                      _row(l10n.addressLabel, profile.address),
                    ]),
                    _section(2, l10n.nikahDeenEducationTitle, missing, [
                      _row(l10n.sectLabel, profile.sect != null ? sectLabel(l10n, profile.sect!) : null),
                      _row(l10n.nikahPrayerLabel, profile.prayerFrequency != null ? (prayerOptions(l10n)[profile.prayerFrequency!] ?? profile.prayerFrequency) : null),
                      _row(l10n.educationLabel, profile.education != null ? educationLabel(l10n, profile.education!) : null),
                      _row(l10n.professionLabel, profile.profession),
                    ]),
                    _section(3, l10n.nikahFamilyGuardianTitle, missing, [
                      _row(l10n.nikahGuardianNameLabel, profile.guardianName),
                      _row(l10n.nikahGuardianPhoneLabel, profile.guardianContact),
                      _row(l10n.guardianRelationToYouLabel, profile.guardianRelation != null ? guardianRelationLabel(l10n, profile.guardianRelation!) : null),
                      _row(l10n.casteLabel, profile.caste),
                      _row(l10n.familyTypeLabel, profile.familyType != null ? familyTypeLabel(l10n, profile.familyType!) : null),
                      _row(l10n.languageLabel, profile.language),
                    ]),
                    _section(4, l10n.nikahAboutPartnerPrefsTitle, missing, [
                      _row(l10n.aboutLabel, profile.about),
                      _row(l10n.lookingForLabel, profile.expectations),
                      _row(
                        l10n.nikahPreferredAgeLabel,
                        (profile.prefMinAge != null || profile.prefMaxAge != null)
                            ? '${profile.prefMinAge ?? '—'} – ${profile.prefMaxAge ?? '—'}'
                            : null,
                      ),
                      _row(l10n.nikahPreferredSectLabel, prefListLabel(l10n, profile.prefSectList, profile.prefSectAny, (v) => sectLabel(l10n, v))),
                      _row(
                        l10n.nikahPreferredMaritalStatusLabel,
                        prefListLabel(l10n, profile.prefMaritalStatusList, profile.prefMaritalStatusAny, (v) => maritalStatusLabel(l10n, v)),
                      ),
                      _row(l10n.nikahPreferredCityLabel, profile.prefCity),
                      _row(l10n.nikahPreferredEducationLabel, profile.prefEducation != null ? educationLabel(l10n, profile.prefEducation!) : null),
                      _row(l10n.nikahPreferredIncomeShortLabel, profile.prefIncome),
                      _row(l10n.nikahOtherPreferencesLabel, profile.prefOther),
                    ]),
                    _section(5, l10n.nikahPhotoVisibilityTitle, missing, [
                      _row(l10n.cnicNumberLabel, profile.hasCnicNumber ? l10n.nikahCnicSavedLabel : l10n.nikahNotProvidedLabel),
                      _row(l10n.photoLabel, profile.hasPhoto ? l10n.nikahUploadedLabel : l10n.nikahNotAddedLabel),
                      _row(l10n.visibilityLabel, visibilityLabel(l10n, profile.visibility)),
                    ]),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(
                  children: [
                    if (missing.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          l10n.nikahReviewIncompleteMessage(missing.map((n) => _stepTitle(l10n, n)).join('، ')),
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize: 13,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ElevatedButton(
                      onPressed: (_busy || missing.isNotEmpty)
                          ? null
                          : _submit,
                      child: _busy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(l10n.nikahSubmitForVerification),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _stepTitle(AppLocalizations l10n, int step) => switch (step) {
        1 => l10n.nikahBasicInfoTitle,
        2 => l10n.nikahDeenEducationTitle,
        3 => l10n.nikahFamilyGuardianTitle,
        4 => l10n.nikahAboutPartnerPrefsTitle,
        _ => l10n.nikahPhotoVisibilityTitle,
      };

  /// One card per wizard step, with an Edit button that opens that step and
  /// comes back here when it is saved. A step still missing a required
  /// field gets a red border.
  Widget _section(int step, String title, List<int> missing, List<Widget> rows) {
    final l10n = AppLocalizations.of(context)!;
    final incomplete = missing.contains(step);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: incomplete ? BorderSide(color: Colors.red.shade400, width: 1.5) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$step. $title',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: incomplete ? Colors.red.shade700 : null,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => editWizardStep(context, step),
                  icon: const Icon(Icons.edit, size: 16),
                  label: Text(l10n.editSectionButton),
                  style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...rows,
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }
}
