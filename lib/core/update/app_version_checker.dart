import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../features/auth/state/auth_controller.dart';
import '../api/api_client.dart';
import '../router/app_router.dart';

class AppUpdateStatus {
  final bool updateRequired;
  final String? updateUrl;
  // Owner, 1 Jan 2027: "what's new" lines from Admin > Settings, both
  // languages (empty on an older server).
  final List<String> notesUr;
  final List<String> notesEn;
  const AppUpdateStatus({
    required this.updateRequired,
    this.updateUrl,
    this.notesUr = const [],
    this.notesEn = const [],
  });
}

List<String> _lines(dynamic v) => v is List ? v.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList() : const [];

/// One check against the server. Fails open on any error (network down,
/// backend unreachable, endpoint missing on an older backend): the app must
/// never lock every user out just because this one check couldn't complete.
Future<AppUpdateStatus> checkAppVersion(ApiClient client) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final currentBuild = int.tryParse(info.buildNumber) ?? 0;
    final data = await client.get('/meta/app-version', query: {'app': 'member'});

    final minimumBuild = data['minimum_build_number'] as int?;
    return AppUpdateStatus(
      updateRequired: minimumBuild != null && currentBuild > 0 && currentBuild < minimumBuild,
      updateUrl: data['update_url'] as String?,
      notesUr: _lines(data['notes_ur']),
      notesEn: _lines(data['notes_en']),
    );
  } catch (_) {
    return const AppUpdateStatus(updateRequired: false);
  }
}

// Checked once by SplashScreen before it routes anywhere else — a hard
// gate, not a dismissible "new version available" nudge.
final appUpdateProvider = FutureProvider<AppUpdateStatus>((ref) => checkAppVersion(ref.read(apiClientProvider)));

/// Owner, 1 Jan 2027: the minimum build can go up while the app is open.
/// Checks again when the app comes back to the front (at most every 30
/// minutes) and right away when the server answers 426 Upgrade Required.
class AppUpdateWatcher with WidgetsBindingObserver {
  final Ref _ref;
  DateTime _lastCheck = DateTime.now();
  bool _checking = false;

  AppUpdateWatcher(this._ref) {
    WidgetsBinding.instance.addObserver(this);
    ApiClient.onUpdateRequired = () => _check(serverSaid426: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check({bool serverSaid426 = false}) async {
    if (_checking) return;
    if (!serverSaid426 && DateTime.now().difference(_lastCheck) < const Duration(minutes: 30)) return;
    _checking = true;
    _lastCheck = DateTime.now();
    try {
      final status = await checkAppVersion(_ref.read(apiClientProvider));
      // A 426 means the server already decided; the notes are a bonus.
      if (!status.updateRequired && !serverSaid426) return;
      final router = _ref.read(routerProvider);
      if (router.routeInformationProvider.value.uri.path == '/update-required') return;
      router.go('/update-required', extra: AppUpdateStatus(
        updateRequired: true,
        updateUrl: status.updateUrl,
        notesUr: status.notesUr,
        notesEn: status.notesEn,
      ));
    } catch (_) {
      // Fail open.
    } finally {
      _checking = false;
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ApiClient.onUpdateRequired = null;
  }
}

final appUpdateWatcherProvider = Provider<AppUpdateWatcher>((ref) {
  final watcher = AppUpdateWatcher(ref);
  ref.onDispose(watcher.dispose);
  return watcher;
});
