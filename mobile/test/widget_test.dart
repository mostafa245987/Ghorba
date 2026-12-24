import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/app/auth_api.dart';
import 'package:ghorb/src/app/tabs/tabs_layout.dart';

void main() {
  testWidgets('Full Moghtareb GUI navigation flow works without errors', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AppLayout());

    // Screen 1: Onboarding
    expect(find.text('أهلاً بيك في محافظتك\nالجديدة'), findsOneWidget);
    expect(find.text('ابعت كود التأكيد'), findsOneWidget);

    await tester.ensureVisible(find.text('ابعت كود التأكيد'));
    await tester.tap(find.text('ابعت كود التأكيد'));
    await tester.pumpAndSettle();

    // Screen 2 & 3: OTP Verification
    expect(find.text('أكّد رقمك'), findsOneWidget);
    await tester.ensureVisible(find.text('تأكيد وابدأ'));
    await tester.tap(find.text('تأكيد وابدأ'));
    await tester.pumpAndSettle();

    // Screen 4: Home Dashboard
    expect(find.textContaining('أهلاً بك يا أحمد'), findsOneWidget);
    expect(find.text('الخدمات الأساسية'), findsOneWidget);

    // Navigate to Screen 5 & 6: Governorate Detail
    await tester.tap(find.text('افتح الدليل'));
    await tester.pumpAndSettle();
    expect(find.text('كتيب البداية السريعة'), findsOneWidget);
    expect(find.text('أنجز 2 من 5'), findsOneWidget);

    // Toggle a checklist item and confirm count updates
    final checklistFinder = find.text('حفظ أقرب صيدلية 24 ساعة وأرقام التوصيل');
    await tester.ensureVisible(checklistFinder);
    await tester.tap(checklistFinder);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('أنجز 3 من 5'));
    expect(find.text('أنجز 3 من 5'), findsOneWidget);

    // Pop back to Home
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();

    // Navigate to Screen 7: Service Detail
    await tester.ensureVisible(find.text('معاينة مباشرة'));
    await tester.tap(find.text('معاينة مباشرة'));
    await tester.pumpAndSettle();
    expect(find.text('الأسطى أحمد الشاذلي'), findsOneWidget);

    // Navigate to Screen 9: Booking Request
    await tester.ensureVisible(find.text('طلب معاينة فورية الآن'));
    await tester.tap(find.text('طلب معاينة فورية الآن'));
    await tester.pumpAndSettle();
    expect(find.text('طلب فحص وصيانة منزلية'), findsOneWidget);

    // Navigate to Screen 10 & 11: Tracking
    await tester.ensureVisible(find.text('تأكيد طلب المعاينة الآن ⚡'));
    await tester.tap(find.text('تأكيد طلب المعاينة الآن ⚡'));
    await tester.pumpAndSettle();
    expect(find.text('مراحل تنفيذ الطلب'), findsOneWidget);

    // Navigate to Screen 12: Invoice and Rating
    await tester.ensureVisible(
      find.text('إتمام الإصلاح والانتقال للفاتورة والتقييم'),
    );
    await tester.tap(find.text('إتمام الإصلاح والانتقال للفاتورة والتقييم'));
    await tester.pumpAndSettle();
    expect(find.text('تمت الصيانة بنجاح واستلام الخدمة'), findsOneWidget);
    await tester.ensureVisible(find.text('450 جنيه مصري'));
    expect(find.text('450 جنيه مصري'), findsOneWidget);
  }, skip: AuthApi.enabled);

  testWidgets('Community tab (Screen 8) renders posts and filters', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const AppLayout(home: TabsLayout(initialIndex: 3)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Almujtama'), findsOneWidget);
    expect(find.text('عمر السوري'), findsOneWidget);
    expect(find.text('سارة المرابط'), findsOneWidget);
    expect(find.text('زياد باوزير'), findsOneWidget);
  }, skip: AuthApi.enabled);
}
