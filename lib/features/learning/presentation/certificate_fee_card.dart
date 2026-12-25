import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_exception.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/learning_repository.dart';

// Digital Skills certificate fee (owner, 25 Dec 2026): pay once, our team
// confirms the screenshot, then the final test and the certificate open.
// IZMAdts colours, like the rest of the Digital Skills courses.
const _navy = Color(0xFF1A1348);
const _purple = Color(0xFF7566ED);

class CertificateFeeCard extends StatelessWidget {
  final int courseId;
  final CertificateFeeInfo fee;
  final VoidCallback onSubmitted;
  const CertificateFeeCard({super.key, required this.courseId, required this.fee, required this.onSubmitted});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final waiting = fee.status == 'submitted';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_navy, Color(0xFF2E2190)]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🎓 ${l10n.certFeeTitle}', style: const TextStyle(color: Color(0xFFC9C3FF), fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Rs ${fee.amount}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(l10n.certFeeExplain, style: const TextStyle(color: Colors.white70)),
          if (fee.status == 'rejected') ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10)),
              child: Text('❌ ${l10n.certFeeRejected}${(fee.rejectionReason ?? '').isNotEmpty ? '\n${fee.rejectionReason}' : ''}',
                  style: TextStyle(color: Colors.red.shade800)),
            ),
          ],
          const SizedBox(height: 12),
          if (waiting)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFFD166), borderRadius: BorderRadius.circular(10)),
              child: Text('⏳ ${l10n.certFeeWaiting}', style: const TextStyle(fontWeight: FontWeight.w700, color: _navy)),
            )
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD166), foregroundColor: _navy),
                onPressed: () async {
                  final ok = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => _CertificateFeeSheet(courseId: courseId, fee: fee),
                  );
                  if (ok == true) onSubmitted();
                },
                icon: const Icon(Icons.payments),
                label: Text(l10n.certFeePay, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }
}

class _CertificateFeeSheet extends ConsumerStatefulWidget {
  final int courseId;
  final CertificateFeeInfo fee;
  const _CertificateFeeSheet({required this.courseId, required this.fee});

  @override
  ConsumerState<_CertificateFeeSheet> createState() => _CertificateFeeSheetState();
}

class _CertificateFeeSheetState extends ConsumerState<_CertificateFeeSheet> {
  String _method = 'jazzcash';
  final _ref = TextEditingController();
  File? _shot;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.fee.accounts.isNotEmpty) _method = widget.fee.accounts.first.method;
  }

  @override
  void dispose() {
    _ref.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1280, maxHeight: 1280);
    if (x != null) setState(() => _shot = File(x.path));
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    if (_shot == null) {
      setState(() => _error = l10n.certFeeNeedScreenshot);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(learningRepositoryProvider).submitCertificateFee(widget.courseId, method: _method, reference: _ref.text.trim(), screenshot: _shot!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.certFeeSent)));
      Navigator.of(context).pop(true);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('1. ${l10n.certFeeSendTo} (Rs ${widget.fee.amount})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            if (widget.fee.accounts.isEmpty) Text(l10n.certFeeNoAccounts, style: TextStyle(color: Colors.red.shade700)),
            ...widget.fee.accounts.map((a) => Card(
                  elevation: 0,
                  color: const Color(0xFFF3F1FF),
                  child: ListTile(
                    title: Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([a.number, if ((a.iban ?? '').isNotEmpty) 'IBAN ${a.iban}', a.title].whereType<String>().where((t) => t.isNotEmpty).join('\n')),
                    trailing: (a.number ?? '').isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.copy, color: _purple),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: a.number!));
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.certFeeCopied)));
                            },
                          ),
                  ),
                )),
            const SizedBox(height: 12),
            Text('2. ${l10n.certFeeUpload}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _method,
              decoration: InputDecoration(labelText: l10n.certFeeMethod, border: const OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'jazzcash', child: Text('JazzCash')),
                DropdownMenuItem(value: 'easypaisa', child: Text('EasyPaisa')),
                DropdownMenuItem(value: 'bank_transfer', child: Text('Bank')),
              ],
              onChanged: (v) => setState(() => _method = v ?? 'jazzcash'),
            ),
            const SizedBox(height: 10),
            TextField(controller: _ref, maxLength: 100, decoration: InputDecoration(labelText: l10n.certFeeReference, border: const OutlineInputBorder())),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: Icon(_shot == null ? Icons.image : Icons.check_circle, color: _shot == null ? _purple : Colors.green),
              label: Text(_shot == null ? l10n.certFeePickScreenshot : l10n.certFeeScreenshotReady),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Colors.red.shade700))),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(46)),
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(l10n.certFeeSubmit, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
