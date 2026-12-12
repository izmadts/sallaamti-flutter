import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/module_themes.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../shared/widgets/required_label.dart';
import '../../../../shared/widgets/step_wizard_scaffold.dart';
import '../../domain/nikah_labels.dart';
import '../../domain/nikah_profile.dart';
import '../../state/nikah_controller.dart';
import 'wizard_nav.dart';

// Step 2 of the shared wizard (same order on the website, the counselor app
// and here): Deen & Education. Caste, family type and languages moved to
// step 3 (Family & Guardian). "Open to polygamy" and ethnicity were removed
// everywhere (owner, 12 Dec 2026).

// Public: step 4 reuses these for the partner preferences. The stored/API
// value is always this literal English string (matching the backend's
// NikahOptions); only the DISPLAYED label is translated, via sectLabel() /
// educationLabel() in nikah_labels.dart.
const sectOptions = ['Sunni', 'Shia', 'Ahle Hadith', 'Deobandi', 'Other'];
// Matches NikahOptions::EDUCATION_LEVELS on the backend. "Other" asks for
// the education as text, which is what gets stored.
const educationLevels = [
  'Matric / O-Levels',
  'Intermediate / A-Levels',
  "Bachelor's",
  "Master's",
  'MPhil / MS',
  'PhD',
  'Madrassah / Islamic Education',
  'N/A',
  'Other',
];

class NikahStep2Screen extends ConsumerStatefulWidget {
  const NikahStep2Screen({super.key});

  @override
  ConsumerState<NikahStep2Screen> createState() => _NikahStep2ScreenState();
}

class _NikahStep2ScreenState extends ConsumerState<NikahStep2Screen> {
  final _sectOtherController = TextEditingController();
  final _educationOtherController = TextEditingController();
  final _professionController = TextEditingController();

  String? _sect;
  String? _education;
  String? _prayerFrequency;
  String? _hijabOrBeard;
  String? _smokes;
  String? _diet;
  bool _busy = false;
  String? _error;
  bool _prefilled = false;

  @override
  void initState() {
    super.initState();
    // The profile fetch can still be in flight when this screen mounts;
    // build()'s ref.listen catches that case.
    final profile = ref.read(nikahControllerProvider).profile;
    if (profile != null) _prefillFrom(profile);
  }

  void _prefillFrom(NikahProfile profile) {
    _prefilled = true;
    _professionController.text = profile.profession ?? '';
    _prayerFrequency = profile.prayerFrequency;
    _hijabOrBeard = profile.hijabOrBeard;
    _smokes = profile.smokes;
    _diet = profile.diet;

    if (profile.sect != null && profile.sect!.isNotEmpty) {
      if (sectOptions.contains(profile.sect)) {
        _sect = profile.sect;
      } else {
        _sect = 'Other';
        _sectOtherController.text = profile.sect!;
      }
    }

    // A typed "Other" education is stored as the text itself.
    if (profile.education != null && profile.education!.isNotEmpty) {
      if (educationLevels.contains(profile.education)) {
        _education = profile.education;
      } else {
        _education = 'Other';
        _educationOtherController.text = profile.education!;
      }
    }
  }

  @override
  void dispose() {
    _sectOtherController.dispose();
    _educationOtherController.dispose();
    _professionController.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final l10n = AppLocalizations.of(context)!;

    if (_sect == null || _sect!.isEmpty) {
      setState(() => _error = l10n.nikahPleaseSelectSect);
      return;
    }
    if (_education == null || _education!.isEmpty) {
      setState(() => _error = l10n.nikahPleaseSelectEducation);
      return;
    }
    if (_education == 'Other' && _educationOtherController.text.trim().isEmpty) {
      setState(() => _error = l10n.educationOtherHint);
      return;
    }
    if (_professionController.text.trim().isEmpty) {
      setState(() => _error = l10n.nikahPleaseEnterProfession);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(nikahControllerProvider.notifier).save({
        'sect': _sect,
        'sect_other': _sect == 'Other' ? _sectOtherController.text.trim() : null,
        'prayer_frequency': _prayerFrequency,
        'hijab_or_beard': _hijabOrBeard,
        'smokes': _smokes,
        'diet': _diet,
        'education': _education,
        'education_other': _education == 'Other' ? _educationOtherController.text.trim() : null,
        'profession': _professionController.text.trim(),
      });
      if (mounted) continueWizard(context, '/nikah/wizard/step3');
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
    final l10n = AppLocalizations.of(context)!;
    if (!_prefilled) {
      ref.listen(nikahControllerProvider, (previous, next) {
        if (next.profile != null && !_prefilled) {
          setState(() => _prefillFrom(next.profile!));
        }
      });
    }

    return StepWizardScaffold(
      title: l10n.nikahDeenEducationTitle,
      stepIndex: 1,
      totalSteps: 5,
      nextLabel: l10n.nikahNextFamilyGuardian,
      onNext: _next,
      busy: _busy,
      theme: ModuleThemes.forModule('nikah'),
      errorText: _error,
      onBack: () => context.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.nikahDeenEducationIntro, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _sect,
            decoration: InputDecoration(label: requiredLabel(l10n.sectLabel)),
            items: sectOptions
                .map((s) => DropdownMenuItem(value: s, child: Text(sectLabel(l10n, s))))
                .toList(),
            onChanged: (v) => setState(() => _sect = v),
          ),
          if (_sect == 'Other') ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _sectOtherController,
              decoration: InputDecoration(labelText: l10n.nikahEnterSectLabel),
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _prayerFrequency,
            decoration: InputDecoration(labelText: l10n.nikahPrayerFrequencyLabel),
            items: prayerOptions(l10n).entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => setState(() => _prayerFrequency = v),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _hijabOrBeard,
            decoration: InputDecoration(labelText: l10n.hijabBeardLabel),
            items: hijabBeardOptions(l10n).entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => setState(() => _hijabOrBeard = v),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _smokes,
            decoration: InputDecoration(labelText: l10n.nikahSmokingLabel),
            items: smokesOptions(l10n).entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => setState(() => _smokes = v),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _diet,
            decoration: InputDecoration(labelText: l10n.dietLabel),
            items: dietOptions(l10n).entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => setState(() => _diet = v),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            initialValue: _education,
            isExpanded: true,
            decoration: InputDecoration(label: requiredLabel(l10n.educationLabel)),
            items: educationLevels
                .map((e) => DropdownMenuItem(value: e, child: Text(educationLabel(l10n, e))))
                .toList(),
            onChanged: (v) => setState(() => _education = v),
          ),
          if (_education == 'Other') ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _educationOtherController,
              decoration: InputDecoration(label: requiredLabel(l10n.educationOtherHint)),
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _professionController,
            decoration: InputDecoration(label: requiredLabel(l10n.professionLabel)),
          ),
        ],
      ),
    );
  }
}
