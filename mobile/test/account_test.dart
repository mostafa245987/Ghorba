import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/account_page.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/core/session.dart';
import 'package:ghorb/src/data/account.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'session_test.dart' show Store, pair;

void main() {
  testWidgets('320px RTL account, validation and large text forms', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const user = {
      'id': '1',
      'fullName': 'حساب تجريبي',
      'phone': 'test',
      'governorateId': '1',
      'governorate': 'القاهرة',
    };
    final client = MockClient((req) async {
      final path = req.url.path;
      final data = path.endsWith('/me')
          ? user
          : path.endsWith('/addresses')
          ? {
              'items': [
                {
                  'id': '2',
                  'label': 'المنزل',
                  'streetDetails': 'شارع تجريبي',
                  'isDefault': false,
                  'governorateId': '1',
                  'neighborhoodId': '1',
                },
              ],
            }
          : {
              'items': [
                {'id': '1', 'name': 'منطقة تجريبية'},
              ],
            };
      return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
    });
    final session = SessionController(
      ApiClient(client, 'http://localhost'),
      Store(),
    );
    await session.restore();
    await session.login(pair('A'), session.generation);
    Future<void> show(Widget w) async {
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.8),
              ),
              child: Directionality(textDirection: TextDirection.rtl, child: w),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await show(const AccountPage());
    expect(find.text('حساب تجريبي'), findsOneWidget);
    await show(
      AccountForm(
        key: const Key('edit'),
        repo: AccountRepository(session),
        initial: user,
        profile: true,
      ),
    );
    expect(find.byKey(const Key('fullName')), findsOneWidget);
    await show(
      AccountForm(
        key: const Key('new'),
        repo: AccountRepository(session),
        profile: false,
      ),
    );
    final save = find.byKey(const Key('save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('هذا الحقل مطلوب'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
