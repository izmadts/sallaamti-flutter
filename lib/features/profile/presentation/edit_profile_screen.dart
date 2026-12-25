import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../shared/input/smart_input.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/data/city_search_repository.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/async_searchable_picker.dart';
import '../../../shared/widgets/authed_avatar.dart';
import '../../auth/state/auth_controller.dart';
import '../data/profile_repository.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final _nameController = TextEditingController(text: ref.read(authControllerProvider).user?.name ?? '');
  late final _emailController = TextEditingController(text: ref.read(authControllerProvider).user?.email ?? '');
  late final _phoneController = TextEditingController(text: ref.read(authControllerProvider).user?.phone ?? '');
  late final _cityController = TextEditingController(text: ref.read(authControllerProvider).user?.city ?? '');
  String? _gender;
  // Set once at load, from whatever gender was already on the account —
  // not re-evaluated from `_gender` itself, which the dropdown below would
  // otherwise mutate. Locked once a real value exists; backend drops any
  // changed value anyway (see Api\V1\ProfileController::update()), this
  // just keeps the UI from implying a change will take effect.
  bool _genderLocked = false;
  File? _newAvatar;

  bool _savingProfile = false;
  String? _profileError;

  bool _nikah = true;
  bool _quran = true;
  bool _counseling = true;
  bool _skills = true;
  bool _savingModules = false;
  String? _modulesError;
  bool _modulesInitialized = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  void _initModulesOnce() {
    if (_modulesInitialized) return;
    final modules = ref.read(authControllerProvider).user?.modules ?? {};
    _nikah = modules['nikah'] ?? true;
    _quran = modules['quran'] ?? true;
    _counseling = modules['counseling'] ?? true;
    _skills = modules['skills'] ?? true;
    _modulesInitialized = true;
  }

  @override
  void initState() {
    super.initState();
    _gender = ref.read(authControllerProvider).user?.gender;
    _genderLocked = _gender != null;
    _initModulesOnce();
    _refreshGenderLockFromServer();
  }

  // The cached auth user can be stale if gender was set/changed by an admin
  // since this device last logged in or saved its own profile (nothing else
  // pushes a fresh user into authControllerProvider in between) — without
  // this, the dropdown above could show as editable even though the
  // backend already has a real value and will silently drop any change
  // (see Api\V1\ProfileController::update()), which looked like gender
  // "unlocking itself again" rather than the UI just being out of date.
  Future<void> _refreshGenderLockFromServer() async {
    try {
      final fresh = await ref.read(authRepositoryProvider).me();
      ref.read(authControllerProvider.notifier).setUser(fresh);
      if (mounted) {
        setState(() {
          _gender = fresh.gender;
          _genderLocked = fresh.gender != null;
        });
      }
    } catch (_) {
      // Non-fatal — keeps whatever the cached value already showed.
    }
  }

  // Same live-search picker as the Nikah wizard's City field (global, no
  // country/state scoping here — this is the general account profile, not
  // a Nikah-specific form) — replaces a bare free-text box that had no
  // validation or suggestions at all.
  Future<void> _pickCity() async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => AsyncSearchablePicker(
        title: l10n.selectCityTitle,
        search: (query) => ref.read(citySearchRepositoryProvider).search(query: query),
      ),
    );
    if (selected != null) setState(() => _cityController.text = selected);
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1280, maxHeight: 1280);
    if (picked != null) setState(() => _newAvatar = File(picked.path));
  }

  Future<void> _saveProfile() async {
    final l10n = AppLocalizations.of(context)!;
    if (_nameController.text.trim().isEmpty) {
      setState(() => _profileError = l10n.pleaseEnterYourNameError);
      return;
    }

    setState(() {
      _savingProfile = true;
      _profileError = null;
    });

    try {
      final updated = await ref.read(profileRepositoryProvider).update(
            name: _nameController.text.trim(),
            email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
            phone: _phoneController.text.trim().isEmpty ? null : (normalizePhone(_phoneController.text) ?? _phoneController.text.trim()),
            gender: _gender,
            city: _cityController.text.trim().isEmpty ? null : _cityController.text.trim(),
            avatar: _newAvatar,
          );
      ref.read(authControllerProvider.notifier).setUser(updated);
      if (mounted) {
        setState(() => _newAvatar = null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.profileUpdatedMessage)));
      }
    } on ApiException catch (e) {
      setState(() => _profileError = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _profileError = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _saveModules() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _savingModules = true;
      _modulesError = null;
    });

    try {
      final updated = await ref.read(profileRepositoryProvider).updateModules(
            nikah: _nikah,
            quran: _quran,
            counseling: _counseling,
            skills: _skills,
          );
      ref.read(authControllerProvider.notifier).setUser(updated);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.modulesUpdatedMessage)));
    } on ApiException catch (e) {
      setState(() => _modulesError = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _modulesError = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _savingModules = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authControllerProvider).user;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.editProfileLabel)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Stack(
                children: [
                  if (_newAvatar != null)
                    CircleAvatar(radius: 48, backgroundColor: Colors.teal.withValues(alpha: 0.1), backgroundImage: FileImage(_newAvatar!))
                  else
                    AuthedAvatar(
                      url: user?.avatarUrl,
                      radius: 48,
                      backgroundColor: Colors.teal.withValues(alpha: 0.1),
                      fallback: const Icon(Icons.person, size: 40),
                    ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: InkWell(
                      onTap: _pickAvatar,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.profileInformationTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 16),
                    if (_profileError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
                        child: Text(_profileError!, style: TextStyle(color: Colors.red.shade700)),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(controller: _nameController, decoration: InputDecoration(labelText: l10n.nameLabel)),
                    const SizedBox(height: 12),
                    TextFormField(controller: _emailController, decoration: InputDecoration(labelText: l10n.emailLabel), keyboardType: TextInputType.emailAddress),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneController,
                      decoration: InputDecoration(labelText: l10n.phoneLabel, helperText: l10n.phoneFormatHint),
                      keyboardType: TextInputType.phone,
                      inputFormatters: [PhoneInputFormatter()],
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: (v) => (v == null || v.trim().isEmpty || normalizePhone(v) != null) ? null : l10n.phoneInvalidMessage,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _gender,
                      decoration: InputDecoration(labelText: l10n.genderLabel),
                      items: [
                        DropdownMenuItem(value: 'male', child: Text(l10n.genderMale)),
                        DropdownMenuItem(value: 'female', child: Text(l10n.genderFemale)),
                      ],
                      onChanged: _genderLocked ? null : (v) => setState(() => _gender = v),
                    ),
                    if (_genderLocked) ...[
                      const SizedBox(height: 4),
                      Text(
                        l10n.genderLockedMessage,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _cityController,
                      readOnly: true,
                      onTap: _pickCity,
                      decoration: InputDecoration(labelText: l10n.cityLabel, suffixIcon: const Icon(Icons.search)),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _savingProfile ? null : _saveProfile,
                      child: _savingProfile
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(l10n.saveProfileButton),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.moduleVisibilityTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text(
                      l10n.moduleVisibilitySubtitle,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    if (_modulesError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
                        child: Text(_modulesError!, style: TextStyle(color: Colors.red.shade700)),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.moduleNikahLabel),
                      value: _nikah,
                      onChanged: (v) => setState(() => _nikah = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.moduleQuranLabel),
                      value: _quran,
                      onChanged: (v) => setState(() => _quran = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.moduleCounselingLabel),
                      value: _counseling,
                      onChanged: (v) => setState(() => _counseling = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.moduleSkillsLabel),
                      value: _skills,
                      onChanged: (v) => setState(() => _skills = v),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _savingModules ? null : _saveModules,
                      child: _savingModules
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(l10n.saveModulesButton),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
