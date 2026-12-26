import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/features/wall/data/wall_repository.dart';
import 'package:sallaamti_app/features/wall/presentation/wall_item_card.dart';
import 'package:sallaamti_app/l10n/generated/app_localizations.dart';

WallItem _longPost() => WallItem.fromJson({
      'type': 'post',
      'id': 3,
      'author': {'name': 'Sallaamti Team'},
      'title': 'Ramadan plan',
      'body': List.generate(30, (i) => 'Line $i of a long post about #Ramadan and https://sallaamti.com/blog/ramadan-plan').join(' '),
      'tags': ['Announcement'],
      'reaction_counts': {'like': 4, 'love': 2},
      'my_reaction': null,
      'comments_count': 5,
      'latest_comments': [
        {'id': 1, 'author': {'id': 9, 'name': 'Ali', 'level': 4}, 'body': 'JazakAllah', 'created_at': '2026-12-26T09:00:00Z', 'is_edited': true},
        {'id': 2, 'author': {'id': 10, 'name': 'Sara'}, 'body': 'Ameen', 'created_at': '2026-12-26T09:30:00Z'},
      ],
      'views_count': 1200,
      'is_saved': false,
      'created_at': '2026-12-26T08:00:00Z',
      'share_url': 'https://sallaamti.com/wall/post/3',
    });

void main() {
  for (final locale in const [Locale('en'), Locale('ur')]) {
    testWidgets('a long post card renders and expands ($locale)', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;

      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SingleChildScrollView(child: WallItemCard(item: _longPost()))),
        ),
      ));
      await tester.pump();

      final l10n = await AppLocalizations.delegate.load(locale);
      expect(find.text(l10n.wallReadMore), findsOneWidget);
      expect(find.text(l10n.wallViewAllComments(5)), findsOneWidget);
      expect(find.text(l10n.wallTeamBadge), findsOneWidget);
      expect(find.text(l10n.wallCommentsCountLabel(5)), findsOneWidget);
      expect(find.text('1.2K'), findsOneWidget);

      await tester.tap(find.text(l10n.wallReadMore));
      await tester.pump();
      expect(find.text(l10n.wallShowLess), findsOneWidget);

      FlutterError.onError = old;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      expect(errors, isEmpty, reason: errors.map((e) => e.exceptionAsString()).join('\n'));
    });
  }
}
