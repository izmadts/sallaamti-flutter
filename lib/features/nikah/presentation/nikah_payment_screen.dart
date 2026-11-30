import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/analytics/meta_app_events.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../../shared/widgets/image_pick_field.dart';
import '../../../shared/widgets/required_label.dart';
import '../data/nikah_hire_repository.dart';
import '../state/nikah_controller.dart';

class NikahPaymentScreen extends ConsumerStatefulWidget {
  const NikahPaymentScreen({super.key});

  @override
  ConsumerState<NikahPaymentScreen> createState() => _NikahPaymentScreenState();
}

class _NikahPaymentScreenState extends ConsumerState<NikahPaymentScreen> {
  String _method = 'jazzcash';
  File? _screenshot;
  bool _busy = false;
  String? _error;
  bool _submitted = false;

  // Mirrors nikah/payment.blade.php on web: this screen is the single
  // choice point between the flat self-service fee and hiring a Nikah
  // Counselor. Once a Lead exists, the self-service card and the "hire a
  // counselor" CTA both disappear in favor of that Lead's package status.
  HiredLead? _lead;
  bool _loadingLead = true;
  bool _releasing = false;

  @override
  void initState() {
    super.initState();
    _loadLead();
  }

  Future<void> _loadLead() async {
    try {
      final lead = await ref.read(nikahHireRepositoryProvider).myLead();
      if (mounted) setState(() => _lead = lead);
    } catch (_) {
      // Non-fatal — falls back to showing the self-service flow only.
    } finally {
      if (mounted) setState(() => _loadingLead = false);
    }
  }

