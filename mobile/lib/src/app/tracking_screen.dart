import 'package:flutter/material.dart';
import '../components/app_top_bar.dart';
import '../components/copy_button.dart';
import '../components/map_preview_card.dart';
import '../components/order_stepper.dart';
import '../components/primary_button.dart';
import '../storage/app_storage.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import 'auth_api.dart';
import 'booking_page.dart';
import 'invoice_rating_screen.dart';

/// Screens 10 & 11: Live Technician Tracking & Order Status ("تتبع وصول الفني وحالة الطلب").
class TrackingScreen extends StatelessWidget {
  final String? bookingId;
  const TrackingScreen({super.key, this.bookingId});

  void _openChatSheet(BuildContext context, AppStorage storage) {
    final msgCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'محادثة فورية مع ${MockData.primaryTechnician.name}',
                    style: AppTextStyles.h3,
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: storage.chatMessages.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (_, idx) => Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: idx == 0
                              ? AppColors.surfaceMuted
                              : AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Text(
                          storage.chatMessages[idx],
                          style: AppTextStyles.body,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: msgCtrl,
                          decoration: const InputDecoration(
                            hintText: 'اكتب رسالتك للفني...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.navy,
                        ),
                        onPressed: () {
                          if (msgCtrl.text.trim().isEmpty) return;
                          storage.addChatMessage(msgCtrl.text);
                          msgCtrl.clear();
                          setSheetState(() {});
                        },
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AuthApi.enabled) {
      final id = bookingId;
      return id == null
          ? const BookingPage()
          : BookingDetailPage(bookingId: id);
    }
    final storage = AppStorageScope.of(context);
    const tech = MockData.primaryTechnician;

    final steps = [
      const OrderStepData(
        title: 'تم تأكيد الطلب وقبوله من الفني',
        subtitle: 'تم حجز الموعد وتخصيص الفني الأقرب لمحيط سكنك.',
        badgeText: '04:15 م',
        icon: Icons.check_rounded,
      ),
      const OrderStepData(
        title: 'الفني في الطريق إليك الآن',
        subtitle: 'يقود سكوتر لنقل الأدوات وسيتصل بك فور توقفه أمام العمارة.',
        badgeText: 'وصول متوقع 04:30 م',
        badgeColor: AppColors.orangeSoft,
        icon: Icons.near_me_rounded,
      ),
      const OrderStepData(
        title: 'المعاينة وتحديد تكلفة الصيانة',
        subtitle: 'فحص العطل بحضورك وتدوين التكلفة الصريحة بالكامل قبل البدء.',
        icon: Icons.search_rounded,
      ),
      const OrderStepData(
        title: 'إتمام الإصلاح، الفاتورة والضمان',
        subtitle: 'إصدار فاتورة إلكترونية موثقة عبر تطبيق مغترب مع إمكانية الدفع الرقمي.',
        badgeText: 'ضمان 14 يوم',
        badgeColor: AppColors.goldSoft,
        icon: Icons.verified_user_outlined,
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(
        title: '10 تتبع وصول الفني وحالة...',
        showSpeedometer: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Live Map Header with Floating ETA Pill
            Stack(
              children: [
                MapPreviewCard(
                  height: 210,
                  showRouteAndCourier: true,
                  locationBadgeText: 'موقعك: ش 10',
                  onRecenterTap: () => AppNotifications.showToast(
                    context,
                    'تم تحديث موقع الفني المباشر',
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: AppShadows.elevated,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            color: AppColors.orangeSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.navigation_rounded,
                            size: 13,
                            color: AppColors.terracotta,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'الفني على بعد 450 متر • المعادي',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.goldSoft,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.access_time_rounded,
                                  size: 12, color: AppColors.navyDark),
                              SizedBox(width: 4),
                              Text(
                                'خلال 7 دقائق',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navyDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Technician Card + Security Code
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.navy,
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                              child: const Icon(Icons.engineering_rounded,
                                  color: Colors.white, size: 26),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tech.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    '★ 4.9 في سباكة وكهرباء معتمد (184 تقييم حقيقي)',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceWarm,
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                children: [
                                  const Text('كود الأمان',
                                      style: AppTextStyles.caption),
                                  Text(
                                    tech.securityCode,
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.navyDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Safety Note
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.shield_outlined,
                                  size: 16, color: AppColors.navy),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'أمانك أولاً: اطلب من الفني تطابق كود التحقق ${tech.securityCode} وبطاقة الهوية قبل دخوله للمنزل.',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              CopyButton(
                                textToCopy: tech.securityCode,
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Call & Chat Actions
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => AppNotifications.showToast(
                                  context,
                                  'جارٍ الاتصال بـ ${tech.name} (${tech.phone})',
                                  icon: Icons.call_outlined,
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.navyDark,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.md),
                                  ),
                                ),
                                icon: const Icon(Icons.call_outlined, size: 17),
                                label: const Text(
                                  'اتصال هاتفي',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _openChatSheet(context, storage),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.surfaceMuted,
                                  side: const BorderSide(color: AppColors.border),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.md),
                                  ),
                                ),
                                icon: const Icon(Icons.chat_bubble_outline_rounded,
                                    size: 17, color: AppColors.navy),
                                label: const Text(
                                  'محادثة فورية (1)',
                                  style: TextStyle(
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Latest Message Preview
                        InkWell(
                          onTap: () => _openChatSheet(context, storage),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWarm,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.circle,
                                    size: 7, color: AppColors.orangeAction),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'رسالة الفني: "${storage.chatMessages.last}"',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const Text('الآن', style: AppTextStyles.caption),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Order Execution Stages Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'مراحل تنفيذ الطلب',
                                style: AppTextStyles.h3,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.orangeSoft,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: const Text(
                                'طلب صيانة طارئة #9284',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.terracotta,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        OrderStepper(
                          activeIndex: storage.trackingStepIndex,
                          steps: steps,
                        ),
                        const SizedBox(height: 14),
                        PrimaryButton(
                          label: 'إتمام الإصلاح والانتقال للفاتورة والتقييم',
                          trailingIcon: Icons.receipt_long_rounded,
                          backgroundColor: AppColors.navy,
                          height: 46,
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const InvoiceRatingScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Cost & Protection Summary Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'ملخص التكلفة والحماية',
                                style: AppTextStyles.h3,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.goldSoft,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_outline_rounded,
                                      size: 12, color: AppColors.navyDark),
                                  SizedBox(width: 4),
                                  Text(
                                    'تسعير عادل محمي',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.navyDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Row(
                          children: [
                            Expanded(
                              child: Text(
                                'رسوم الكشف والمعاينة الميدانية',
                                style: AppTextStyles.body,
                              ),
                            ),
                            Text(
                              '50 ج.م',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: AppColors.navyDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '(تُخصم تلقائياً من قيمة الفاتورة النهائية في حال تم الإصلاح)',
                          style: AppTextStyles.caption,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Text('طرق الدفع المدعومة:',
                                style: AppTextStyles.caption),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                '💵 كاش',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.navyDark,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                '📱 إنستاباي / محفظة',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWarm,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.verified_user_outlined,
                                  size: 17, color: AppColors.terracotta),
                              SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ميثاق حماية المغترب من الاستغلال',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'يُمنع على الفني البدء في أي عمل صيانة أو تركيب قطع غيار قبل إعلامك بتكلفتها وتسجيلها في شاشة التطبيق وموافقتك الصريحة عليها أولاً.',
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Local Support Supervisor Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.support_agent_rounded,
                                color: AppColors.navy, size: 28),
                            SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'هل تواجه أي لبس أو مشكلة؟',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'فريق رعاية مغترب متواجد على الخط معك خطوة بخطوة للتدخل الفوري وحل أي استفسار مع الفني.',
                                    style: AppTextStyles.caption,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => AppNotifications.showSupportSheet(
                              context,
                              subtitle: 'مشرف دعم حي المعادي جاهز للتواصل فوراً.',
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(color: AppColors.border),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                            ),
                            icon: const Icon(Icons.headset_mic_outlined,
                                size: 17, color: AppColors.navy),
                            label: const Text(
                              'تحدث فوراً مع مشرف الدعم المحلي',
                              style: TextStyle(
                                color: AppColors.navy,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Cancel Request Link
                  Center(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        AppNotifications.showToast(
                          context,
                          'تم إلغاء الطلب مجاناً قبل وصول الفني',
                        );
                      },
                      child: const Column(
                        children: [
                          Text(
                            'إلغاء الطلب (متاح مجاناً قبل وصول الفني لموقعك)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.terracotta,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'تطبق شروط الخدمة لضمان وقت ومجهود الفنيين الشركاء',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
