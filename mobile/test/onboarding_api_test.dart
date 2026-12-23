import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/main.dart' as app;
import 'package:ghorb/src/app/auth_api.dart';
import 'package:ghorb/src/app/tabs/tabs_layout.dart';
import 'package:ghorb/src/components/primary_button.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final register in [true, false]) {
    testWidgets(
      'register=$register entry point requires verified OTP before opening tabs',
      (tester) async {
        final original = AuthApi.client;
        addTearDown(() {
          AuthApi.client = original;
          AuthApi.session = null;
        });
        final paths = <String>[];
        AuthApi.client = MockClient((request) async {
          paths.add(request.url.path);
          final body = jsonDecode(request.body);
          if (request.url.path == '/auth/request') {
            expect(body['phone'], '01000000001');
            expect(body['name'], register ? 'Demo' : '');
            expect(body['governorate'], register ? 'القاهرة' : '');
            return http.Response('{"challenge":"fixture"}', 202);
          }
          expect(body['challenge'], 'fixture');
          if (body['code'] != '123456') {
            return http.Response('{"error":{"code":"invalid_code"}}', 401);
          }
          return http.Response(
            '{"user":{"full_name":"Test","phone_number":"+201000000001","governorate":"Test"}}',
            200,
          );
        });
        app.main();
        await tester.pumpAndSettle();
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        if (register) {
          await tester.enterText(find.byType(TextField).first, 'Demo');
          await tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
          await tap(find.byType(ListTile).first);
        } else {
          await tap(
            find.byWidgetPredicate(
              (w) => w is Text && (w.data ?? '').contains('مسبق'),
            ),
          );
        }
        await tester.enterText(find.byType(TextField).last, '01000000001');
        await tap(find.byType(PrimaryButton));
        expect(find.byType(TextField), findsNWidgets(6));
        for (final digits in ['000000', '123456']) {
          for (var i = 0; i < 6; i++) {
            await tester.enterText(find.byType(TextField).at(i), digits[i]);
          }
          await tap(find.byType(PrimaryButton));
          if (digits == '000000') expect(find.byType(TabsLayout), findsNothing);
        }
        expect(find.byType(TabsLayout), findsOneWidget);
        expect(paths, ['/auth/request', '/auth/verify', '/auth/verify']);
      },
      skip: !AuthApi.enabled,
    );
  }
}
