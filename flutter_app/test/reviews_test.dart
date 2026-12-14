import 'dart:io';

import 'package:aura_coffee/core/network/api_client.dart';
import 'package:aura_coffee/core/state/aura_providers.dart';
import 'package:aura_coffee/core/widgets/product_reviews.dart';
import 'package:aura_coffee/core/widgets/star_rating.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Behaves like the server: one review per person, newest first, 2 per page.
class FakeApi extends AuraApiClient {
  FakeApi(this.rows);

  final List<Map<String, dynamic>> rows;
  bool offline = false;
  int saves = 0;

  void _check() {
    if (offline) throw Exception('offline');
  }

  @override
  Future<Map<String, dynamic>> fetchDashboardHome() async => {};

  @override
  Future<Map<String, dynamic>> fetchReviewSummary(int product) async {
    _check();
    final stars = {for (int n = 1; n <= 5; n++) '$n': 0};
    for (final r in rows) {
      stars['${r['rating']}'] = stars['${r['rating']}']! + 1;
    }
    final sum = rows.fold<int>(0, (s, r) => s + (r['rating'] as int));
    return {
      'average': rows.isEmpty ? null : sum / rows.length,
      'count': rows.length,
      'stars': stars,
      'mine': rows.where((r) => r['is_mine'] == true).firstOrNull,
    };
  }

  @override
  Future<(List<Map<String, dynamic>>, bool)> fetchReviews(
      int product, int page) async {
    _check();
    final from = (page - 1) * 2;
    return (rows.skip(from).take(2).toList(), rows.length > from + 2);
  }

  @override
  Future<void> saveReview(int product, int rating, String comment) async {
    _check();
    saves++;
    rows.removeWhere((r) => r['is_mine'] == true);
    rows.insert(0, review(99, 'Би', rating, comment, mine: true));
  }

  @override
  Future<void> deleteReview(int id) async {
    _check();
    rows.removeWhere((r) => r['id'] == id);
  }
}

