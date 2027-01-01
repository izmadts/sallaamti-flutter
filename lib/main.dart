import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/analytics/meta_app_events.dart';
import 'core/push/push_notification_service.dart';
import 'core/router/app_router.dart';
import 'core/state/locale_controller.dart';
import 'core/theme/module_themes.dart';
import 'core/update/app_version_checker.dart';
import 'core/update/play_in_app_update.dart';
import 'l10n/generated/app_localizations.dart';
import 'shared/widgets/app_bottom_nav.dart';
import 'shared/widgets/child_mode_banner.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  // No FirebaseMessaging.onBackgroundMessage (Play Console ANR, 7 Dec 2026):
  // the handler did nothing, yet registering it made Android start a whole
  // Flutter engine in the background for every push, which on slow phones
  // ran past the broadcast time limit. Every push carries a notification
  // block, so Android shows it by itself; taps are handled on launch.
  runApp(const ProviderScope(child: SallaamtiApp()));
  // Set up after the first frame so the app opens sooner.
  unawaited(initLocalNotifications());
  unawaited(initMetaAppEvents());
}

class SallaamtiApp extends ConsumerWidget {
  const SallaamtiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeControllerProvider);
    // Re-checks the minimum build on resume and on a 426 (1 Jan 2027).
    ref.watch(appUpdateWatcherProvider);

    return MaterialApp.router(
      title: 'Sallaamti',
      scaffoldMessengerKey: appMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.base,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      // A single global bottom nav for the whole authenticated app, rather
      // than each screen wiring up its own — nests happily inside every
      // route's own Scaffold (only the AppBar/body area shrinks; Flutter
      // already excludes the bottom inset from what's passed down to body
      // once an outer Scaffold owns a bottomNavigationBar, so inner screens'
      // own SafeAreas don't double-pad). AppBottomNav hides itself (renders
      // SizedBox.shrink) before login — that decision lives inside the
      // widget, reactive via ref.watch, NOT here: this builder's own shape
      // must stay fixed across rebuilds (see the Overlay note below), so it
      // always includes AppBottomNav unconditionally and lets it decide.
      //
      // This Scaffold's bottomNavigationBar slot is a SIBLING of `child`
      // (and therefore of GoRouter's own Navigator/Overlay) in the widget
      // tree, not a descendant — so anything placed there that needs an
      // Overlay (NavigationBar's destinations wrap themselves in Tooltip,
      // which requires one) or a Navigator (showModalBottomSheet) finds
      // neither by walking ancestors from its own context. The Overlay
      // below supplies that missing ancestor for real; AppBottomNav itself
      // sidesteps the Navigator/GoRouter gap by using the router instance
      // directly (ref.read(routerProvider)) and rootNavigatorKey's context
      // rather than context.go()/push() or its own context — see that
      // file's comments for the full story.
      builder: (context, child) {
        return Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => Scaffold(
                body: child,
                // The son/daughter "switch back" banner rides on top of the nav.
                bottomNavigationBar: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [ChildModeBanner(), AppBottomNav()],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
