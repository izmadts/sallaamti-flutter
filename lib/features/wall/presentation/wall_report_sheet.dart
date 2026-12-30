import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';

// C4 (30 Dec 2026): report a Wall post, dua or comment. The reasons come
// from the server (GET /wall/report-reasons, already in the member's
// language); 3 reports hide the item until the admin looks
// (Admin > Wall > Reports).
// type: 'dua' | 'post' | 'comment'.
Future<void> showWallReportSheet(BuildContext context, {required String type, required int id}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _WallReportSheet(type: type, id: id),
  );
}

class _WallReportSheet extends ConsumerStatefulWidget {
  final String type;
  final int id;
  const _WallReportSheet({required this.type, required this.id});

  @override
  ConsumerState<_WallReportSheet> createState() => _WallReportSheetState();
}

class _WallReportSheetState extends ConsumerState<_WallReportSheet> {
  late final Future<List<(String, String)>> _reasons = ref.read(wallRepositoryProvider).reportReasons();
  final _note = TextEditingController();
  String? _reason;
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    if (_reason == null) {
      setState(() => _error = l10n.wallReportPickReason);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final message = await ref.read(wallRepositoryProvider).report(widget.type, widget.id, reason: _reason!, note: _note.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(
        content: Text(message.isNotEmpty ? message : l10n.wallReportThanks),
        backgroundColor: Colors.green.shade700,
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is ApiException ? e.displayMessage : l10n.wallReportError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.flag_rounded, color: Colors.red.shade600),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.type == 'comment' ? l10n.wallReportCommentTitle : l10n.wallReportTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            Text(l10n.wallReportHint, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
            const SizedBox(height: 12),
            Text(l10n.wallReportWhy, style: const TextStyle(fontWeight: FontWeight.w700)),
            FutureBuilder<List<(String, String)>>(
              future: _reasons,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
                }
                if (snap.hasError || (snap.data ?? []).isEmpty) {
                  final err = snap.error;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(err is ApiException ? err.displayMessage : l10n.wallReportError, style: TextStyle(color: Colors.red.shade700)),
                  );
                }
                return RadioGroup<String>(
                  groupValue: _reason,
                  onChanged: (v) => setState(() {
                    _reason = v;
                    _error = null;
                  }),
                  child: Column(
                    children: [
                      for (final (value, label) in snap.data!)
                        RadioListTile<String>(
                          value: value,
                          title: Text(label),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                );
              },
            ),
            TextField(
              controller: _note,
              maxLength: 500,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(labelText: l10n.wallReportNote, border: const OutlineInputBorder()),
            ),
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10)),
                child: Text('⚠️ $_error', style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.w600)),
              ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.flag_rounded),
              label: Text(l10n.wallReportSend),
            ),
          ],
        ),
      ),
    );
  }
}
