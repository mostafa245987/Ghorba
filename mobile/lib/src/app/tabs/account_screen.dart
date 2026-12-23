import '../account_page.dart';
import '../auth_api.dart';
import 'package:flutter/material.dart';
import '../../components/app_top_bar.dart';
import '../../storage/app_storage.dart';
import '../../styles/global.dart';
import '../governorate_detail_screen.dart';
import '../invoice_rating_screen.dart';
import '../onboarding_screen.dart';
import '../tracking_screen.dart';

/// Account & Saved Preferences tab ("حسابي").
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if(AuthApi.enabled)return const AccountPage();
    final storage = AppStorageScope.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(
        title: 'حسابي',
        showShare: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // User Profile Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.gold,
                    child: Icon(Icons.person_rounded,
                        size: 30, color: AppColors.navyDark),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          storage.userName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${storage.selectedGovernorate} • ${storage.phoneNumber}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quick Flow Shortcuts
            _AccountTile(
              icon: Icons.menu_book_rounded,
              title: 'دليل البداية السريعة',
              subtitle:
                  'أنجزت ${storage.completedChecklistCount} من ${storage.totalChecklistCount} مهام للأسبوع الأول',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GovernorateDetailScreen(),
                ),
              ),
            ),
            _AccountTile(
              icon: Icons.two_wheeler_rounded,
              title: 'طلب الصيانة النشط (#9284)',
              subtitle: 'متابعة وصول الأسطى أحمد الشاذلي',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TrackingScreen(),
                ),
              ),
            ),
            _AccountTile(
              icon: Icons.receipt_long_rounded,
              title: 'الفاتورة الأخيرة وشهادة الضمان',
              subtitle: 'فاتورة #MG-9284 — ضمان 14 يوماً',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const InvoiceRatingScreen(),
                ),
              ),
            ),
            _AccountTile(
              icon: Icons.logout_rounded,
              title: 'العودة لشاشة التسجيل',
              subtitle: 'تغيير رقم الهاتف أو المحافظة',
              isDestructive: true,
              onTap: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(
                  builder: (_) => const OnboardingScreen(),
                ),
                (route) => false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isDestructive;

  const _AccountTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.border),
        ),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          onTap: onTap,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isDestructive ? AppColors.dangerSoft : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Icon(
            icon,
            color: isDestructive ? AppColors.danger : AppColors.navy,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: isDestructive ? AppColors.danger : AppColors.textPrimary,
          ),
        ),
        subtitle: Text(subtitle, style: AppTextStyles.caption),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.textMuted),
      ),
    ),
    );
  }
}
