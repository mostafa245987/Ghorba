import 'package:flutter/material.dart';
import '../components/app_top_bar.dart';
import '../components/map_preview_card.dart';
import '../components/primary_button.dart';
import '../storage/app_storage.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import 'auth_api.dart';
import 'booking_page.dart';
import 'tracking_screen.dart';

/// Screen 9: Inspection Request & Booking ("طلب فحص وصيانة منزلية").
class BookingRequestScreen extends StatefulWidget {
  final String? providerId;
  final String? providerName;
  const BookingRequestScreen({super.key, this.providerId, this.providerName});

  @override
  State<BookingRequestScreen> createState() => _BookingRequestScreenState();
}

class _BookingRequestScreenState extends State<BookingRequestScreen> {
  final _descController = TextEditingController();

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  void _openEditAddressSheet(AppStorage storage) {
    final titleCtrl = TextEditingController(text: storage.addressTitle);
    final detailsCtrl = TextEditingController(text: storage.addressDetails);
    final noteCtrl = TextEditingController(text: storage.addressNote);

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
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('تعديل عنوان المعاينة', style: AppTextStyles.h3),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'اسم المكان'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detailsCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'العنوان بالتفصيل'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration:
                    const InputDecoration(labelText: 'علامة مميزة / اسم الرنان'),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'حفظ العنوان',
                backgroundColor: AppColors.navy,
                onPressed: () {
                  storage.updateAddress(
                    title: titleCtrl.text.trim().isEmpty
                        ? storage.addressTitle
                        : titleCtrl.text.trim(),
                    details: detailsCtrl.text.trim().isEmpty
                        ? storage.addressDetails
                        : detailsCtrl.text.trim(),
                    note: noteCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AuthApi.enabled) {
      final provider = widget.providerId;
      return provider == null
          ? const BookingPage()
          : BookingRequestPage(
              providerId: provider,
              providerName: widget.providerName,
            );
    }
    final storage = AppStorageScope.of(context);
    const tech = MockData.primaryTechnician;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(
        title: '09 طلب معاينة وحجز خدمة...',
        showSpeedometer: true,
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: AppShadows.elevated,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.lock_outline_rounded,
                            size: 13, color: AppColors.textSecondary),
                        SizedBox(width: 4),
                        Text(
                          'دفع بعد المعاينة',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('إجمالي رسوم المعاينة', style: AppTextStyles.caption),
                      Text(
                        '50 جنيه مصري',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.navyDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: 'تأكيد طلب المعاينة الآن ⚡',
                backgroundColor: AppColors.orangeAction,
                onPressed: () {
                  storage.resetTracking();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TrackingScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.credit_card_outlined,
                      size: 13, color: AppColors.terracotta),
                  SizedBox(width: 5),
                  Text(
                    'الدفع كاش أو إنستاباي (InstaPay) بعد إتمام الكشف بنجاح',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Step Badge Row
            Row(
              children: [
                const Icon(Icons.shield_outlined,
                    size: 14, color: AppColors.terracotta),
                const SizedBox(width: 5),
                const Text(
                  'خطوة ٢ من ٢: تفاصيل الطلب',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.terracotta,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.goldSoft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: const Text(
                    'حجز مؤكد فوري',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navyDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('طلب فحص وصيانة منزلية', style: AppTextStyles.h1),
            const SizedBox(height: 14),

            // Technician Mini Card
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
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tech.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.star_rounded,
                                    size: 15, color: AppColors.terracotta),
                                const SizedBox(width: 2),
                                Text(
                                  '${tech.rating}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  ' (${tech.reviewsCount})',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '🔧 ${tech.specialty}',
                              style: AppTextStyles.bodySecondary,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: const Text(
                                '⚙️ معتمد وموثق (سجل جنائي نظيف)',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.verified_outlined,
                            size: 18, color: AppColors.terracotta),
                        SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'رسوم الكشف والمعاينة المعتمدة',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'تُدفع بعد الفحص أو تُخصم من تكلفة الإصلاح',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '50 ج.م',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppColors.navyDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Section: Problem Details
            const Row(
              children: [
                Icon(Icons.build_circle_outlined,
                    size: 18, color: AppColors.terracotta),
                SizedBox(width: 6),
                Expanded(
                  child: Text('تفاصيل المشكلة والعطل', style: AppTextStyles.h3),
                ),
                Text('حدد لتجهيز المعدات', style: AppTextStyles.caption),
              ],
            ),
            const SizedBox(height: 10),

            // Horizontal Problem Chips
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: MockData.problemChips.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final chip = MockData.problemChips[index];
                  final selected = chip == storage.selectedProblemChip;
                  return ChoiceChip(
                    label: Text(chip),
                    selected: selected,
                    onSelected: (_) => storage.setProblemChip(chip),
                    selectedColor: AppColors.navyDark,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.textPrimary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      side: BorderSide(
                        color: selected ? AppColors.navyDark : AppColors.border,
                      ),
                    ),
                    showCheckmark: false,
                  );
                },
              ),
            ),
            const SizedBox(height: 12),

            // Description Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _descController,
                    maxLength: 200,
                    maxLines: 3,
                    onChanged: storage.setProblemDescription,
                    decoration: const InputDecoration(
                      filled: false,
                      counterText: '',
                      hintText:
                          'اوصف المشكلة باختصار (مثلاً: تسريب مياه تحت حوض المطبخ وانسداد جزئي في الصرف)..',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                  const Divider(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'يساعد الفني في إحضار قطع الغيار المحددة',
                          style: AppTextStyles.caption,
                        ),
                      ),
                      Text(
                        '${storage.problemDescription.length}/200',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Optional Photo Attachment Row
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.add_a_photo_outlined,
                      size: 20, color: AppColors.navy),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'إرفاق صورة للمشكلة',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'اختياري - يسهل التقييم المالي المبدئي',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  if (storage.hasAttachedPhoto)
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF5A6570),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: const Icon(Icons.plumbing,
                              color: Colors.white70, size: 22),
                        ),
                        Positioned(
                          top: -5,
                          left: -5,
                          child: InkWell(
                            onTap: storage.toggleAttachedPhoto,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: const BoxDecoration(
                                color: AppColors.navyDark,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close,
                                  size: 11, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      if (!storage.hasAttachedPhoto) {
                        storage.toggleAttachedPhoto();
                      }
                      AppNotifications.showToast(
                        context,
                        'تم إرفاق صورة توضيحية تجريبية بنجاح',
                      );
                    },
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: const Icon(Icons.add_rounded, color: AppColors.navy),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Section: Inspection Timing
            const Row(
              children: [
                Icon(Icons.schedule_rounded,
                    size: 18, color: AppColors.terracotta),
                SizedBox(width: 6),
                Text('توقيت المعاينة المطلوب', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 10),

            // Option 1: Emergency
            InkWell(
              onTap: () => storage.setTimingMode(true),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(
                    color: storage.isEmergencyTiming
                        ? AppColors.terracotta
                        : AppColors.border,
                    width: storage.isEmergencyTiming ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      storage.isEmergencyTiming
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: storage.isEmergencyTiming
                          ? AppColors.terracotta
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'طوارئ / وصول فوري',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.orangeSoft,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                ),
                                child: const Text(
                                  'خلال 25 - 35 دقيقة',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.terracotta,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'الفني متاح حالياً في محيط المعادي وقادر على التحرك الفوري لمعاينة العطل وتأمينه.',
                            style: AppTextStyles.bodySecondary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Option 2: Scheduled Time
            InkWell(
              onTap: () => storage.setTimingMode(false),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(
                    color: !storage.isEmergencyTiming
                        ? AppColors.navy
                        : AppColors.border,
                    width: !storage.isEmergencyTiming ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          !storage.isEmergencyTiming
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: !storage.isEmergencyTiming
                              ? AppColors.navy
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'تحديد موعد لاحق مناسب',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'اختر الفترة الزمنية التي تناسب تواجدك بالمنزل',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        const Text(
                          'اليوم أو خلال الأسبوع',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: ['اليوم (مساءً)', 'غداً (الخميس)', 'الجمعة']
                          .map((day) {
                        final active = storage.selectedDaySlot == day;
                        return ChoiceChip(
                          label: Text(day),
                          selected: active,
                          showCheckmark: false,
                          onSelected: (_) {
                            storage.setTimingMode(false);
                            storage.setDaySlot(day);
                          },
                          selectedColor: AppColors.navy,
                          backgroundColor: AppColors.surfaceMuted,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : AppColors.textPrimary,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: ['2:00 م - 4:00 م', '6:00 م - 8:00 م'].map((slot) {
                        final active = storage.selectedTimeSlot == slot;
                        return ChoiceChip(
                          label: Text(slot),
                          selected: active,
                          showCheckmark: false,
                          onSelected: (_) {
                            storage.setTimingMode(false);
                            storage.setTimeSlot(slot);
                          },
                          selectedColor: AppColors.infoSoft,
                          backgroundColor: AppColors.surfaceMuted,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: active ? AppColors.navy : AppColors.textSecondary,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Section: Address
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 18, color: AppColors.navy),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text('عنوان المعاينة', style: AppTextStyles.h3),
                ),
                InkWell(
                  onTap: () => _openEditAddressSheet(storage),
                  child: const Row(
                    children: [
                      Icon(Icons.edit_outlined,
                          size: 14, color: AppColors.terracotta),
                      SizedBox(width: 4),
                      Text(
                        'تغيير العنوان',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.terracotta,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Icon(Icons.home_outlined,
                            color: AppColors.navy, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  storage.addressTitle,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'افتراضي',
                                    style: AppTextStyles.caption,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              storage.addressDetails,
                              style: AppTextStyles.bodySecondary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const MapPreviewCard(
                    height: 112,
                    footerLabel: 'المعادي، القاهرة • محدد بدقة عالية عبر GPS',
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_none_rounded,
                            size: 17, color: AppColors.terracotta),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'ملاحظة للوصول (اسم الرنان أو علامة العمارة)',
                                style: AppTextStyles.caption,
                              ),
                              Text(
                                storage.addressNote,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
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

            // Safety & Transparency Charter
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.verified_user_outlined,
                          color: AppColors.gold, size: 22),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ميثاق مغترب للأمان والشفافية',
                              style: AppTextStyles.h3,
                            ),
                            Text(
                              'حمايتك وراحتك هي أولويتنا في كل زيارة',
                              style: AppTextStyles.caption,
                            ),
                          ],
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
                        child: const Text(
                          'مضمون 100%',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const _CharterPoint(
                    boldPrefix: '50 ج.م رسم معاينة ثابت: ',
                    rest: 'لا مجال للمفاجآت أو زيادة رسوم الكشف عند الباب.',
                  ),
                  const _CharterPoint(
                    boldPrefix: 'التسعيرة الاسترشادية: ',
                    rest: 'يلتزم الفني بأسعار منصة مغترب المحددة مسبقاً لأي مصنعيات إضافية.',
                  ),
                  const _CharterPoint(
                    boldPrefix: 'ضمان 14 يوماً معتمد: ',
                    rest: 'صيانة مجانية لنفس العطل في حال تكراره بعد الإصلاح.',
                  ),
                  const _CharterPoint(
                    boldPrefix: 'لا إكراميات إجبارية: ',
                    rest: 'التكلفة شاملة، وفريق الدعم متاح معك طوال وقت المعاينة.',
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

class _CharterPoint extends StatelessWidget {
  final String boldPrefix;
  final String rest;

  const _CharterPoint({required this.boldPrefix, required this.rest});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle_outline_rounded,
                size: 16, color: AppColors.gold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: AppTextStyles.bodySecondary.copyWith(height: 1.45),
                children: [
                  TextSpan(
                    text: boldPrefix,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  TextSpan(text: rest),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