Map<String, dynamic> review(int id, String author, int rating, String comment,
        {bool mine = false, bool verified = false}) =>
    {
      'id': id,
      'author': author,
      'rating': rating,
      'comment': comment,
      'is_mine': mine,
      'verified': verified,
      'created_at': '2026-11-20T10:00:00+08:00',
    };

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final bytes = ByteData.sublistView(File(
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf')
        .readAsBytesSync());
    for (final family in [
      'Roboto',
      'PlayfairDisplay_600',
      'PlayfairDisplay_700',
    ]) {
      await (FontLoader(family)..addFont(Future.value(bytes))).load();
    }
  });

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  var signInTaps = 0;
  Future<ProviderContainer> show(WidgetTester tester, FakeApi api,
      {bool member = true, double width = 600}) async {
    tester.view.physicalSize = Size(width, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    signInTaps = 0;
    final scope = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)]);
    addTearDown(scope.dispose);
    if (member) {
      scope.read(userProfileProvider.notifier).state = {'id': 1};
    }
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductReviews(productId: 1, onSignIn: () => signInTaps++),
          ),
        ),
      ),
    ));
    await settle(tester);
    return scope;
  }

  testWidgets('guests read everything but must sign in to write',
      (tester) async {
    await show(tester, FakeApi([review(1, 'Ану', 5, 'Гоё')]), member: false);
    expect(find.text('5.0'), findsOneWidget);
    expect(find.text('Гоё'), findsOneWidget);
    expect(find.text('Ану'), findsOneWidget);
    expect(find.byType(StarPicker), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Нэвтрэх'));
    expect(signInTaps, 1);
  });

  testWidgets('members read others, page by page', (tester) async {
    await show(
        tester,
        FakeApi([
          review(3, 'Ану', 5, 'Маш гоё', verified: true),
          review(2, 'Бат', 4, 'Дажгүй'),
          review(1, 'Цэцэг', 2, 'Гашуун'),
        ]));
    expect(find.text('3.7'), findsOneWidget);
    expect(find.text('3 сэтгэгдэл'), findsOneWidget);
    expect(find.text('Маш гоё'), findsOneWidget);
    expect(find.text('Захиалж үзсэн'), findsOneWidget);
    expect(find.text('Гашуун'), findsNothing);
    await tester.tap(find.text('Цааш нь үзэх'));
    await settle(tester);
    expect(find.text('Гашуун'), findsOneWidget);
    expect(find.text('Цааш нь үзэх'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('write, edit and delete my review', (tester) async {
    final api = FakeApi([review(1, 'Ану', 5, 'Гоё')]);
    await show(tester, api);

    // Stars are required.
    await tester.tap(find.text('Сэтгэгдэл үлдээх'));
    await settle(tester);
    expect(find.text('Одоор үнэлнэ үү.'), findsOneWidget);
    expect(api.saves, 0);

    await tester.tap(find.byKey(const ValueKey('star-3')));
    await tester.enterText(find.byType(TextField), '  Амттай  ');
    await tester.tap(find.text('Сэтгэгдэл үлдээх'));
    await settle(tester);
    expect(api.saves, 1);
    expect(find.text('Таны сэтгэгдэл'), findsOneWidget);
    expect(find.text('Амттай'), findsOneWidget);
    expect(find.text('4.0'), findsOneWidget);

    await tester.tap(find.text('Засах'));
    await settle(tester);
    expect(find.widgetWithText(TextField, 'Амттай'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('star-5')));
    await settle(tester);
    await tester.tap(find.text('Хадгалах'));
    await settle(tester);
    expect(find.text('5.0'), findsOneWidget);
    expect(find.text('2 сэтгэгдэл'), findsOneWidget);

    await tester.tap(find.text('Устгах'));
    await settle(tester);
    await tester.tap(find.text('Болих'));
    await settle(tester);
    expect(api.rows.length, 2);
    await tester.tap(find.text('Устгах'));
    await settle(tester);
    await tester.tap(find.text('Устгах').last);
    await settle(tester);
    expect(find.text('Таны сэтгэгдэл'), findsNothing);
    expect(find.text('1 сэтгэгдэл'), findsOneWidget);
    expect(find.text('Гоё'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed save keeps what was written', (tester) async {
    final api = FakeApi([]);
    await show(tester, api);
    expect(find.text('Анхны сэтгэгдлийг та үлдээгээрэй.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.enterText(find.byType(TextField), 'Урт сэтгэгдэл');
    api.offline = true;
    await tester.tap(find.text('Сэтгэгдэл үлдээх'));
    await settle(tester);
    expect(find.textContaining('хадгалж чадсангүй'), findsOneWidget);
    expect(find.text('Урт сэтгэгдэл'), findsOneWidget);
    api.offline = false;
    await tester.tap(find.text('Сэтгэгдэл үлдээх'));
    await settle(tester);
    expect(find.text('Таны сэтгэгдэл'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading failures can be retried', (tester) async {
    final api = FakeApi([review(1, 'Ану', 5, 'Гоё')])..offline = true;
    await show(tester, api);
    expect(find.text('Дахин оролдох'), findsOneWidget);
    api.offline = false;
    await tester.tap(find.text('Дахин оролдох'));
    await tester.tap(find.text('Үнэлгээг дахин ачаалах'));
    await settle(tester);
    expect(find.text('Гоё'), findsOneWidget);
    expect(find.text('5.0'), findsOneWidget);
  });

  testWidgets('fits a small phone', (tester) async {
    await show(
        tester,
        FakeApi([
          review(2, 'Маш урт нэртэй хэрэглэгч овогтой хүн', 5, 'Гоё ' * 80,
              verified: true),
        ]),
        width: 360);
    expect(tester.takeException(), isNull);
  });

  test('cards show real stars or say it is new', () {
    expect(ratingLabel({'rating': null, 'review_count': 0}), 'Шинэ');
    expect(ratingLabel({'rating': 4.9}), 'Шинэ');
    expect(ratingLabel({'rating': 4.5, 'review_count': 12}), '4.5 (12)');
  });
}
