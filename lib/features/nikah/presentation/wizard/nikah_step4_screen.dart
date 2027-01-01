import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/input/smart_input.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/module_themes.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../shared/widgets/required_label.dart';
import '../../../../shared/widgets/step_wizard_scaffold.dart';
import '../../domain/nikah_labels.dart';
import '../../domain/nikah_profile.dart';
import '../../state/nikah_controller.dart';
import 'wizard_nav.dart';
import 'nikah_step2_screen.dart' show sectOptions, educationLevels;

// Step 4 of the shared wizard: About & Partner Preferences. Age range,
// preferred sect and preferred marital status are required (owner, 12 Dec
// 2026). Sect and marital status take one or more values, or "Any"; they go
// to the API as lists and come back as pref_*_list / pref_*_any.

class NikahStep4Screen extends ConsumerStatefulWidget {
  const NikahStep4Screen({super.key});

  @override
  ConsumerState<NikahStep4Screen> createState() => _NikahStep4ScreenState();
}

class _NikahStep4ScreenState extends ConsumerState<NikahStep4Screen> {
  final _aboutController = TextEditingController();
  final _expectationsController = TextEditingController();
  final _prefMinAgeController = TextEditingController();
  final _prefMaxAgeController = TextEditingController();
  final _prefCityController = TextEditingController();
  final _prefIncomeController = TextEditingController();
  final _prefOtherController = TextEditingController();
  final Set<String> _prefSects = {};
  final Set<String> _prefMarital = {};
  bool _prefSectAny = false;
  bool _prefMaritalAny = false;
  String? _prefEducation;
  bool _busy = false;
  String? _error;
  bool _prefilled = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(nikahControllerProvider).profile;
    if (profile != null) _prefillFrom(profile);
  }

  void _prefillFrom(NikahProfile profile) {
    _prefilled = true;
    _aboutController.text = profile.about ?? '';
    _expectationsController.text = profile.expectations ?? '';
    _prefMinAgeController.text = profile.prefMinAge?.toString() ?? '';
    _prefMaxAgeController.text = profile.prefMaxAge?.toString() ?? '';
    _prefCityController.text = profile.prefCity ?? '';
    _prefIncomeController.text = profile.prefIncome ?? '';
    _prefOtherController.text = profile.prefOther ?? '';
    // An old free-text value that is not one of the options is dropped, so
    // the member picks again from the list.
    _prefEducation = profile.prefEducation == prefAny || educationLevels.contains(profile.prefEducation) ? profile.prefEducation : null;
    _prefSectAny = profile.prefSectAny;
    _prefMaritalAny = profile.prefMaritalStatusAny;
    _prefSects.addAll(profile.prefSectList.where(sectOptions.contains));
    _prefMarital.addAll(profile.prefMaritalStatusList.where(maritalStatusValues.contains));
  }

  @override
  void dispose() {
    _aboutController.dispose();
    _expectationsController.dispose();
    _prefMinAgeController.dispose();
    _prefMaxAgeController.dispose();
    _prefCityController.dispose();
    _prefIncomeController.dispose();
    _prefOtherController.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final l10n = AppLocalizations.of(context)!;

    if (_expectationsController.text.trim().isEmpty) {
      setState(() => _error = l10n.nikahLookingForPartnerRequired);
      return;
    }
    final minAge = int.tryParse(_prefMinAgeController.text.trim());
    final maxAge = int.tryParse(_prefMaxAgeController.text.trim());
    if (minAge == null || maxAge == null) {
      setState(() => _error = l10n.nikahPleaseEnterAgeRange);
      return;
    }
    if (minAge < 18 || maxAge > 100 || maxAge < minAge) {
      setState(() => _error = l10n.nikahAgeRangeInvalid);
      return;
    }
    if (!_prefSectAny && _prefSects.isEmpty) {
      setState(() => _error = l10n.nikahPleaseSelectPrefSect);
      return;
    }
    if (!_prefMaritalAny && _prefMarital.isEmpty) {
      setState(() => _error = l10n.nikahPleaseSelectPrefMarital);
      return;
    }
    // Owner, 1 Jan 2027: minimum education is required too (Any is fine).
    if (_prefEducation == null) {
      setState(() => _error = l10n.nikahPleaseSelectMinEducation);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(nikahControllerProvider.notifier).save({
        'about': _aboutController.text.trim(),
        'expectations': _expectationsController.text.trim(),
        'pref_min_age': minAge,
        'pref_max_age': maxAge,
        'pref_city': _prefCityController.text.trim(),
        'pref_sect': _prefSectAny ? [prefAny] : _prefSects.toList(),
        'pref_education': _prefEducation ?? '',
        'pref_marital_status': _prefMaritalAny ? [prefAny] : _prefMarital.toList(),
        'pref_income': _prefIncomeController.text.trim(),
        'pref_other': _prefOtherController.text.trim(),
      });
      if (mounted) continueWizard(context, '/nikah/wizard/step5');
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
      title: l10n.nikahAboutPartnerPrefsTitle,
      stepIndex: 3,
      totalSteps: 5,
      nextLabel: l10n.nikahNextPhotoVisibility,
      onNext: _next,
      busy: _busy,
      theme: ModuleThemes.forModule('nikah'),
      errorText: _error,
      onBack: () => context.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.nikahInYourOwnWordsTitle,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _aboutController,
            decoration: InputDecoration(labelText: l10n.nikahAboutYourselfLabel),
            maxLines: 4,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _expectationsController,
            decoration: InputDecoration(label: requiredLabel(l10n.nikahLookingForLabel)),
            maxLines: 4,
          ),
          const SizedBox(height: 24),
          Text(
            l10n.nikahPartnerPreferencesTitle,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.nikahPartnerPrefsRequiredNote,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _prefMinAgeController,
                  decoration: InputDecoration(label: requiredLabel(l10n.prefMinAgeLabel)),
                  keyboardType: TextInputType.number,
                  inputFormatters: wholeNumberFormatters(maxDigits: 2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _prefMaxAgeController,
                  decoration: InputDecoration(label: requiredLabel(l10n.prefMaxAgeLabel)),
                  keyboardType: TextInputType.number,
                  inputFormatters: wholeNumberFormatters(maxDigits: 2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _MultiPick(
            label: l10n.nikahPreferredSectLabel,
            options: {for (final s in sectOptions) s: sectLabel(l10n, s)},
            selected: _prefSects,
            any: _prefSectAny,
            onAny: (v) => setState(() {
              _prefSectAny = v;
              if (v) _prefSects.clear();
            }),
            onToggle: (value, on) => setState(() {
              on ? _prefSects.add(value) : _prefSects.remove(value);
              if (on) _prefSectAny = false;
            }),
          ),
          const SizedBox(height: 20),
          _MultiPick(
            label: l10n.nikahPreferredMaritalStatusLabel,
            options: maritalStatusOptions(l10n),
            selected: _prefMarital,
            any: _prefMaritalAny,
            onAny: (v) => setState(() {
              _prefMaritalAny = v;
              if (v) _prefMarital.clear();
            }),
            onToggle: (value, on) => setState(() {
              on ? _prefMarital.add(value) : _prefMarital.remove(value);
              if (on) _prefMaritalAny = false;
            }),
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _prefCityController,
            decoration: InputDecoration(labelText: l10n.nikahPreferredCityLabel),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _prefEducation,
            decoration: InputDecoration(
              label: requiredLabel(l10n.nikahPreferredEducationLabel),
              helperText: l10n.nikahMinEducationHelper,
              helperMaxLines: 2,
            ),
            isExpanded: true,
            items: [
              DropdownMenuItem(value: prefAny, child: Text(l10n.anyOptionLabel)),
              ...educationLevels
                  .where((e) => e != 'Other')
                  .map((e) => DropdownMenuItem(value: e, child: Text(educationLabel(l10n, e)))),
            ],
            onChanged: (v) => setState(() => _prefEducation = v),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _prefIncomeController,
            decoration: InputDecoration(labelText: l10n.nikahPreferredIncomeLabel),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _prefOtherController,
            decoration: InputDecoration(labelText: l10n.nikahOtherPreferencesLabel),
            maxLines: 3,
          ),
        ],
      ),
    );
  }
}

/// "Any" plus one chip per option; picking an option clears Any and
/// picking Any clears the options.
class _MultiPick extends StatelessWidget {
  final String label;
  final Map<String, String> options;
  final Set<String> selected;
  final bool any;
  final ValueChanged<bool> onAny;
  final void Function(String value, bool on) onToggle;

  const _MultiPick({
    required this.label,
    required this.options,
    required this.selected,
    required this.any,
    required this.onAny,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        requiredLabel(label),
        const SizedBox(height: 2),
        Text(l10n.nikahPickOneOrMoreOrAny, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilterChip(
              label: Text(l10n.anyOptionLabel),
              selected: any,
              selectedColor: color.withValues(alpha: 0.18),
              onSelected: onAny,
            ),
            ...options.entries.map(
              (e) => FilterChip(
                label: Text(e.value),
                selected: selected.contains(e.key),
                selectedColor: color.withValues(alpha: 0.18),
                onSelected: (on) => onToggle(e.key, on),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
