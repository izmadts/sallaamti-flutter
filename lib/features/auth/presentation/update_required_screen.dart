import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/update/play_in_app_update.dart';

// Reached from SplashScreen, or from AppUpdateWatcher (resume / a 426),
// when the installed build is below the admin-set minimum. No back button
// and no way into the rest of the app: an outdated build may have a real,
// already-known bug.
//
// Owner, 1 Jan 2027 redesign: emerald, gold and cream; the logo with a soft
// glow; Urdu and English always shown together (whatever the app language),
// so nobody is confused by a screen in the "wrong" language; the "what's
// new" lines come from Admin > Settings.
class UpdateRequiredScreen extends StatefulWidget {
  final String? updateUrl;
  final List<String> notesUr;
  final List<String> notesEn;
  const UpdateRequiredScreen({super.key, this.updateUrl, this.notesUr = const [], this.notesEn = const []});

  @override
  State<UpdateRequiredScreen> createState() => _UpdateRequiredScreenState();
}

class _UpdateRequiredScreenState extends State<UpdateRequiredScreen> with SingleTickerProviderStateMixin {
  static const _emerald = Color(0xFF022C22);
  static const _emeraldLight = Color(0xFF065F46);
  static const _gold = Color(0xFFD4AF37);
  static const _cream = Color(0xFFFDF8EC);
  static const _playUrl = 'https://play.google.com/store/apps/details?id=com.sallaamti.app';

  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat(reverse: true);
  bool _opening = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _openStore() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      // Play's own full-screen update first (installs without leaving the
      // app); the store page only when that isn't possible.
      if (await PlayInAppUpdate.startImmediate()) return;
      final url = (widget.updateUrl ?? '').trim().isEmpty ? _playUrl : widget.updateUrl!;
      final uri = Uri.tryParse(url);
      final opened = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('پلے اسٹور نہیں کھل سکا۔ پلے اسٹور میں "Sallaamti" تلاش کریں۔\nCould not open Play Store. Search "Sallaamti" on Play Store.'),
        ));
      }
    } catch (_) {
      // Stay on this screen; the button can be tapped again.
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notesUr = widget.notesUr;
    final notesEn = widget.notesEn;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: _emerald,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_emeraldLight, _emerald],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    children: [
                      AnimatedBuilder(
                        animation: _pulse,
                        builder: (context, child) => Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: _cream,
                            shape: BoxShape.circle,
                            border: Border.all(color: _gold, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: _gold.withValues(alpha: 0.25 + 0.35 * _pulse.value),
                                blurRadius: 18 + 18 * _pulse.value,
                                spreadRadius: 2 + 4 * _pulse.value,
                              ),
                            ],
                          ),
                          child: child,
                        ),
                        child: ClipOval(child: Image.asset('assets/icon.png', width: 84, height: 84)),
                      ),
                      const SizedBox(height: 26),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: _cream,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: _gold.withValues(alpha: 0.7), width: 1.5),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 8))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Urdu first, right to left.
                            Directionality(
                              textDirection: TextDirection.rtl,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'سلامتی ایپ کا نیا ورژن آ گیا ہے',
                                    style: TextStyle(color: _emerald, fontSize: 22, fontWeight: FontWeight.w800, height: 1.6),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'آگے استعمال کرنے کے لیے ایپ اپڈیٹ کریں۔ صرف ایک منٹ لگے گا۔',
                                    style: TextStyle(color: Colors.brown.shade700, fontSize: 15, height: 1.7),
                                  ),
                                  if (notesUr.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    const Text('نیا کیا ہے:', style: TextStyle(color: _emerald, fontWeight: FontWeight.w700, fontSize: 15)),
                                    ...notesUr.map((n) => _note(n, fontSize: 15)),
                                  ],
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Row(
                                children: [
                                  Expanded(child: Divider(color: _gold.withValues(alpha: 0.6))),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 10),
                                    child: Text('✦', style: TextStyle(color: _gold, fontSize: 16)),
                                  ),
                                  Expanded(child: Divider(color: _gold.withValues(alpha: 0.6))),
                                ],
                              ),
                            ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'A new version of Sallaamti is here',
                                    style: TextStyle(color: _emerald, fontSize: 19, fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Please update the app to keep using it. It only takes a minute.',
                                    style: TextStyle(color: Colors.brown.shade700, fontSize: 14, height: 1.4),
                                  ),
                                  if (notesEn.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    const Text("What's new:", style: TextStyle(color: _emerald, fontWeight: FontWeight.w700, fontSize: 14)),
                                    ...notesEn.map((n) => _note(n, fontSize: 13.5)),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _opening ? null : _openStore,
                          icon: _opening
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _emerald))
                              : const Icon(Icons.system_update_alt),
                          label: const Text('اپڈیٹ کریں  ·  Update now', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _gold,
                            foregroundColor: _emerald,
                            disabledBackgroundColor: _gold.withValues(alpha: 0.6),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            elevation: 6,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _note(String text, {required double fontSize}) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.check_circle, size: 16, color: Colors.green.shade700),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(fontSize: fontSize, color: Colors.brown.shade800, height: 1.5))),
          ],
        ),
      );
}
