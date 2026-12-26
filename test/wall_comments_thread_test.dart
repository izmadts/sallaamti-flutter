import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/core/api/api_client.dart';
import 'package:sallaamti_app/features/wall/data/wall_repository.dart';
import 'package:sallaamti_app/features/wall/presentation/wall_comments_thread.dart';
import 'package:sallaamti_app/l10n/generated/app_localizations.dart';

class _FakeRepo extends WallRepository {
  _FakeRepo() : super(ApiClient());
  final edits = <String>[];

  @override
  Future<List<WallComment>> comments(String type, int id) async => [
        WallComment.fromJson({'id': 1, 'author': {'id': 9, 'name': 'Me'}, 'body': 'My first words', 'created_at': '2026-12-26T09:00:00Z', 'can_edit': true}),
        WallComment.fromJson({'id': 2, 'author': {'id': 10, 'name': 'Other'}, 'body': 'Not mine', 'created_at': '2026-12-26T09:05:00Z'}),
      ];

  @override
  Future<WallComment> updateComment(int commentId, String body) async {
    edits.add(body);
    return WallComment.fromJson({'id': commentId, 'author': {'id': 9, 'name': 'Me'}, 'body': body, 'created_at': '2026-12-26T09:00:00Z', 'can_edit': true, 'is_edited': true});
  }
}

void main() {
  testWidgets('only my comment can be edited, and shows (edited) after', (tester) async {
    final repo = _FakeRepo();
    final item = WallItem.fromJson({'type': 'dua', 'id': 4, 'body': 'x', 'tags': [], 'reaction_counts': {}, 'comments_count': 2, 'created_at': '2026-12-26T08:00:00Z'});

    await tester.pumpWidget(ProviderScope(
      overrides: [wallRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        locale: const Locale('ur'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: WallCommentsThread(item: item)),
      ),
    ));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('ur'));
    // Edit and Delete only on my own comment.
    expect(find.text(l10n.editButton), findsOneWidget);
    expect(find.text(l10n.deleteButton), findsOneWidget);
    expect(find.text(l10n.wallEditedLabel), findsNothing);

    await tester.tap(find.text(l10n.editButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'My first words'), 'Fixed words');
    await tester.tap(find.text(l10n.saveChangesButton));
    await tester.pumpAndSettle();

    expect(repo.edits, ['Fixed words']);
    expect(find.text('Fixed words'), findsOneWidget);
    expect(find.text(l10n.wallEditedLabel), findsOneWidget);
  });
}
