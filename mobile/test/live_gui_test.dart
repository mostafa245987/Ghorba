import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/components/technician_card.dart';
import 'package:ghorb/src/data/live_gui.dart';

void main() {
  final providerA = {
    'id': '26',
    'name': 'فني أ تجريبي',
    'kind': 'provider',
    'category': 'صنايعية وفنيين',
    'neighborhood': 'المعادي',
    'rating': '4.5',
    'reviews': '7',
    'fee': '50.50',
    'availability': 'available',
    'status': 'approved',
  };
  final providerB = {
    'id': '27',
    'name': 'فني ب تجريبي',
    'kind': 'provider',
    'category': 'صنايعية وفنيين',
    'neighborhood': 'المعادي',
    'rating': '3.5',
    'reviews': '2',
    'fee': '75.25',
    'availability': 'offline',
    'status': 'approved',
  };

  test(
    'two distinct provider IDs keep exact identity and fractional prices',
    () {
      final a = liveTechnician(
        providerA,
        services: [
          {'name': 'إصلاح', 'price': '20.01'},
        ],
      );
      final b = liveTechnician(
        providerB,
        services: [
          {'name': 'تركيب', 'price': '10.00'},
        ],
      );
      expect(a.inspectionFee, '50.50');
      expect(a.id, '26');
      expect(b.id, '27');
      expect(a.name, 'فني أ تجريبي');
      expect(b.name, 'فني ب تجريبي');
      expect(a.name, isNot(b.name));
      expect(liveFeeText(providerA), '50.50');
      expect(liveFeeText(providerB), '75.25');
      expect(a.priceList.single.priceText, '20.01');
      expect(a.priceList.single.displayPrice, '20.01');
      expect(b.priceList.single.displayPrice, '10.00');
      expect(a.reviewsCount, 7);
      expect(b.reviewsCount, 2);
    },
  );

  test(
    'unknown or missing fields do not become fake jobs, ETA or experience',
    () {
      final unknown = liveTechnician({'id': '9', 'name': 'مقدم بلا بيانات'});
      expect(unknown.jobsCount, isNull);
      expect(liveTechnician({'rating': '0.00', 'reviews': '0'}).rating, isNull);
      expect(unknown.reviewsCount, isNull);
      expect(unknown.etaMinutes, '');
      expect(unknown.distanceMeters, '');
      expect(unknown.experienceYears, isNull);
      expect(unknown.inspectionFee, isNull);
      expect(liveFeeText({'id': '9'}), '');
      expect(liveProviderMeta({'id': '9'}), 'غير محددة');
      expect(liveProviderMeta(providerA), 'متاح');
      expect(liveProviderMeta(providerB), 'غير متاح');
      expect(reviewFrom(null).comment, '');
      expect(liveDistance(null), '');
      expect(liveDistance('150.4'), '150 متر');
      expect(liveDistance('1250'), '1.3 كم');
    },
  );

  testWidgets(
    'compact 320x568 RTL 1.6 technician card shows exact fee and reviews',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tech = liveTechnician(providerA);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.6),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: TechnicianCard(
                    technician: tech,
                    feeText: '${liveFeeText(providerA)} ج.م',
                    metaText: liveProviderMeta(providerA),
                    metaIcon: Icons.verified_outlined,
                    onInspectTap: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('50.50 ج.م'), findsOneWidget);
      expect(find.text('(7 تقييم)'), findsOneWidget);
      expect(find.text('عمل منجز'), findsNothing);
      expect(find.text('متاح'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
