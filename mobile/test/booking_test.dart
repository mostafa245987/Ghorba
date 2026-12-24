import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/app/booking_page.dart';
import 'package:ghorb/src/core/session.dart';

import 'directory_test.dart' show login, ok;

void main() {
  Future<void> pumpCompact(WidgetTester tester, dynamic session, Widget home) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      SessionScope(
        session: session,
        child: MaterialApp(
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(
              textScaler: const TextScaler.linear(1.6),
            ),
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

  testWidgets('provider bookings and slot management on compact RTL screen', (tester) async {
    final writes = <Json>[];
    final session = await login((r) async {
      final path = r.url.path;
      if (path.endsWith('/me')) {
        return ok({'role': 'provider', 'fullName': 'فني', 'governorateId': '1'});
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

  testWidgets('customer declines then pays simulated invoice with idempotent retry UI', (tester) async {
    var paid = false;
    final payBodies = <Json>[];
    final payKeys = <String>[];
    final session = await login((r) async {
      final path = r.url.path;
      if (path.endsWith('/me')) {
        return ok({'role': 'user', 'fullName': 'عميل', 'governorateId': '1'});
      }
      if (path.endsWith('/bookings/7')) {
        return ok({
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
            {'version': 1, 'toStatus': 'pending', 'actor': 'customer', 'note': null, 'created': '2030-01-01T10:00:00Z'},
            {'version': 5, 'toStatus': 'completed', 'actor': 'technician', 'note': null, 'created': '2030-01-01T11:00:00Z'},
          ],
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
    await pumpCompact(tester, session, const BookingDetailPage(bookingId: '7'));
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
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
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
