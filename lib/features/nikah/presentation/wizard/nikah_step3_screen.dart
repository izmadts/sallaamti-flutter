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

// Step 3 of the shared wizard: Family & Guardian. The guardian used to sit
// at the bottom of Basic Info; it now comes first here, as on the website
// and in the counselor app. Name, phone and relation are required.

// Social-class terms, not household structure (owner, 21 Nov 2026). Stored
// value stays this literal English string — see familyTypeLabel().
const _familyTypeOptions = ['Elite', 'High Class', 'Middle', 'Lower Middle', 'Other'];
const _commonLanguages = ['Urdu', 'English', 'Punjabi', 'Sindhi', 'Pashto', 'Saraiki', 'Balochi'];

class NikahStep3Screen extends ConsumerStatefulWidget {
  const NikahStep3Screen({super.key});

  @override
  ConsumerState<NikahStep3Screen> createState() => _NikahStep3ScreenState();
}

class _NikahStep3ScreenState extends ConsumerState<NikahStep3Screen> {
  final _formKey = GlobalKey<FormState>();
  final _guardianNameController = TextEditingController();
  final _guardianContactController = TextEditingController();
  final _guardianRelationOtherController = TextEditingController();
  final _casteController = TextEditingController();
  final _familyTypeOtherController = TextEditingController();
  final _languageOtherController = TextEditingController();

  String? _guardianRelation;
  String? _familyType;
  final Set<String> _languages = {};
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
    _guardianNameController.text = profile.guardianName ?? '';
    _guardianContactController.text = profile.guardianContact ?? '';
    _casteController.text = profile.caste ?? '';

    if (profile.guardianRelation != null && profile.guardianRelation!.isNotEmpty) {
      if (guardianRelationValues.contains(profile.guardianRelation)) {
        _guardianRelation = profile.guardianRelation;
      } else {
        _guardianRelation = 'Other';
        _guardianRelationOtherController.text = profile.guardianRelation!;
      }
    }

    if (profile.familyType != null && profile.familyType!.isNotEmpty) {
      if (_familyTypeOptions.contains(profile.familyType)) {
        _familyType = profile.familyType;
      } else {
        _familyType = 'Other';
        _familyTypeOtherController.text = profile.familyType!;
      }
    }

    // Reverses ValidatesNikahProfile::resolveLanguage() on the backend: the
    // common ones from the checklist plus one free-text entry, joined ', '.
    if (profile.language != null && profile.language!.isNotEmpty) {
      for (final part in profile.language!.split(',')) {
        final trimmed = part.trim();
        if (trimmed.isEmpty) continue;
        if (_commonLanguages.contains(trimmed)) {
          _languages.add(trimmed);
        } else {
          _languageOtherController.text = trimmed;
        }
      }
    }
  }

  @override
  void dispose() {
    _guardianNameController.dispose();
    _guardianContactController.dispose();
    _guardianRelationOtherController.dispose();
    _casteController.dispose();
    _familyTypeOtherController.dispose();
    _languageOtherController.dispose();
    super.dispose();
  }

  String? get _relationValue =>
      _guardianRelation == 'Other' ? _guardianRelationOtherController.text.trim() : _guardianRelation;

  Future<void> _next() async {
    final l10n = AppLocalizations.of(context)!;
    final fieldsValid = _formKey.currentState!.validate();

    final relation = _relationValue;
    if (relation == null || relation.isEmpty) {
      setState(() => _error = l10n.nikahPleaseSelectGuardianRelation);
      return;
    }
    if (!fieldsValid) {
      setState(() => _error = null);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(nikahControllerProvider.notifier).save({
        'guardian_name': _guardianNameController.text.trim(),
        'guardian_contact': normalizePhone(_guardianContactController.text) ?? _guardianContactController.text.trim(),
        'guardian_relation': relation,
        'caste': _casteController.text.trim(),
        'family_type': _familyType == 'Other' ? _familyTypeOtherController.text.trim() : _familyType,
        'languages': _languages.toList(),
        'language_other': _languageOtherController.text.trim(),
      });
      if (mounted) continueWizard(context, '/nikah/wizard/step4');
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

    String? required(String? v) => (v == null || v.trim().isEmpty) ? l10n.fieldRequired : null;

    return StepWizardScaffold(
      title: l10n.nikahFamilyGuardianTitle,
      stepIndex: 2,
      totalSteps: 5,
      nextLabel: l10n.nikahNextAboutPartnerPrefs,
      onNext: _next,
      busy: _busy,
      theme: ModuleThemes.forModule('nikah'),
      errorText: _error,
      onBack: () => context.pop(),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.nikahFamilyGuardianIntro, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 16),
            Text(
              l10n.nikahGuardianWaliTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.nikahGuardianRequiredMessage,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _guardianNameController,
              decoration: InputDecoration(label: requiredLabel(l10n.nikahGuardianNameLabel)),
              validator: required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _guardianContactController,
              decoration: InputDecoration(label: requiredLabel(l10n.nikahGuardianPhoneLabel), helperText: l10n.phoneFormatHint),
              keyboardType: TextInputType.phone,
              inputFormatters: [PhoneInputFormatter()],
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? required(v)
                  : (normalizePhone(v) == null ? l10n.phoneInvalidMessage : null),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _guardianRelation,
              isExpanded: true,
              decoration: InputDecoration(label: requiredLabel(l10n.guardianRelationToYouLabel)),
              items: guardianRelationValues
                  .map((r) => DropdownMenuItem(value: r, child: Text(guardianRelationLabel(l10n, r))))
                  .toList(),
              onChanged: (v) => setState(() => _guardianRelation = v),
            ),
            if (_guardianRelation == 'Other') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _guardianRelationOtherController,
                decoration: InputDecoration(label: requiredLabel(l10n.nikahEnterRelationLabel)),
                validator: required,
              ),
            ],
            const SizedBox(height: 24),
            Text(
              l10n.nikahBackgroundTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _casteController,
              decoration: InputDecoration(labelText: l10n.casteLabel),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _familyType,
              decoration: InputDecoration(labelText: l10n.familyTypeLabel),
              items: _familyTypeOptions
                  .map((f) => DropdownMenuItem(value: f, child: Text(familyTypeLabel(l10n, f))))
                  .toList(),
              onChanged: (v) => setState(() => _familyType = v),
            ),
            if (_familyType == 'Other') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _familyTypeOtherController,
                decoration: InputDecoration(labelText: l10n.nikahEnterFamilyTypeLabel),
              ),
            ],
            const SizedBox(height: 16),
            Text(l10n.nikahLanguagesSpokenLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
            Wrap(
              spacing: 8,
              children: _commonLanguages.map((lang) {
                return FilterChip(
                  label: Text(languageLabel(l10n, lang)),
                  selected: _languages.contains(lang),
                  onSelected: (v) => setState(() => v ? _languages.add(lang) : _languages.remove(lang)),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _languageOtherController,
              decoration: InputDecoration(labelText: l10n.nikahOtherLanguageLabel),
            ),
          ],
        ),
      ),
    );
  }
}
