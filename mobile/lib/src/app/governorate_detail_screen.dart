import 'package:flutter/material.dart';
import '../components/app_top_bar.dart';
import '../components/checklist_item.dart';
import '../components/primary_button.dart';
import '../storage/app_storage.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';

/// Screens 5 & 6: Governorate / District Newcomer Guide ("كتيب البداية السريعة").
class GovernorateDetailScreen extends StatelessWidget {
  const GovernorateDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final storage = AppStorageScope.of(context);
    final completed = storage.completedChecklistCount;
    final total = storage.totalChecklistCount;
    final progress = total == 0 ? 0.0 : completed / total;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        title: 'Governorate Detail',
        shareLabel: 'دليل البداية السريعة في ${storage.currentDistrict}',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Breadcrumb & Badge Row
            Row(
              children: [
                const Icon(
                  Icons.menu_book_rounded,
                  size: 16,
                  color: AppColors.terracotta,
                ),
                const SizedBox(width: 6),
                const Text(
                  'كتيب البداية السريعة',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${storage.currentDistrict}، ${storage.currentCity}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Dark Navy Welcome Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                boxShadow: AppShadows.elevated,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppColors.terracotta,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.waving_hand_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'أهلاً بيك في ${storage.currentDistrict}! 👋',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'علشان متتوهش في أول أيامك، جمعنالك أهم الخطوات وأرقام الطوارئ ونصائح جيرانك في المنطقة خطوة بخطوة.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 12.5,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 15,
                          color: AppColors.goldBright,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'دليل مجتمعي محدّث من سكان الحي',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          'أكتوبر 2024',
                          style: TextStyle(
                            color: AppColors.goldBright,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // SOS Emergency Quick Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.danger,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.notifications_active_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'SOS طوارئ المغترب السريعة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _showEmergencyDialog(context),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.call_outlined,
                                size: 15,
                                color: AppColors.danger,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'اتصال\nطوارئ',
                                style: TextStyle(
                                  color: AppColors.danger,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  height: 1.15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: const [
                      Expanded(child: _EmergencyTile(label: 'إسعاف', number: '123')),
                      SizedBox(width: 8),
                      Expanded(child: _EmergencyTile(label: 'النجدة', number: '122')),
                      SizedBox(width: 8),
                      Expanded(
                          child: _EmergencyTile(label: 'طوارئ غاز', number: '129')),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // First Week Checklist Card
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
                      const Icon(
                        Icons.checklist_rtl_rounded,
                        size: 20,
                        color: AppColors.navy,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'دليل الأسبوع الأول للمغترب',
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
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          'أنجز $completed من $total',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.surfaceMuted,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.terracotta,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...MockData.firstWeekChecklist.map((task) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ChecklistItemRow(
                        task: task,
                        isDone: storage.isChecklistDone(task.id),
                        onToggle: () => storage.toggleChecklistTask(task.id),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Local Tips Section
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.goldSoft.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.goldBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.lightbulb_outline_rounded,
                        color: AppColors.navy,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'نصائح أهل ${storage.currentDistrict} للوافد الجديد 💡',
                          style: AppTextStyles.h3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...MockData.maadiTips.map((tip) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: AppColors.goldBright,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                '${tip.number}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.navyDark,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tip.title,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  tip.description,
                                  style: AppTextStyles.bodySecondary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Save Guide Button
            PrimaryButton(
              label: storage.isGuideSaved
                  ? 'تم حفظ الدليل في المفضلة ✓'
                  : 'حفظ الدليل في المفضلة للرجوع إليه',
              leadingIcon: storage.isGuideSaved
                  ? Icons.bookmark_added_rounded
                  : Icons.bookmark_add_outlined,
              backgroundColor:
                  storage.isGuideSaved ? AppColors.navy : AppColors.terracotta,
              onPressed: () {
                storage.toggleGuideSaved();
                AppNotifications.showToast(
                  context,
                  storage.isGuideSaved
                      ? 'تم حفظ دليل ${storage.currentDistrict} في المفضلة'
                      : 'تم إزالة الدليل من المفضلة',
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showEmergencyDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('أرقام الطوارئ السريعة'),
          content: const Text(
            'اختر رقم الطوارئ للاتصال (محاكاة واجهة بدون اتصال شبكي):\n• الإسعاف: 123\n• النجدة: 122\n• طوارئ الغاز: 129',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmergencyTile extends StatelessWidget {
  final String label;
  final String number;

  const _EmergencyTile({required this.label, required this.number});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => AppNotifications.showToast(
        context,
        'جارٍ تجهيز الاتصال برقم $label ($number)...',
        icon: Icons.call_outlined,
      ),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.dangerDark.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
