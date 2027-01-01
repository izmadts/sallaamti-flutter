import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/play_payments.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/theme/module_themes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/authed_avatar.dart';
import '../data/nikah_hire_repository.dart';

const _tierBadges = {
  'nikah_counselor': '🥉',
  'certified_nikah_counselor': '🥈',
  'senior_nikah_counselor': '🥇',
  'regional_nikah_coordinator': '⭐',
};

// Tier names used to just be the raw enum key with underscores swapped for
// spaces (e.g. "certified nikah counselor") — never actually translated.
Map<String, String> _tierLabels(AppLocalizations l10n) => {
      'nikah_counselor': l10n.nikahTierNikahCounselor,
      'certified_nikah_counselor': l10n.nikahTierCertifiedNikahCounselor,
      'senior_nikah_counselor': l10n.nikahTierSeniorNikahCounselor,
      'regional_nikah_coordinator': l10n.nikahTierRegionalNikahCoordinator,
    };

// Entry point is nikah_home_screen.dart's optional "Bring in a Nikah
// Counselor" tile — never forced. Picking someone here creates (or
// reassigns) a Lead behind the scenes; from that point on this member is
// a normal client in that counselor's existing CRM.
class NikahCounselorPickerScreen extends ConsumerStatefulWidget {
  // Set when the member came from the package screen (package-first flow):
  // choosing a counselor then also submits that package payment.
  final PendingPackageChoice? pendingPackage;
  const NikahCounselorPickerScreen({super.key, this.pendingPackage});

  @override
  ConsumerState<NikahCounselorPickerScreen> createState() => _NikahCounselorPickerScreenState();
}

class _NikahCounselorPickerScreenState extends ConsumerState<NikahCounselorPickerScreen> {
  List<NikahCounselor> _counselors = [];
  bool _loading = true;
  bool _hiring = false;
  String? _error;
  Map<String, String> _filters = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(nikahHireRepositoryProvider);
      final counselors = await repo.counselors(city: _filters['city'], gender: _filters['gender']);
      setState(() => _counselors = counselors);
    } on ApiException catch (e) {
      setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = AppLocalizations.of(context)!.errorGeneric);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _CounselorFilterSheet(initial: _filters),
    );
    if (result != null) {
      setState(() => _filters = result);
      _load();
    }
  }

  Future<void> _hire(NikahCounselor counselor) async {
    setState(() => _hiring = true);
    try {
      final repo = ref.read(nikahHireRepositoryProvider);
      final pending = widget.pendingPackage;
      if (pending != null) {
        await repo.hire(counselor.id);
        try {
          await repo.submitPackage(packageId: pending.packageId, paymentMethod: pending.paymentMethod, screenshot: pending.screenshot);
        } on ApiException catch (e) {
          // Hired, but the payment didn't go through: the package screen
          // (for the hired counselor) lets them send it again.
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
            context.go('/nikah/counselor/package');
          }
          return;
        }
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(AppLocalizations.of(ctx)!.nikahPackagePaymentSubmittedTitle),
              content: Text(AppLocalizations.of(ctx)!.nikahPackageAndCounselorDoneMessage(counselor.name, pending.packageName)),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppLocalizations.of(ctx)!.nikahBackToNikah))],
            ),
          );
          if (mounted) context.go('/nikah');
        }
        return;
      }
      await repo.hire(counselor.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.nikahCounselorHiredMessage(counselor.name))));
        // Google Play Payments policy: no package payment in the app; the
        // counselor talks about packages with the member directly.
        kInAppPayments ? context.pushReplacement('/nikah/counselor/package') : context.go('/nikah');
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.displayMessage)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)));
    } finally {
      if (mounted) setState(() => _hiring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Theme(
      data: ModuleThemes.forModule('nikah'),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.nikahChooseCounselorAppBarTitle),
          actions: [
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(icon: const Icon(Icons.tune), tooltip: l10n.filterTooltip, onPressed: _openFilters),
                if (_filters.isNotEmpty)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: Color(0xFFB8962E), shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: RefreshIndicator(onRefresh: _load, child: _buildBody(context)),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Both stay a ListView (not a Center) so RefreshIndicator's pull
    // gesture still has a scrollable to attach to.
    if (_error != null && _counselors.isEmpty) {
      return ListView(
        children: [Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))],
      );
    }

    if (_counselors.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              _filters.isNotEmpty
                  ? l10n.nikahNoCounselorsFilterMessage
                  : l10n.nikahNoCounselorsAvailableMessage,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Owner (20 Dec 2026): the person first, then package + payment.
        if (widget.pendingPackage == null && kInAppPayments) ...[
          Text(l10n.nikahCounselorFirstStepsMessage, style: TextStyle(color: Colors.grey.shade800, fontWeight: FontWeight.w600, height: 1.5)),
          const SizedBox(height: 8),
        ],
        Text(
          l10n.nikahCounselorIntroMessage,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
        const SizedBox(height: 16),
        for (final counselor in _counselors)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      AuthedAvatar(
                        url: counselor.avatar,
                        radius: 28,
                        backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                        fallback: const Icon(Icons.person),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(counselor.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            if (counselor.isCustomerService)
                              Container(
                                margin: const EdgeInsets.only(top: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: Colors.teal.shade600, borderRadius: BorderRadius.circular(20)),
                                child: Text('🎧 ${l10n.nikahCustomerServiceTag}', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
                              )
                            else
                              Text('${_tierBadges[counselor.tier] ?? '🥉'} ${_tierLabels(l10n)[counselor.tier] ?? l10n.nikahTierNikahCounselor}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                            if ((counselor.city ?? '').isNotEmpty || (counselor.gender ?? '').isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                [
                                  if ((counselor.city ?? '').isNotEmpty) '📍 ${counselor.city}',
                                  if (counselor.gender == 'female') '♀ ${l10n.genderFemale}' else if (counselor.gender == 'male') '♂ ${l10n.genderMale}',
                                ].join('   '),
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if ((counselor.bio ?? '').isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(counselor.bio!, style: const TextStyle(fontSize: 13)),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _hiring ? null : () => _hire(counselor),
                    child: Text(l10n.nikahChooseCounselorButton(counselor.name)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CounselorFilterSheet extends StatefulWidget {
  final Map<String, String> initial;
  const _CounselorFilterSheet({required this.initial});

  @override
  State<_CounselorFilterSheet> createState() => _CounselorFilterSheetState();
}

class _CounselorFilterSheetState extends State<_CounselorFilterSheet> {
  late final _cityController = TextEditingController(text: widget.initial['city']);
  String? _gender;

  @override
  void initState() {
    super.initState();
    _gender = widget.initial['gender'];
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  void _apply() {
    final filters = <String, String>{
      if (_cityController.text.trim().isNotEmpty) 'city': _cityController.text.trim(),
      if (_gender != null) 'gender': _gender!,
    };
    Navigator.of(context).pop(filters);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.nikahFilterCounselorsTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _cityController,
            decoration: InputDecoration(labelText: l10n.cityLabel),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _gender,
            decoration: InputDecoration(labelText: l10n.genderLabel),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.genderAny)),
              DropdownMenuItem(value: 'male', child: Text(l10n.genderMale)),
              DropdownMenuItem(value: 'female', child: Text(l10n.genderFemale)),
            ],
            onChanged: (v) => setState(() => _gender = v),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(<String, String>{}),
                  child: Text(l10n.clearLabel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(onPressed: _apply, child: Text(l10n.applyLabel)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
