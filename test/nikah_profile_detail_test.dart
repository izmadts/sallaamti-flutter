import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/core/api/api_client.dart';
import 'package:sallaamti_app/features/nikah/data/nikah_repository.dart';
import 'package:sallaamti_app/features/nikah/domain/nikah_card.dart';
import 'package:sallaamti_app/features/nikah/presentation/nikah_profile_detail_screen.dart';
import 'package:sallaamti_app/features/nikah/state/nikah_controller.dart';
import 'package:sallaamti_app/l10n/generated/app_localizations.dart';

class _FakeRepo extends NikahRepository {
  _FakeRepo() : super(ApiClient());

  @override
  Future<NikahProfileDetail> viewProfile(int id) async => NikahProfileDetail(
        profile: NikahCard.fromJson({
          'id': id,
          'age': 27,
          'height': '5.9',
          'marital_status': 'never_married',
          'sect': 'Sunni',
          'city': 'Lahore',
          'state': 'Punjab',
          'country': 'Pakistan',
          'trust_badges': {'verified': true},
          'match_percentage': 70,
          'smokes': 'no',
          'caste': 'Arain',
          'has_children': false,
          'living_situation': 'with_mother',
          'prayer_frequency': 'always',
          'diet': 'halal_only',
          'about': 'About text',
        }),
        matchPercentage: 70,
        interestStatus: 'pending',
        isMineSent: false,
        isSaved: false,
        interestId: 9,
        shareText: 'Share text',
      );
}

void main() {
  for (final locale in const [Locale('en'), Locale('ur')]) {
    testWidgets('received pending interest profile renders ($locale)', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;

      await tester.pumpWidget(ProviderScope(
        overrides: [nikahRepositoryProvider.overrideWithValue(_FakeRepo())],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const NikahProfileDetailScreen(profileId: 5),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      FlutterError.onError = old;
      for (final e in errors) {
        // ignore: avoid_print
        print('ERROR: ${e.exceptionAsString()}\n${e.stack.toString().split('\n').take(12).join('\n')}');
      }
      expect(errors, isEmpty);
    });
  }
}