  Future<void> _release() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.nikahReleaseDialogTitle),
        content: Text(l10n.nikahReleaseDialogContent),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.nikahGoBack)),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _releasing = true);
    try {
      await ref.read(nikahHireRepositoryProvider).release();
      await _loadLead();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    } finally {
      if (mounted) setState(() => _releasing = false);
    }
  }

  Future<void> _copy(String value) async {
    final l10n = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.nikahCopiedToClipboard), duration: const Duration(seconds: 2)));
    }
  }

  Widget _copyableRow(String value, {TextStyle? style}) {
    return Row(
      children: [
        Expanded(child: Text(value, style: style)),
        const SizedBox(width: 4),
        InkWell(
          // Copy the plain digits only — dashes are display formatting, and
          // most payment apps' "enter account number" fields choke on them.
          onTap: () => _copy(value.replaceAll('-', '')),
          borderRadius: BorderRadius.circular(20),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.copy, size: 16, color: Colors.grey),
          ),
        ),
      ],
    );
  }

  Future<void> _pickScreenshot() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1280, maxHeight: 1280);
    if (picked != null) setState(() => _screenshot = File(picked.path));
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    if (_screenshot == null) {
      setState(() => _error = l10n.nikahPaymentScreenshotRequired);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final repo = ref.read(nikahRepositoryProvider);
      await repo.submitPayment(paymentMethod: _method, paymentReference: '', screenshot: _screenshot!);
      // submitPayment() goes through the repository directly, not the
      // controller, so the cached profile in nikahControllerProvider still
      // shows the pre-submission payment_status — refresh it now so the
      // home screen shows "waiting for approval" instead of the stale
      // "pay now" prompt when the user taps back.
      await ref.read(nikahControllerProvider.notifier).refresh();
      final amount = double.tryParse(ref.read(nikahControllerProvider).profile?.paymentAmount ?? '');
      if (amount != null) await logVerificationFeeSubmitted(amount);
      setState(() => _submitted = true);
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

    if (_submitted) {
      return Theme(
        data: ModuleThemes.forModule('nikah'),
        child: Scaffold(
        appBar: AppBar(title: Text(l10n.nikahPaymentSubmittedTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('✅', style: TextStyle(fontSize: 56)),
                const SizedBox(height: 16),
                Text(l10n.nikahPaymentSubmittedTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  l10n.nikahPaymentSubmittedMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => context.go('/nikah'),
                  child: Text(l10n.nikahBackToNikah),
                ),
              ],
            ),
          ),
        ),
        ),
      );
    }

    if (_loadingLead) {
      return Theme(
        data: ModuleThemes.forModule('nikah'),
        child: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    if (_lead != null) {
      return _buildHiredState(context, _lead!);
    }

    // Mirrors web's NikahPaymentController::show(), which redirects away
    // from this page entirely (never renders it) once the fee is waived —
    // a 0-fee/disabled-payment profile, or one already confirmed another
    // way. Reachable here (rather than only via the review screen's own
    // check) from anywhere else in the app that links straight to
    // /nikah/payment, e.g. the dashboard's "pay now" banner.
    if (profile?.paymentStatus == 'confirmed') {
      return Theme(
        data: ModuleThemes.forModule('nikah'),
        child: Scaffold(
          appBar: AppBar(title: Text(l10n.nikahVerificationFeeTitle)),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('✅', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 16),
                  Text(
                    l10n.nikahNoFeeRequiredMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(onPressed: () => context.go('/nikah'), child: Text(l10n.nikahBackToNikah)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Theme(
      data: ModuleThemes.forModule('nikah'),
      child: Scaffold(
      appBar: AppBar(title: Text(l10n.nikahVerificationFeeTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 16),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.nikahOneTimeFeeLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        l10n.nikahFeeAmount(profile?.paymentAmount ?? '—'),
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.nikahPaymentInstructionsMessage,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (profile != null && profile.paymentInstructions.hasAnyMethod)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
        Text(l10n.nikahSendPaymentTo, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        if (profile.paymentInstructions.hasJazzcash) ...[
                          Text(l10n.nikahJazzcashLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          _copyableRow(profile.paymentInstructions.jazzcashNumber!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          if ((profile.paymentInstructions.jazzcashAccountTitle ?? '').isNotEmpty)
                            Text(profile.paymentInstructions.jazzcashAccountTitle!, style: TextStyle(color: Colors.grey.shade600)),
                        ],
                        if (profile.paymentInstructions.hasJazzcash && profile.paymentInstructions.hasBankTransfer) const SizedBox(height: 16),
                        if (profile.paymentInstructions.hasBankTransfer) ...[
                          Text(l10n.nikahBankTransferLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(l10n.nikahBankLabel(profile.paymentInstructions.bankName ?? ''), style: TextStyle(color: Colors.grey.shade700)),
                          if ((profile.paymentInstructions.bankAccountTitle ?? '').isNotEmpty)
                            Text(l10n.nikahAccountTitleLabel(profile.paymentInstructions.bankAccountTitle!), style: TextStyle(color: Colors.grey.shade700)),
                          if ((profile.paymentInstructions.bankAccountNumber ?? '').isNotEmpty)
                            Row(
                              children: [
                                Text(l10n.nikahAccountNoLabel, style: TextStyle(color: Colors.grey.shade700)),
                                Expanded(child: _copyableRow(profile.paymentInstructions.bankAccountNumber!, style: TextStyle(color: Colors.grey.shade700))),
                              ],
                            ),
                          if ((profile.paymentInstructions.bankAccountIban ?? '').isNotEmpty)
                            Row(
                              children: [
                                Text(l10n.nikahIbanLabel, style: TextStyle(color: Colors.grey.shade700)),
                                Expanded(child: _copyableRow(profile.paymentInstructions.bankAccountIban!, style: TextStyle(color: Colors.grey.shade700))),
                              ],
                            ),
                        ],
                      ],
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    l10n.nikahPaymentNotConfiguredMessage,
                    style: const TextStyle(color: Colors.deepOrange),
                  ),
                ),
              const SizedBox(height: 20),
              // Mirrors nikah/payment.blade.php's own status branching — the
              // backend already rejects a resubmission once confirmed (see
              // Api\V1\NikahPaymentController::store()), but showing the
              // form at all to an already-paid member is exactly the
              // "why is it asking me again" confusion that guard doesn't
              // prevent on its own.
              if (profile?.paymentStatus == 'submitted')
                _statusBanner('⏳ ${l10n.nikahPaymentUnderReviewMessage}', Colors.orange)
              else if (profile?.paymentStatus == 'confirmed')
                _statusBanner('✅ ${l10n.nikahPaymentConfirmedMessage}', Colors.green)
              else ...[
                // Admin rejected the last proof: say why, and the form below
                // is open again for a new payment.
                if (profile?.paymentStatus == 'rejected') ...[
                  _statusBanner(
                    '❌ ${l10n.nikahPaymentRejectedMessage}'
                    '${(profile?.paymentRejectionReason ?? '').isNotEmpty ? '\n\n${l10n.nikahPaymentRejectedReasonLabel}: ${profile!.paymentRejectionReason}' : ''}',
                    Colors.red,
                  ),
                  const SizedBox(height: 16),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _method,
                  decoration: InputDecoration(label: requiredLabel(l10n.paymentMethodLabel)),
                  items: [
                    DropdownMenuItem(value: 'jazzcash', child: Text(l10n.jazzcashMethodLabel)),
                    DropdownMenuItem(value: 'bank_transfer', child: Text(l10n.bankTransferMethodLabel)),
                  ],
                  onChanged: (v) => setState(() => _method = v!),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: 160,
                  child: ImagePickField(
                    label: l10n.nikahPaymentScreenshotLabel,
                    file: _screenshot,
                    alreadyUploaded: false,
                    onTap: _pickScreenshot,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(l10n.nikahSubmitPaymentProof),
                ),
              ],
              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.nikahPreferCounselorTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 6),
                      Text(
                        l10n.nikahPreferCounselorMessage,
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () async {
                          await context.push('/nikah/counselor/package?first=1');
                          _loadLead();
                        },
                        child: Text(l10n.nikahBrowseCounselorsButton),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildHiredState(BuildContext context, HiredLead lead) {
    final l10n = AppLocalizations.of(context)!;
    final status = lead.packagePaymentStatus;
    final canRelease = status != 'submitted' && status != 'confirmed';

    return Theme(
      data: ModuleThemes.forModule('nikah'),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.nikahCounselorAppBarTitle),
          actions: [
            if (canRelease)
              TextButton(
                // AppBarTheme.foregroundColor (white) doesn't propagate to a
                // TextButton's own color resolution — without this it
                // defaults to ColorScheme.primary, which for this module is
                // the same rose the AppBar background is, making the button
                // invisible (rose text on a rose bar).
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: _releasing ? null : _release,
                child: _releasing
                    ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.nikahGoBack),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Text('🤝', style: TextStyle(fontSize: 28)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l10n.nikahYourCounselorFallback, style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w600)),
                              Text(lead.counselor?.name ?? '—', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (status == 'submitted')
                  _statusBanner('⏳ ${l10n.nikahPackagePaymentSubmittedMessage}', Colors.orange)
                else if (status == 'confirmed')
                  _statusBanner('✅ ${l10n.nikahPackageActiveMessage}', Colors.green)
                else ...[
                  if (status == 'rejected')
                    _statusBanner('❌ ${l10n.nikahPackageRejectedMessage(lead.packagePaymentRejectionReason ?? '')}', Colors.red),
                  if (status == 'rejected') const SizedBox(height: 12),
                  Text(
                    l10n.nikahChoosePackageWithCounselorMessage,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () async {
                      await context.push('/nikah/counselor/package');
                      _loadLead();
                    },
                    child: Text(l10n.nikahChoosePackageButton),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusBanner(String message, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color.shade50, borderRadius: BorderRadius.circular(12)),
      child: Text(message, style: TextStyle(color: color.shade800, fontSize: 13)),
    );
  }
}
