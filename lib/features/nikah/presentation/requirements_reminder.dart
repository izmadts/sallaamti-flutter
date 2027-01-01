import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../domain/nikah_profile.dart';
import 'wizard/wizard_nav.dart';

/// Owner, 1 Jan 2027: only members who meet your requirements can send you
/// interest, so empty requirements mean anyone can. A friendly card (at
/// most once every 3 days, "Later" hides it) asks the member to fill the
/// partner requirements that are still empty. "Any" counts as filled.
class RequirementsReminder extends StatefulWidget {
  final NikahProfile profile;
  const RequirementsReminder({super.key, required this.profile});

  static const _prefsKey = 'nikah_requirements_reminder_at';
  static const _every = Duration(days: 3);

  /// Which requirements are still empty: 'marital', 'age', 'education'.
  static List<String> missing(NikahProfile p) => [
        if (!p.prefMaritalStatusAny && p.prefMaritalStatusList.isEmpty) 'marital',
        if (p.prefMinAge == null || p.prefMaxAge == null) 'age',
        if ((p.prefEducation ?? '').trim().isEmpty) 'education',
      ];

  @override
  State<RequirementsReminder> createState() => _RequirementsReminderState();
}

class _RequirementsReminderState extends State<RequirementsReminder> {
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (RequirementsReminder.missing(widget.profile).isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getInt(RequirementsReminder._prefsKey) ?? 0;
      final due = DateTime.now().millisecondsSinceEpoch - last > RequirementsReminder._every.inMilliseconds;
      if (due && mounted) setState(() => _show = true);
    } catch (_) {
      // No reminder is better than a crash.
    }
  }

  Future<void> _later() async {
    setState(() => _show = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(RequirementsReminder._prefsKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final missing = RequirementsReminder.missing(widget.profile);
    if (!_show || missing.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final names = {
      'marital': l10n.nikahPreferredMaritalStatusLabel,
      'age': l10n.nikahReqAgeRange,
      'education': l10n.nikahPreferredEducationLabel,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Colors.amber.shade100, Colors.amber.shade200]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade400),
        boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.2), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('📝', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(l10n.nikahReqReminderTitle,
                    style: TextStyle(fontWeight: FontWeight.w800, color: Colors.brown.shade800)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('${l10n.nikahReqReminderNotSet}: ${missing.map((k) => names[k]).join('، ')}',
              style: TextStyle(color: Colors.brown.shade700, fontSize: 13)),
          const SizedBox(height: 2),
          Text(l10n.nikahReqReminderAnyHint, style: TextStyle(color: Colors.brown.shade600, fontSize: 12)),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.amber.shade800),
                onPressed: () {
                  _later();
                  editWizardStep(context, 4);
                },
                icon: const Icon(Icons.edit_note, size: 18),
                label: Text(l10n.nikahReqReminderFillNow),
              ),
              const SizedBox(width: 8),
              TextButton(onPressed: _later, child: Text(l10n.nikahReqReminderLater)),
            ],
          ),
        ],
      ),
    );
  }
}
