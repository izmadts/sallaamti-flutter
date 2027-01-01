import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/state/auth_controller.dart';

/// Google Play account deletion policy (1 Jan 2027): delete the account from
/// inside the app, same as the website. It is deactivated now and kept 30
/// days (logging in again brings it back), then deleted for good.
/// With a password of their own the member types it; a Google / phone sign-up
/// types DELETE instead.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete(bool withPassword) async {
    final l10n = AppLocalizations.of(context)!;
    final value = _controller.text.trim();
    if (value.isEmpty || (!withPassword && value.toUpperCase() != 'DELETE')) {
      setState(() => _error = withPassword ? l10n.deleteAccountPasswordNeeded : l10n.deleteAccountTypeDelete);
      return;
    }

    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAccountConfirmTitle),
        content: Text(l10n.deleteAccountConfirmMessage),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.deleteAccountButton),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).post('/profile/delete-account',
          data: withPassword ? {'password': value} : {'confirm': 'DELETE'});
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.deleteAccountDoneTitle),
          content: Text(res['message']?.toString() ?? l10n.deleteAccountDoneTitle),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.okLabel))],
        ),
      );
      await ref.read(authControllerProvider.notifier).logout();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final withPassword = ref.watch(authControllerProvider).user?.hasRealPassword ?? true;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.deleteAccountTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.red.shade700),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l10n.deleteAccountWarningTitle, style: TextStyle(fontWeight: FontWeight.w800, color: Colors.red.shade800))),
                ]),
                const SizedBox(height: 8),
                Text(l10n.deleteAccountWarningBody, style: const TextStyle(height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _controller,
            obscureText: withPassword,
            textCapitalization: withPassword ? TextCapitalization.none : TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: withPassword ? l10n.deleteAccountPasswordLabel : l10n.deleteAccountTypeDeleteLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _busy ? null : () => _delete(withPassword),
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.delete_forever),
            label: Text(l10n.deleteAccountButton, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
