import 'package:flutter/material.dart';
import '../components/app_top_bar.dart';
import '../components/copy_button.dart';
import '../components/primary_button.dart';
import '../components/rating_stars.dart';
import '../components/warranty_card.dart';
import '../storage/app_storage.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import 'auth_api.dart';
import 'booking_page.dart';
import 'tabs/tabs_layout.dart';

/// Screen 12: Digital Invoice, Warranty Certificate & Rating ("تمت الصيانة بنجاح واستلام الخدمة").
class InvoiceRatingScreen extends StatefulWidget {
  final String? bookingId;
  const InvoiceRatingScreen({super.key, this.bookingId});

  @override
  State<InvoiceRatingScreen> createState() => _InvoiceRatingScreenState();
}

class _InvoiceRatingScreenState extends State<InvoiceRatingScreen> {
  final _reviewController = TextEditingController();

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  String _ratingDescriptor(int stars) {
    switch (stars) {
      case 5:
        return 'ممتاز جداً وخدمة احترافية';
      case 4:
        return 'جيد جداً وملتزم بالمواعيد';
      case 3:
        return 'جيد بشكل عام';
      case 2:
        return 'مقبول ويحتاج لتحسين';
      default:
        return 'تجربة غير مرضية';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthApi.enabled) {
      final id = widget.bookingId;
      return id == null
          ? const BookingPage()
          : BookingDetailPage(bookingId: id, focusInvoice: true);
    }
    final storage = AppStorageScope.of(context);
    const tech = MockData.primaryTechnician;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(
        title: 'Invoice And Rating',
        showShare: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Success Header Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: AppColors.successSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.successBright,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.successSoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: const Text(
                      '• طلب منجز ومعتمد رسمياً',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'تمت الصيانة بنجاح واستلام الخدمة',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h2,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'شكراً لثقتك في شبكة صيانة المغتربين المعتمدة',
                    style: AppTextStyles.bodySecondary,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.receipt_outlined,
                            size: 15, color: AppColors.navy),
                        SizedBox(width: 6),
                        Text(
                          '#MG-9284',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.navyDark,
                          ),
                        ),
                        Spacer(),
                        Icon(Icons.access_time_rounded,
                            size: 14, color: AppColors.textMuted),
                        SizedBox(width: 4),
                        Text('اليوم، 05:20 م', style: AppTextStyles.caption),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Technician Summary Pill Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Icon(Icons.engineering_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              tech.name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.verified_rounded,
                                size: 15, color: AppColors.navy),
                          ],
                        ),
                        Text(
                          'سباكة وصيانة منزلية صحية',
                          style: AppTextStyles.caption,
                        ),
                        const Text(
                          '⭐ 4.9 (184 مهمة للمغتربين)',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          'حي ${storage.currentDistrict}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '• حساب موثق',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Detailed Digital Invoice Card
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
                      const Icon(Icons.receipt_long_rounded,
                          size: 18, color: AppColors.navy),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الفاتورة الرقمية المفصلة',
                              style: AppTextStyles.h3,
                            ),
                            Text(
                              'تسعيرة شفافة ومحمية بنظام مغترب',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.orangeSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'معتمدة تلقائياً',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Line items
                  ...MockData.invoiceItems.map((item) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: item.isDiscount
                            ? AppColors.successSoft.withValues(alpha: 0.6)
                            : AppColors.surfaceWarm,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.subtitle,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: item.isDiscount
                                            ? AppColors.success
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (item.isDiscount)
                                    const Text(
                                      '50 ج.م',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.textMuted,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  Text(
                                    item.isDiscount
                                        ? '0 ج.م (-50)'
                                        : '${item.amountEgp} ج.م',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                      color: item.isDiscount
                                          ? AppColors.success
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (item.hasReceiptBadge) ...[
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () => AppNotifications.showToast(
                                context,
                                'تم فتح إيصال شراء قطع الغيار الأصلية',
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.receipt_outlined,
                                        size: 13, color: AppColors.terracotta),
                                    SizedBox(width: 5),
                                    Text(
                                      'عرض صورة إيصال شراء القطع الأصلية',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.terracotta,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),

                  // Platform fee row
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Text('رسوم منصة مغترب',
                            style: AppTextStyles.bodySecondary),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.successSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'مجاناً',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          '0 ج.م',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Total Invoice Dark Navy Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.navyDark,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'إجمالي الفاتورة النهائي المستحق',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                '450 جنيه مصري',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: AppColors.orangeAction,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // InstaPay Transfer Card
                  const Text(
                    'طريقة السداد المعتمدة والمتاحة:',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(
                            child: Text(
                              'IPN',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'تحويل فوري عبر إنستاباي (InstaPay)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                tech.instaPayHandle,
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.terracotta,
                                ),
                              ),
                            ],
                          ),
                        ),
                        CopyButton(
                          textToCopy: tech.instaPayHandle,
                          feedbackMessage: 'تم نسخ عنوان InstaPay بنجاح',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    children: [
                      Icon(Icons.check_rounded,
                          size: 14, color: AppColors.textSecondary),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'متاح أيضاً السداد النقدي (كاش) مباشرة للأسطى بعد استلام العمل.',
                          style: AppTextStyles.caption,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 14-Day Warranty Certificate Card
            WarrantyCard(
              onDownloadPdfTap: () => AppNotifications.showToast(
                context,
                'تم تجهيز شهادة الضمان والفاتورة بصيغة PDF في التنزيلات',
                icon: Icons.picture_as_pdf_outlined,
              ),
            ),
            const SizedBox(height: 14),

            // Rating & Review Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.orangeSoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: const Text(
                      'بناء مجتمع وادي المعادي والدقي',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'كيف كانت تجربتك؟ رأيك يحمي المغترب القادم',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h2,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'تقييمك الصادق يبني طبقة موثوقة للتواصل والطلب للمغتربين',
                    style: AppTextStyles.caption,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  RatingStars(
                    rating: storage.selectedStars,
                    onChanged: storage.setStars,
                  ),
                  Text(
                    _ratingDescriptor(storage.selectedStars),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'أكثر ميزات أعجبتك في الأسطى أحمد:',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: MockData.praiseChips.map((chip) {
                      final active = storage.selectedPraiseChips.contains(chip);
                      return FilterChip(
                        label: Text(chip),
                        selected: active,
                        onSelected: (_) => storage.togglePraiseChip(chip),
                        selectedColor: AppColors.navyDark,
                        backgroundColor: AppColors.surfaceMuted,
                        checkmarkColor: Colors.white,
                        labelStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : AppColors.textPrimary,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          side: const BorderSide(color: AppColors.border),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'نصيحتك لجيرانك المغتربين في المعادي:',
                      style: AppTextStyles.caption,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _reviewController,
                    maxLines: 3,
                    onChanged: storage.setReviewText,
                    decoration: const InputDecoration(
                      hintText:
                          'اكتب نصيحة سريعة لزملائك المغتربين عن دقة المواعيد ونظافة العمل في هذا العقار..',
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Publish Toggle Row
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.public_rounded,
                            size: 18, color: AppColors.success),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'نشر التقييم في قسم مجتمع المغتربين',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'يظهر باسمك الأول وحي السكن فقط لحماية خصوصيتك',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: storage.publishReviewToCommunity,
                          activeTrackColor: AppColors.success,
                          onChanged: storage.setPublishReview,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Final Submit CTA
            PrimaryButton(
              label: 'إرسال التقييم وتأكيد إنهاء الطلب',
              leadingIcon: Icons.send_rounded,
              backgroundColor: AppColors.terracotta,
              height: 52,
              onPressed: () {
                AppNotifications.showToast(
                  context,
                  'شكراً لك! تم حفظ تقييمك وإنهاء الطلب بنجاح.',
                );
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute<void>(builder: (_) => const TabsLayout()),
                  (route) => false,
                );
              },
            ),
            const SizedBox(height: 10),
            Center(
              child: InkWell(
                onTap: () => AppNotifications.showSupportSheet(
                  context,
                  subtitle: 'فتح تذكرة ضمان فورية للطلب #MG-9284',
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 15, color: AppColors.terracotta),
                    SizedBox(width: 5),
                    Text(
                      'هل حدث أي خلل أو مبالغة بالسعر؟ افتح تذكرة ضمان فوري',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
