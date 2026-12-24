import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/app/booking_page.dart';
import 'package:ghorb/src/core/session.dart';

import 'directory_test.dart' show login, ok;

void main() {
  Future<void> pumpCompact(
    WidgetTester tester,
    dynamic session,
    Widget home,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      SessionScope(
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
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'compact request keeps service, address, future slot and decimal amounts through submission',
    (tester) async {
      Json? body;
      final session = await login((r) async {
        final path = r.url.path;
        if (path.endsWith('/items/provider/31')) {
          return ok({
            'id': '31',
            'name': 'فني تجريبي',
            'category': 'صيانة',
            'availability': 'available',
            'neighborhood': 'الحي',
            'fee': '52.37',
            'rating': '4.50',
            'reviews': '19',
            'services': [
              {'id': '82', 'name': 'تركيب', 'price': '123.45'},
            ],
          });
        }
        if (path.endsWith('/me/addresses')) {
          return ok({
            'items': [
              {
                'id': '13',
                'isDefault': true,
                'label': 'المنزل',
                'streetDetails': 'شارع تجريبي',
              },
            ],
          });
        }
        if (path.endsWith('/providers/31/slots')) {
          return ok({
            'items': [
              {
                'id': '2',
                'startsAt': '2035-01-01T09:00:00Z',
                'endsAt': '2035-01-01T11:00:00Z',
                'available': 0,
              },
              {
                'id': '4',
                'startsAt': '2035-01-01T23:00:00Z',
                'endsAt': '2035-01-02T03:00:00Z',
                'available': 1,
              },
            ],
          });
        }
        if (path == '/api/v1/me') return ok({'role': 'user'});
        if (path == '/bookings' && r.method == 'POST') {
          expect(r.headers['idempotency-key'], isNotEmpty);
          body = jsonDecode(r.body) as Json;
          return ok({
            'booking': {'id': '94', 'role': 'customer'},
          });
        }
        if (path == '/bookings/94') {
          return ok({
            'booking': {
              'id': '94',
              'status': 'pending',
              'role': 'customer',
              'version': 1,
              'code': 'GH-REQUEST',
              'service': {'name': 'تركيب'},
              'address': {'label': 'المنزل'},
              'inspectionFee': '52.37',
              'technicianName': 'فني تجريبي',
              'customerName': 'مقيم',
              'paymentMethod': 'cash',
              'urgency': 'scheduled',
            },
          });
        }
        return ok({'items': []});
      });
      await pumpCompact(
        tester,
        session,
        const BookingRequestPage(providerId: '31'),
      );
      expect(find.text('طلب فحص وصيانة منزلية'), findsOneWidget);
      expect(find.textContaining('52.37 ج.م'), findsWidgets);
      expect(find.textContaining('123.45 ج.م'), findsWidgets);
      final local = DateTime.parse('2035-01-01T23:00:00Z')
          .toLocal()
          .toIso8601String()
          .substring(0, 16)
          .replaceFirst('T', ' ');
      expect(find.textContaining(local), findsWidgets);
      expect(find.textContaining('بتوقيت الجهاز'), findsWidgets);
      final description = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'وصف المشكلة',
      );
      await tester.ensureVisible(description);
      await tester.enterText(description, 'تجربة تركيب');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('createBooking'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(body?['slotId'], '4');
      expect(body?['serviceId'], '82');
      expect(body?['addressId'], '13');
      expect(body?['providerId'], '31');
      expect(find.textContaining('GH-REQUEST'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final role in ['customer', 'technician']) {
    testWidgets(
      'compact en-route status uses server tracking and protects arrival input for $role',
      (tester) async {
        final session = await login((r) async {
          if (r.url.path == '/api/v1/me') {
            return ok({'role': role == 'customer' ? 'user' : 'provider'});
          }
          if (r.url.path.endsWith('/bookings/24')) {
            final data = {
              'id': '24',
              'role': role,
              'code': 'GH-QA',
              'status': 'en_route',
              'version': 3,
              'service': {'name': 'إصلاح'},
              'address': {'label': 'المنزل'},
              'inspectionFee': '20.01',
              'technicianName': 'فني',
              'customerName': 'مقيم',
              'paymentMethod': 'cash',
              'urgency': 'scheduled',
              'history': [
                {
                  'toStatus': 'en_route',
                  'actor': 'technician',
                  'created': '2031-02-15T09:00:00Z',
                },
              ],
            };
            if (role == 'customer') {
              expect(r.url.path, '/bookings/24');
              return ok({'booking': data});
            }
            expect(r.url.path, '/api/v1/booking/bookings/24');
            return ok(data);
          }
          if (r.url.path.endsWith('/tracking')) {
            return ok({
              'tracking': {
                'lat': 30.025,
                'lon': 31.001,
                'etaMinutes': 17,
                'updated': '2031-02-15T09:00:00Z',
              },
            });
          }
          return ok({'items': []});
        });
        await pumpCompact(
          tester,
          session,
          const BookingDetailPage(bookingId: '24'),
        );
        expect(find.text('مراحل تنفيذ الطلب'), findsOneWidget);
        expect(
          find.textContaining('30.025'),
          role == 'customer' ? findsOneWidget : findsNWidgets(2),
        );
        expect(find.textContaining('17 دقيقة'), findsOneWidget);
        expect(
          find.byWidgetPredicate((w) => w is TextField && w.obscureText),
          role == 'technician' ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('طلب كود الوصول'),
          role == 'customer' ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('provider bookings and slot management on compact RTL screen', (
    tester,
  ) async {
    final writes = <Json>[];
    final session = await login((r) async {
      final path = r.url.path;
      if (path.endsWith('/me')) {
        return ok({
          'role': 'provider',
          'fullName': 'فني',
          'governorateId': '1',
        });
      }
      if (path.endsWith('/bookings')) {
        return ok({
          'items': [
            {
              'id': '7',
              'code': 'GH-ABC',
              'status': 'pending',
              'urgency': 'scheduled',
              'problemDescription': 'تسريب مياه',
              'inspectionFee': '50.00',
              'created': '2030-01-01T10:00:00Z',
              'completed': null,
              'customerName': 'عميل تجريبي',
              'technicianName': 'فني',
              'invoiceId': null,
            },
          ],
        });
      }
      if (path.endsWith('/slots/mine')) {
        return ok({
          'items': [
            {
              'id': '5',
              'startsAt': '2030-01-02T10:00:00Z',
              'endsAt': '2030-01-02T12:00:00Z',
              'capacity': 2,
              'status': writes.isEmpty ? 'open' : 'closed',
              'reserved': 0,
            },
          ],
        });
      }
      if (path.endsWith('/slots/5') && r.method == 'PUT') {
        writes.add({'path': path, 'body': jsonDecode(r.body)});
        return ok({'id': '5', 'status': 'closed'});
      }
      return ok({'items': []});
    });
    await pumpCompact(tester, session, const BookingPage());
    expect(find.textContaining('GH-ABC'), findsOneWidget);
    Future<void> tap(String label) async {
      final f = find.text(label).first;
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap('مواعيدي');
    expect(find.textContaining('2030-01-02'), findsOneWidget);
    await tap('إغلاق');
    expect(writes.single['path'], '/api/v1/booking/slots/5');
    expect(writes.single['body'], {'status': 'closed'});
    await tap('فتح');
    expect((writes.last['body'] as Map)['status'], 'open');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'customer declines then pays simulated invoice with idempotent retry UI',
    (tester) async {
      var paid = false;
      final payBodies = <Json>[];
      final payKeys = <String>[];
      final session = await login((r) async {
        final path = r.url.path;
        if (path.endsWith('/me')) {
          return ok({'role': 'user', 'fullName': 'عميل', 'governorateId': '1'});
        }
        if (path == '/bookings/7') {
          return ok({
            'booking': {
              'id': '7',
              'code': 'GH-ABC',
              'status': 'completed',
              'version': 5,
              'role': 'customer',
              'urgency': 'scheduled',
              'paymentMethod': 'cash',
              'problemDescription': 'تسريب مياه',
              'inspectionFee': '50.00',
              'customerName': 'عميل',
              'technicianName': 'فني',
              'service': {'id': '1', 'name': 'إصلاح', 'price': '100.00'},
              'address': {'label': 'سكن', 'streetDetails': 'شارع تجريبي'},
              'created': '2030-01-01T10:00:00Z',
              'completed': '2030-01-01T11:00:00Z',
              'invoiceId': '9',
              'unread': 0,
              'history': [
                {
                  'version': 1,
                  'toStatus': 'pending',
                  'actor': 'customer',
                  'note': null,
                  'created': '2030-01-01T10:00:00Z',
                },
                {
                  'version': 5,
                  'toStatus': 'completed',
                  'actor': 'technician',
                  'note': null,
                  'created': '2030-01-01T11:00:00Z',
                },
              ],
            },
          });
        }
        if (path.endsWith('/messages')) return ok({'items': []});
        if (path.endsWith('/invoices/9/pay') && r.method == 'POST') {
          final body = jsonDecode(r.body) as Map<String, dynamic>;
          payBodies.add(body);
          final key = r.headers['idempotency-key'] ?? '';
          payKeys.add(key);
          expect(key, isNotEmpty);
          final decline = body['simulate'] == 'declined';
          if (!decline) paid = true;
          return ok({
            'payment': {
              'id': decline ? 'p-decline' : 'p-paid',
              'operation': 'settle',
              'method': 'cash',
              'amount': '50.00',
              'result': decline ? 'declined' : 'succeeded',
              'created': '2030-01-01T12:00:00Z',
            },
            'invoice': invoice(paid, decline: decline),
          });
        }
        if (path.endsWith('/invoice')) return ok(invoice(paid));
        return ok({'items': []});
      });
      await pumpCompact(
        tester,
        session,
        const BookingDetailPage(bookingId: '7'),
      );
      expect(find.textContaining('الحالة: غير مدفوعة'), findsOneWidget);
      Future<void> tap(String label) async {
        final f = find.text(label).first;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('محاكاة رفض الدفع');
      expect(payBodies.single, {'simulate': 'declined'});
      expect(find.textContaining('الحالة: غير مدفوعة'), findsOneWidget);
      await tap('دفع محاكى');
      expect(payBodies.length, 2);
      expect(payBodies.last, {'simulate': 'succeeded'});
      expect(payKeys.toSet().length, 2);
      expect(find.textContaining('الحالة: مدفوعة'), findsOneWidget);
      expect(find.text('المطالبة بالضمان'), findsOneWidget);
      expect(find.text('فتح نزاع'), findsOneWidget);
      expect(find.text('مظلة حماية المغترب'), findsOneWidget);
      expect(find.text('إجمالي الفاتورة النهائي'), findsOneWidget);
      final review = find.widgetWithText(FilledButton, 'تقييم الخدمة');
      await tester.ensureVisible(review);
      await tester.pumpAndSettle();
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.star_outline_rounded), findsNWidgets(5));
      await tester.tap(find.byIcon(Icons.star_outline_rounded).at(2));
      await tester.pumpAndSettle();
      expect(find.text('3 من 5'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

Json invoice(bool paid, {bool decline = false}) => {
  'id': '9',
  'number': 'GHI-1',
  'bookingId': '7',
  'providerId': '1',
  'paymentMethod': 'cash',
  'inspection': '50.00',
  'labor': '0.00',
  'parts': '0.00',
  'platformFee': '0.00',
  'discount': '0.00',
  'total': '50.00',
  'issued': '2030-01-01T11:30:00Z',
  'paymentStatus': paid ? 'paid' : 'unpaid',
  'paidAt': paid ? '2030-01-01T12:00:00Z' : null,
  'lines': [
    {
      'id': '1',
      'type': 'inspection',
      'description': 'رسوم المعاينة',
      'quantity': '1',
      'unitPrice': '50.00',
      'total': '50.00',
    },
  ],
  'payments': [
    if (decline)
      {
        'id': 'p-decline',
        'operation': 'settle',
        'method': 'cash',
        'amount': '50.00',
        'result': 'declined',
        'created': '2030-01-01T12:00:00Z',
      },
    if (paid)
      {
        'id': 'p-paid',
        'operation': 'settle',
        'method': 'cash',
        'amount': '50.00',
        'result': 'succeeded',
        'created': '2030-01-01T12:00:00Z',
      },
  ],
  'warranty': paid
      ? {
          'code': 'W-1',
          'startsAt': '2030-01-01T12:00:00Z',
          'expiresAt': '2030-01-31T12:00:00Z',
          'claimedAt': null,
          'status': 'active',
        }
      : null,
  'dispute': null,
  'booking': {'id': '7', 'code': 'GH-ABC', 'status': 'completed'},
};
