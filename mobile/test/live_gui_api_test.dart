import 'package:ghorb/src/app/neighborhood_map.dart';
import 'package:ghorb/src/app/tabs/map_screen.dart';
import 'package:ghorb/src/app/tabs/account_screen.dart';
import 'package:ghorb/src/app/tabs/community_screen.dart';
import 'package:ghorb/src/storage/app_storage.dart';
import 'package:ghorb/src/core/session.dart' show Json;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/app/auth_api.dart';
import 'package:ghorb/src/app/tabs/explore_screen.dart';
import 'package:ghorb/src/app/tabs/home_screen.dart';
import 'package:ghorb/src/components/technician_card.dart';
import 'package:http/http.dart' as http;

import 'map_tiles.dart';
import 'session_test.dart' show Store, client, pair;

http.Response ok(Json data) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), 200);

void main() {
  final providerA = {
    'id': '26',
    'kind': 'provider',
    'name': 'فني أ تجريبي',
    'description': 'وصف أ',
    'category': 'صنايعية وفنيين',
    'categoryId': '5',
    'neighborhood': 'المعادي',
    'rating': '4.50',
    'reviews': '7',
    'fee': '50.50',
    'availability': 'available',
    'status': 'approved',
    'lat': 30.01,
    'lon': 31.01,
    'saved': 0,
    'distance': 120.4,
  };
  final providerB = {
    'id': '27',
    'kind': 'provider',
    'name': 'فني ب تجريبي',
    'description': 'وصف ب',
    'category': 'صنايعية وفنيين',
    'categoryId': '5',
    'neighborhood': 'المعادي',
    'rating': '3.50',
    'reviews': '2',
    'fee': '75.25',
    'availability': 'offline',
    'status': 'approved',
    'lat': 30.02,
    'lon': 31.02,
    'saved': 0,
    'distance': 300,
  };
  final place = {
    'id': '3',
    'kind': 'place',
    'name': 'مكان تجريبي',
    'description': 'وصف مكان',
    'category': 'مطاعم وكافيهات',
    'categoryId': '1',
    'neighborhood': 'المعادي',
    'rating': '4.0',
    'reviews': '3',
    'fee': null,
    'availability': null,
    'status': 'verified',
    'lat': 30.03,
    'lon': 31.03,
    'saved': 0,
    'distance': 200,
    'hours': 'يومياً',
  };

  Future<void> pumpLive(
    WidgetTester tester,
    Widget child, {
    void Function(http.Request request)? onWrite,
    void Function(Uri uri)? onRead,
  }) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final paths = <String>[];
    final writes = <http.Request>[];
    final session = client(Store(), (r) async {
      paths.add(r.url.path);
      if (r.method != 'GET') {
        writes.add(r);
        if (onWrite != null) onWrite(r);
        return ok({'saved': true});
      }
      onRead?.call(r.url);
      final path = r.url.path;
      if (path == '/api/v1/me') {
        return ok({
          'id': '1',
          'fullName': 'تجربة أحمد',
          'phone': 'test',
          'governorate': 'القاهرة',
          'governorateId': '1',
          'role': 'user',
        });
      }
      if (path == '/community/posts') return ok({'posts': []});
      if (path == '/api/v1/directory/centers') {
        return ok({
          'items': [
            {'id': '1', 'name': 'القاهرة', 'lat': 30, 'lon': 31},
            for (var i = 2; i < 27; i++)
              {'id': '$i', 'name': 'اختبار $i', 'lat': 30, 'lon': 31},
            {'id': '901', 'name': 'أسوان', 'lat': 24, 'lon': 33},
          ],
        });
      }
      if (path == '/api/v1/directory/categories') {
        return ok({
          'items': [
            {'id': '5', 'name': 'صنايعية وفنيين', 'kind': 'provider_service'},
            {'id': '1', 'name': 'مطاعم وكافيهات', 'kind': 'local_place'},
          ],
        });
      }
      if (path == '/api/v1/governorates/1/neighborhoods') {
        return ok({
          'items': [
            {'id': '1', 'name': 'المعادي'},
          ],
        });
      }
      if (path == '/api/v1/directory/items/provider/26') {
        return ok({
          ...providerA,
          'services': [
            {'id': '1', 'name': 'خدمة أ', 'price': '20.01'},
          ],
        });
      }
      if (path == '/api/v1/directory/items/provider/27') {
        return ok({
          ...providerB,
          'services': [
            {'id': '2', 'name': 'خدمة ب', 'price': '75.25'},
          ],
        });
      }
      if (path == '/api/v1/directory/items/place/3') return ok(place);
      if (path == '/api/v1/booking/providers/26/reviews' ||
          path == '/api/v1/booking/providers/27/reviews') {
        return ok({'items': []});
      }
      if (path == '/api/v1/directory') {
        final q = r.url.queryParameters;
        if (q['categoryId'] == '5') {
          return ok({
            'items': [providerA, providerB],
            'next': null,
          });
        }
        if (q['categoryId'] == '1') {
          return ok({
            'items': [place],
            'next': null,
          });
        }
        return ok({
          'items': [providerA, providerB, place],
          'next': null,
        });
      }
      return ok({'items': []});
    });
    await session.restore();
    await session.login(pair('A'), session.generation);
    final storage = AppStorage(live: true);
    addTearDown(storage.dispose);
    await tester.pumpWidget(
      AppStorageScope(
        storage: storage,
        child: SessionScope(
          session: session,
          child: MaterialApp(
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'two distinct provider IDs open their own details and saved uses exact place ID',
    (tester) async {
      final writes = <http.Request>[];
      await pumpLive(
        tester,
        const ExploreScreen(initialCategoryId: '5'),
        onWrite: writes.add,
      );
      expect(find.text('فني أ تجريبي'), findsOneWidget);
      expect(find.text('فني ب تجريبي'), findsOneWidget);
      expect(find.text('50.50 ج.م'), findsOneWidget);
      expect(find.text('75.25 ج.م'), findsOneWidget);
      expect(find.text('عمل منجز'), findsNothing);

      Future<void> openCard(String name) async {
        final card = find.ancestor(
          of: find.text(name),
          matching: find.byType(TechnicianCard),
        );
        final button = find.descendant(
          of: card,
          matching: find.byType(FilledButton),
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await openCard('فني أ تجريبي');
      expect(find.text('وصف أ'), findsOneWidget);
      expect(find.text('خدمة أ'), findsOneWidget);
      expect(find.text('20.01 ج.م'), findsWidgets);
      expect(find.text('خدمة ب'), findsNothing);

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      await openCard('فني ب تجريبي');
      expect(find.text('وصف ب'), findsOneWidget);
      expect(find.text('خدمة ب'), findsOneWidget);
      expect(find.text('75.25 ج.م'), findsWidgets);
      expect(find.text('خدمة أ'), findsNothing);
      expect(find.text('50.50 ج.م'), findsNothing);

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('الكل'));
      await tester.drag(find.byType(ChoiceChip).first, const Offset(300, 0));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('مطاعم وكافيهات'));
      await tester.tap(find.text('مطاعم وكافيهات'));
      await tester.pumpAndSettle();
      expect(find.text('مكان تجريبي'), findsOneWidget);
      await tester.ensureVisible(
        find.byIcon(Icons.bookmark_border_rounded).first,
      );
      await tester.tap(find.byIcon(Icons.bookmark_border_rounded).first);
      await tester.pumpAndSettle();
      expect(writes.single.url.path, '/api/v1/directory/saved/place/3');
      expect(jsonDecode(writes.single.body)['saved'], true);
      expect(tester.takeException(), isNull);
    },
    skip: !AuthApi.enabled,
  );

  testWidgets(
    'Home header uses live profile and category shortcut sends exact category ID',
    (tester) async {
      String? category;
      await pumpLive(
        tester,
        HomeScreen(
          onSwitchTab: (_) {},
          onOpenExploreCategory: (id) => category = id,
        ),
      );
      expect(find.textContaining('أهلاً بك يا تجربة'), findsOneWidget);
      expect(find.text('صنايعية وفنيين'), findsOneWidget);
      expect(find.text('50.50 ج.م'), findsOneWidget);
      expect(find.text('(7 تقييم)'), findsOneWidget);
      await tester.ensureVisible(find.text('صنايعية وفنيين'));
      await tester.tap(find.text('صنايعية وفنيين'));
      await tester.pumpAndSettle();
      expect(category, '5');
      expect(tester.takeException(), isNull);
    },
    skip: !AuthApi.enabled,
  );

  testWidgets('compact RTL map opens the selected provider from a cluster', (
    tester,
  ) async {
    final reads = <Uri>[];
    await pumpLive(
      tester,
      const MapScreen(tileFactory: FakeTiles.new),
      onRead: reads.add,
    );
    final cluster = find.byKey(const ValueKey('cluster-provider-26'));
    expect(find.byKey(const ValueKey('place-3')), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    await tester.ensureVisible(cluster);
    await tester.pumpAndSettle();
    await tester.tap(cluster);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('provider-26')), findsOneWidget);
    final selected = find.byKey(const ValueKey('provider-27'));
    await tester.ensureVisible(selected);
    await tester.pumpAndSettle();
    await tester.tap(selected);
    await tester.pumpAndSettle();
    expect(
      reads.map((uri) => uri.path),
      contains('/api/v1/directory/items/provider/27'),
    );
    expect(find.text('وصف ب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: !AuthApi.enabled);
  testWidgets('map uses the selected governorate and reloads from its filter', (
    tester,
  ) async {
    final reads = <Uri>[];
    await pumpLive(
      tester,
      const MapScreen(governorate: '901', tileFactory: FakeTiles.new),
      onRead: reads.add,
    );
    final panel = find.byType(MarkerMap);
    expect(tester.widget<MarkerMap>(panel).lat, 24);
    expect(tester.widget<MarkerMap>(panel).lon, 33);
    expect(reads.last.queryParameters['governorateId'], '901');
    await tester.tap(find.text('البحث والتصفية'));
    await tester.pumpAndSettle();
    final dropdown = find.descendant(
      of: find.byKey(const ValueKey(('المحافظة', '901'))),
      matching: find.byType(DropdownButton<String>),
    );
    tester.widget<DropdownButton<String>>(dropdown).onChanged!('1');
    await tester.pumpAndSettle();
    final query = reads.last.queryParameters;
    expect(query['governorateId'], '1');
    expect(query['lat'], '30');
    expect(query['lon'], '31');
    expect(query['radius'], '5000');
    expect(tester.widget<MarkerMap>(panel).lat, 30);
    expect(tester.widget<MarkerMap>(panel).lon, 31);
    expect(find.byKey(const ValueKey('cluster-provider-26')), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: !AuthApi.enabled);

  testWidgets('community uses selected local feed at compact RTL scale', (
    tester,
  ) async {
    await pumpLive(tester, CommunityScreen(onProfileTap: () {}));
    expect(find.text('اطرح سؤالاً'), findsOneWidget);
    expect(find.text('1,240 متواجد'), findsNothing);
    expect(tester.takeException(), isNull);
  }, skip: !AuthApi.enabled);
  testWidgets('live account offers bookings without demo ticket numbers', (
    tester,
  ) async {
    await pumpLive(tester, const AccountScreen());
    expect(find.text('تجربة أحمد'), findsOneWidget);
    expect(find.byKey(const Key('bookings')), findsOneWidget);
    expect(find.textContaining('9284'), findsNothing);
    expect(tester.takeException(), isNull);
  }, skip: !AuthApi.enabled);

  testWidgets(
    'compact RTL Home scrolls 27 live choices and sends the last database ID',
    (tester) async {
      final reads = <Uri>[];
      await pumpLive(
        tester,
        HomeScreen(onSwitchTab: (_) {}, onOpenExploreCategory: (_) {}),
        onRead: reads.add,
      );
      await tester.tap(find.text('القاهرة').first);
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsNWidgets(27));
      final last = find.text('أسوان');
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(reads.last.queryParameters['governorateId'], '901');
      expect(find.text('أسوان'), findsWidgets);
      expect(find.textContaining('كل الأحياء'), findsNothing);
      expect(tester.takeException(), isNull);
    },
    skip: !AuthApi.enabled,
  );

  testWidgets('Home live search sends q parameter and keeps TextField mounted', (
    tester,
  ) async {
    final reads = <Uri>[];
    await pumpLive(
      tester,
      HomeScreen(onSwitchTab: (_) {}, onOpenExploreCategory: (_) {}),
      onRead: reads.add,
    );
    await tester.enterText(find.byType(TextField), 'شاركس');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(reads.any((u) => u.queryParameters['q'] == 'شاركس'), isTrue);
    expect(find.text('نتائج البحث عن "شاركس"'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: !AuthApi.enabled);
}
