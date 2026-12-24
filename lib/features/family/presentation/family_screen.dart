import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/input/smart_input.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/press_scale.dart';
import '../../../shared/widgets/required_label.dart';
import '../../auth/state/auth_controller.dart';
import '../data/family_repository.dart';

/// "Make a profile for my son/daughter" (owner, 12 Dec 2026). Each child
/// gets their own account; the parent opens it from here (switches the app
/// into it), and a banner at the bottom switches back.
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final auth = ref.watch(authControllerProvider);
    final async = ref.watch(familyOverviewProvider);
    final theme = ModuleThemes.forModule('nikah');

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.familyTitle)),
        body: SafeArea(
          child: auth.managingChild || (auth.user?.isChildAccount ?? false)
              ? _Message(text: l10n.familyChildAccountNote)
              : RefreshIndicator(
                  onRefresh: () => ref.refresh(familyOverviewProvider.future),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFB8455A), Color(0xFFD9707F)]),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.familyIntroTitle, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            Text(l10n.familyIntroBody, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      ...async.when(
                        loading: () => [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
                        error: (e, _) => [
                          _Message(text: e is ApiException ? e.displayMessage : '$e'),
                          TextButton(onPressed: () => ref.invalidate(familyOverviewProvider), child: Text(l10n.retry)),
                        ],
                        data: (overview) => [
                          Text(l10n.familyYourChildren, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          const SizedBox(height: 8),
                          if (overview.children.isEmpty)
                            Text(l10n.familyNoChildrenYet, style: TextStyle(color: Colors.grey.shade600)),
                          for (final child in overview.children) _ChildTile(child: child),
                          const SizedBox(height: 20),
                          if (overview.canAdd) const _AddChildForm(),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  const _Message({required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
      );
}

class _ChildTile extends ConsumerStatefulWidget {
  final ChildAccount child;
  const _ChildTile({required this.child});

  @override
  ConsumerState<_ChildTile> createState() => _ChildTileState();
}

class _ChildTileState extends ConsumerState<_ChildTile> {
  bool _opening = false;

  Future<void> _open() async {
    setState(() => _opening = true);
    try {
      await ref.read(authControllerProvider.notifier).switchToChild(widget.child.id);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.familyNowManaging(widget.child.name))));
      context.go('/nikah');
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage), backgroundColor: Colors.red.shade700));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final child = widget.child;
    final (statusText, statusColor) = !child.hasNikahProfile
        ? (l10n.familyNoProfileYet, Colors.grey.shade700)
        : child.verificationStatus == 'verified'
            ? (l10n.familyVerified, Colors.green.shade700)
            : (l10n.familyProfileStarted, Colors.orange.shade800);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Text(child.gender == 'female' ? '👧' : '👦', style: const TextStyle(fontSize: 30)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(child.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(statusText, style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            PressScale(
              child: FilledButton(
                onPressed: _opening ? null : _open,
                child: _opening
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.familyOpen),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddChildForm extends ConsumerStatefulWidget {
  const _AddChildForm();

  @override
  ConsumerState<_AddChildForm> createState() => _AddChildFormState();
}

class _AddChildFormState extends ConsumerState<_AddChildForm> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  String? _gender;
  bool _saving = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    if (_name.text.trim().isEmpty || _gender == null) {
      setState(() => _error = l10n.familyNeedNameAndGender);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _fieldErrors = {};
    });
    try {
      final message = await ref.read(familyRepositoryProvider).addChild(
            name: _name.text.trim(),
            gender: _gender!,
            email: _email.text.trim(),
            phone: normalizePhone(_phone.text) ?? _phone.text.trim(),
          );
      if (!mounted) return;
      _name.clear();
      _email.clear();
      _phone.clear();
      setState(() => _gender = null);
      ref.invalidate(familyOverviewProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.green.shade700));
    } on ApiException catch (e) {
      setState(() {
        _error = e.displayMessage;
        _fieldErrors = {for (final entry in e.fieldErrors.entries) entry.key: entry.value.first};
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('➕ ${l10n.familyAddTitle}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: InputDecoration(label: requiredLabel(l10n.familyNameLabel), errorText: _fieldErrors['name']),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            requiredLabel(l10n.familySonOrDaughter),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(label: Text('👦 ${l10n.familySon}'), selected: _gender == 'male', onSelected: (_) => setState(() => _gender = 'male')),
                ChoiceChip(label: Text('👧 ${l10n.familyDaughter}'), selected: _gender == 'female', onSelected: (_) => setState(() => _gender = 'female')),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: l10n.familyEmailOptional, errorText: _fieldErrors['email']),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [PhoneInputFormatter()],
              decoration: InputDecoration(labelText: l10n.familyPhoneOptional, hintText: '03XXXXXXXXX', errorText: _fieldErrors['phone']),
            ),
            const SizedBox(height: 6),
            Text(l10n.familyContactHint, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 14),
            PressScale(
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.familyCreateAccount, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
