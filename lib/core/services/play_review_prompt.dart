import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

// C4 (30 Dec 2026): Google Play's own "Rate this app" box, inside the app.
// Asked only of a member who keeps coming back: the dashboard opened on at
// least [minDays] different days, a week after the first one, and at most
// once every [againAfterDays]. Google itself decides whether the box really
// shows (it has its own quota), so this never nags.
class PlayReviewPrompt {
  static const minDays = 5;
  static const firstAfterDays = 7;
  static const againAfterDays = 90;

  static const _kFirst = 'review_first_seen';
  static const _kDays = 'review_open_days';
  static const _kLastDay = 'review_last_day';
  static const _kAsked = 'review_asked_at';

  // Call when the dashboard opens. Never throws.
  static Future<void> dashboardOpened() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final today = '${now.year}-${now.month}-${now.day}';

      final first = DateTime.tryParse(prefs.getString(_kFirst) ?? '');
      if (first == null) await prefs.setString(_kFirst, now.toIso8601String());

      var days = prefs.getInt(_kDays) ?? 0;
      if (prefs.getString(_kLastDay) != today) {
        days++;
        await prefs.setInt(_kDays, days);
        await prefs.setString(_kLastDay, today);
      }

      final asked = DateTime.tryParse(prefs.getString(_kAsked) ?? '');
      if (!shouldAsk(now: now, firstSeen: first, openDays: days, lastAsked: asked)) return;

      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      await prefs.setString(_kAsked, now.toIso8601String());
      await Future<void>.delayed(const Duration(seconds: 3));
      await review.requestReview();
    } catch (_) {
      // A review box must never break the dashboard.
    }
  }

  @visibleForTesting
  static bool shouldAsk({required DateTime now, DateTime? firstSeen, required int openDays, DateTime? lastAsked}) {
    if (firstSeen == null || openDays < minDays) return false;
    if (now.difference(firstSeen).inDays < firstAfterDays) return false;
    if (lastAsked != null && now.difference(lastAsked).inDays < againAfterDays) return false;
    return true;
  }
}
