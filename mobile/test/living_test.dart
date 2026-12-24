import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/living_page.dart';
import 'package:ghorb/src/data/living.dart';
import 'package:http/http.dart' as http;

import 'directory_test.dart' show login, ok, fake;
import 'session_test.dart' show pair;

http.Response fixture(http.Request r) {
  final p = r.url.path;
  final sample = [
    {'id': '1', 'name': 'منظم'},
  ];
  if (p.endsWith('/options')) return ok({'tags': sample, 'categories': sample});
  if (p.endsWith('/neighborhoods')) return ok({'items': sample});
  if (p.endsWith('/expenses')) {
    return ok({
      'items': [
        {
          'id': '1',
          'category': 'طعام',
          'categoryId': '1',
          'expenseDate': '2025-12-31',
          'amount': '10.55',
        },
      ],
      'total': '10.55',
      'categories': [
        {'name': 'طعام', 'total': '10.55'},
      ],
    });
  }
  if (p.endsWith('/roommates/me')) return ok({'item': null});
  if (p.endsWith('/housing')) {
    return ok({
      'items': [
        {
          'id': '1',
          'title': 'تجريبي',
          'rent': '100.00',
          'propertyType': 'room',
          'furnishing': 'partial',
          'saved': false,
          'availableFrom': '2025-01-01',
          'governorate': 'القاهرة',
          'neighborhood': 'الحي',
        },
      ],
    });
  }
  return fake(r);
}

void main() {
  test('old results cannot replace the latest housing filter or recover after sign out', () async {
    final sent = Completer<void>(), reply = Completer<http.Response>();
    final s = await login((r) async {
      if (r.url.queryParameters['q'] == 'old') {
        sent.complete();
        return reply.future;
      }
      if (r.url.queryParameters['q'] == 'failed') {
        throw http.ClientException('offline');
      }
      return fixture(r);
    });
    final m = LivingController(LivingRepository(s), 'housing');
    m.filters['q'] = 'old';
    final old = m.load();
    await sent.future;
    m.filters['q'] = 'failed';
    await m.load();
    reply.complete(
      ok({
        'items': [
          {'title': 'stale'},
        ],
      }),
    );
    await old;
    expect(m.data, isEmpty);
    expect(m.error, isNotNull);
    await s.clear();
    await s.login(pair('new'), s.generation);
    m.filters.clear();
    await m.load();
    expect(m.error, isNotNull);
    expect(m.data, isEmpty);
  });
  for (final section in livingNames.keys) {
    testWidgets('compact 320x568 RTL 1.6 $section list and editor', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final s = await login((r) async => fixture(r));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
          home: LivingPage(LivingRepository(s), section),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label);
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      if (section == 'housing') {
        expect(find.text('تجريبي'), findsOneWidget);
        await tap('تصفية السكن');
        await tap('إعلاناتي');
        await tap('إضافة سكن');
      } else if (section == 'roommates') {
        await tap('إنشاء ملفي');
      } else {
        expect(find.textContaining('الإجمالي 10.55'), findsOneWidget);
        await tap('إضافة مصروف');
      }
      await tap(section == 'housing' ? 'حفظ مسودة' : 'حفظ');
      expect(find.textContaining('راجع الحقول'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
