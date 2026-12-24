import 'package:ghorb/src/app/otp_verification_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
  testWidgets('compact live signup and OTP respect RTL text scaling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    FlutterSecureStorage.setMockInitialValues({});
    app.main();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            OtpVerificationScreen(auth: AuthApi('01000000001', '', '')),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !AuthApi.enabled);
  for (final register in [true, false]) {
    testWidgets(
      'register=$register entry point requires verified OTP before opening tabs',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final original = AuthApi.client;
        addTearDown(() {
          AuthApi.client = original;
        });
        final paths = <String>[];
        AuthApi.client = MockClient((request) async {
          if (request.method == 'GET') {
            if (request.url.path.endsWith('governorates')) {
              return http.Response.bytes(
                utf8.encode(jsonEncode({
                  'items': [
                    for (var i = 1; i < 27; i++)
                      {'id': '$i', 'name': 'اختبار $i'},
                    {'id': '901', 'name': 'أسوان'},
                  ],
                })),
                200,
              );
            }
            if (request.url.path.endsWith('addresses')) {
              return http.Response('{"items":[]}', 200);
            }
            return http.Response(
              '{"id":"1","fullName":"Test","phone":"test","governorate":"Test","governorateId":"1"}',
              200,
            );
          }
          paths.add(request.url.path);
          final body = jsonDecode(request.body);
          if (request.url.path == '/auth/request') {
            expect(body['phone'], '01000000001');
            expect(body['email'], 'demo@gmail.com');
            expect(body['name'], register ? 'Demo' : '');
            expect(body['governorate'], register ? 'أسوان' : '');
            return http.Response('{"challenge":"fixture"}', 202);
          }
          if (request.url.path == '/auth/password') {
            expect(request.headers['authorization'], 'Bearer test-access');
            expect(body['password'], 'StrongPass123');
            return http.Response('{"hasPassword":true}', 200);
          }
          expect(body['challenge'], 'fixture');
          expect(body['email'], 'demo@gmail.com');
          if (body['code'] != '123456') {
            return http.Response('{"error":{"code":"invalid_code"}}', 401);
          }
          return http.Response(
            '{"accessToken":"test-access","refreshToken":"test-refresh","user":{"full_name":"Test","phone_number":"+201000000001","email":"demo@gmail.com","hasPassword":${!register},"governorate":"Test"}}',
            200,
          );
        });
        await tester.pump();
        app.main();
        await tester.pumpAndSettle();
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        if (register) {
          await tester.enterText(find.byType(TextField).at(0), 'Demo');
          await tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
          await tap(find.text('أسوان'));
          await tester.enterText(find.byType(TextField).at(1), '01000000001');
          await tester.enterText(find.byType(TextField).at(2), 'demo@gmail.com');
        } else {
          await tap(
            find.byWidgetPredicate(
              (w) => w is Text && (w.data ?? '').contains('مسبق'),
            ),
          );
          await tap(find.text('برمز التحقق (Gmail)'));
          await tester.enterText(find.byType(TextField).at(0), '01000000001');
          await tester.enterText(find.byType(TextField).at(1), 'demo@gmail.com');
        }
        await tap(find.byType(PrimaryButton));
        expect(find.byType(TextField), findsNWidgets(6));
        for (final digits in ['000000', '123456']) {
          for (var i = 0; i < 6; i++) {
            await tester.enterText(find.byType(TextField).at(i), digits[i]);
          }
          await tap(find.byType(PrimaryButton));
          if (digits == '000000') expect(find.byType(TabsLayout), findsNothing);
        }
        if (register) {
          expect(find.text('أنشئ كلمة سر لحسابك'), findsOneWidget);
          await tester.enterText(find.byType(TextField).at(0), 'StrongPass123');
          await tester.enterText(find.byType(TextField).at(1), 'StrongPass123');
          await tap(find.byType(PrimaryButton));
        }
        expect(find.byType(TabsLayout), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect(
          paths,
          register
              ? ['/auth/request', '/auth/verify', '/auth/verify', '/auth/password']
              : ['/auth/request', '/auth/verify', '/auth/verify'],
        );
      },
      skip: !AuthApi.enabled,
    );
  }
}
