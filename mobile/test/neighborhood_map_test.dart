import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/auth_api.dart';
import 'package:ghorb/src/app/neighborhood_map.dart';
import 'package:ghorb/src/app/tabs/map_screen.dart';
import 'package:ghorb/src/components/map_preview_card.dart';
import 'package:ghorb/src/core/session.dart' show Json;
import 'package:ghorb/src/storage/app_storage.dart';
import 'package:latlong2/latlong.dart';

import 'map_tiles.dart';

Json place(int id, {Object? lat = 30, Object? lon = 31}) => {
  'kind': 'place',
  'id': '$id',
  'name': 'مكان $id',
  'category': 'مطعم',
  'lat': lat,
  'lon': lon,
};

Future<void> panel(
  WidgetTester tester,
  List<Json> rows, {
  double lat = 30,
  double lon = 31,
  double radius = 5000,
  ValueChanged<Json>? select,
  MapTileFactory tiles = FakeTiles.new,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: SizedBox(
            width: 288,
            height: 290,
            child: MarkerMap(
              rows,
              lat,
              lon,
              radius,
              select ?? (_) {},
              tileFactory: tiles,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

MapCamera camera(WidgetTester tester) =>
    MapCamera.of(tester.element(find.byType(MarkerLayer)));

void main() {
  testWidgets(
    'ten colocated places stay on their true point and each opens in compact RTL',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final rows = List.generate(10, (i) => place(i + 1));
      final opened = <Json>[];
      await panel(tester, rows, select: opened.add);
      expect(tester.getSize(find.byType(MarkerMap)).height, 290);
      final group = find.byKey(const ValueKey('cluster-place-1'));
      expect(
        tester.getCenter(group),
        tester.getCenter(find.byType(FlutterMap)),
      );
      expect(find.text('10'), findsOneWidget);
      for (final row in rows) {
        await tester.tap(group);
        await tester.pumpAndSettle();
        expect(find.byType(SimpleDialogOption), findsNWidgets(10));
        final choice = find.byKey(ValueKey("place-${row['id']}"));
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        await tester.tap(choice);
        await tester.pumpAndSettle();
        expect(opened.last, same(row));
      }
      expect(opened, rows);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'pan, filtered rows, radius and governorate update the viewport and pins',
    (tester) async {
      await panel(tester, [place(1), place(2, lat: 30.003)]);
      final initial = camera(tester);
      expect(initial.center, const LatLng(30, 31));
      expect(find.byKey(const ValueKey('cluster-place-1')), findsOneWidget);
      await tester.drag(find.byType(FlutterMap), const Offset(48, 0));
      await tester.pumpAndSettle();
      expect(camera(tester).center, isNot(initial.center));
      await panel(tester, [place(2, lat: 30.003)], radius: 1000);
      expect(camera(tester).zoom, greaterThan(initial.zoom));
      expect(camera(tester).center, initial.center);
      expect(find.byKey(const ValueKey('cluster-place-1')), findsNothing);
      expect(find.byKey(const ValueKey('place-2')), findsOneWidget);
      await panel(tester, [place(3, lat: '24', lon: '33')], lat: 24, lon: 33);
      expect(camera(tester).center, const LatLng(24, 33));
      expect(find.byKey(const ValueKey('place-2')), findsNothing);
      expect(find.byKey(const ValueKey('place-3')), findsOneWidget);
      await panel(tester, [], lat: 24, lon: 33);
      expect(find.byKey(const ValueKey('place-3')), findsNothing);
    },
  );

  testWidgets('bad coordinates never become pins or a made-up center', (
    tester,
  ) async {
    await panel(tester, [
      place(1, lat: null),
      place(2, lon: 'NaN'),
      place(3, lat: 91),
      place(4, lon: -181),
      place(5),
    ]);
    expect(
      tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
      hasLength(2),
    );
    expect(find.byKey(const ValueKey('place-5')), findsOneWidget);
    await panel(tester, [], lat: double.nan);
    expect(find.byType(FlutterMap), findsNothing);
    await panel(tester, [], radius: 0);
    expect(find.textContaining('راجع إحداثيات'), findsOneWidget);
  });

  testWidgets(
    'failed tiles retain interactive coordinates and retry with attribution',
    (tester) async {
      final broken = FakeTiles(fail: true);
      final working = FakeTiles();
      int attempts = 0;
      final opened = <Json>[];
      await panel(
        tester,
        [place(7)],
        select: opened.add,
        tiles: () => attempts++ == 0 ? broken : working,
      );
      expect(broken.requests, greaterThan(0));
      expect(find.byType(TileLayer), findsNothing);
      expect(find.byType(CircleLayer), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('place-7')));
      await tester.pumpAndSettle();
      expect(opened.single['id'], '7');
      await tester.tap(find.textContaining('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(working.requests, greaterThan(0));
      final layer = tester.widget<TileLayer>(find.byType(TileLayer));
      expect(
        layer.urlTemplate,
        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      );
      expect(layer.panBuffer, 0);
      expect(
        layer.tileProvider.headers['User-Agent'],
        contains('com.ghorb.app.ghorb'),
      );
      expect(layer.tileProvider.headers.containsKey('Authorization'), isFalse);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: !AuthApi.enabled,
  );

  testWidgets(
    'offline MapScreen and standalone coordinates never create a tile source',
    (tester) async {
      final storage = AppStorage();
      addTearDown(storage.dispose);
      int created = 0;
      TileProvider tiles() {
        created++;
        return FakeTiles();
      }

      await tester.pumpWidget(
        AppStorageScope(
          storage: storage,
          child: MaterialApp(home: MapScreen(tileFactory: tiles)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MapPreviewCard), findsOneWidget);
      expect(find.byType(FlutterMap), findsNothing);
      await panel(tester, [place(7)], tiles: tiles);
      await tester.drag(find.byType(FlutterMap), const Offset(60, 60));
      await tester.pumpAndSettle();
      expect(find.byType(TileLayer), findsNothing);
      expect(created, 0);
    },
    skip: AuthApi.enabled,
  );
}
