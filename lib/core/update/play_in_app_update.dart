import 'dart:io';

import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';

/// Set on MaterialApp.router (main.dart), so the "update downloaded" bar
/// can be shown from anywhere.
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Google Play In-App Updates (owner, 13 Dec 2026): the new version is
/// downloaded inside the app instead of waiting for Play's own auto-update.
///
/// - [offerFlexible]: once per launch, after the app has opened. Play asks
///   the member, downloads in the background while they keep using the app,
///   then a bar offers "Install" (the app restarts on the new version).
/// - [startImmediate]: the full-screen Play update, used by the "update
///   required" screen when the installed build is below the admin minimum.
///
/// Works only on an install from Google Play; on a debug/adb install (or any
/// error) these quietly do nothing.
class PlayInAppUpdate {
  PlayInAppUpdate._();

  static bool _offered = false;

  static Future<AppUpdateInfo?> _check() async {
    if (!Platform.isAndroid) return null;
    try {
      return await InAppUpdate.checkForUpdate();
    } catch (_) {
      return null;
    }
  }

  /// True when Play's update screen was shown and the member accepted.
  static Future<bool> startImmediate() async {
    final info = await _check();
    if (info == null || !info.immediateUpdateAllowed) return false;
    final available = info.updateAvailability == UpdateAvailability.updateAvailable ||
        info.updateAvailability == UpdateAvailability.developerTriggeredUpdateInProgress;
    if (!available) return false;
    try {
      return await InAppUpdate.performImmediateUpdate() == AppUpdateResult.success;
    } catch (_) {
      return false;
    }
  }

  static Future<void> offerFlexible({required String readyMessage, required String installLabel}) async {
    if (_offered) return;
    _offered = true;

    final info = await _check();
    if (info == null) return;

    // Downloaded on an earlier launch but not installed yet.
    if (info.installStatus == InstallStatus.downloaded) {
      _showInstallBar(readyMessage, installLabel);
      return;
    }
    if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.flexibleUpdateAllowed) return;

    try {
      // Completes once the download has finished.
      if (await InAppUpdate.startFlexibleUpdate() == AppUpdateResult.success) {
        _showInstallBar(readyMessage, installLabel);
      }
    } catch (_) {}
  }

  static void _showInstallBar(String readyMessage, String installLabel) {
    appMessengerKey.currentState?.showSnackBar(
      SnackBar(
        duration: const Duration(days: 1),
        content: Text(readyMessage),
        action: SnackBarAction(
          label: installLabel,
          onPressed: () => InAppUpdate.completeFlexibleUpdate().catchError((_) {}),
        ),
      ),
    );
  }
}
