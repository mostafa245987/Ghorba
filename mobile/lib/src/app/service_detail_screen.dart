import 'package:flutter/material.dart';

import '../components/app_top_bar.dart';
import '../components/primary_button.dart';
import '../components/tip_banner.dart';
import '../storage/app_storage.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import 'auth_api.dart';
import 'booking_request_screen.dart';
import 'live_service_detail.dart';

/// Screen 7: Technician / Service Detail ("الأسطى أحمد الشاذلي").
class ServiceDetailScreen extends StatelessWidget {
  final String? kind;
  final String? id;
  const ServiceDetailScreen({super.key, this.kind, this.id});

  @override
  Widget build(BuildContext context) {
    if (AuthApi.enabled) {
      return LiveServiceDetailScreen(kind: kind ?? 'provider', id: id ?? '');
    }
    final storage = AppStorageScope.of(context);
    const tech = MockData.primaryTechnician;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(title: 'Service Detail', shareLabel: tech.name),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Banner Photo / Workshop Illustration
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 210,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color(0xFF8C4A27),
                        Color(0xFF3E2723),
                        Color(0xFF0A3954),
                      ],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Icon(
                          Icons.plumbing_rounded,
                          size: 92,
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      // Top status pill
                      Positioned(
                        top: 12,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 8,
                                color: AppColors.orangeAction,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'مفتوح الآن • خدمة طوارئ ٢٤/٧',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navyDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Top-left Favorite Heart
                      Positioned(
                        top: 12,
                        left: 14,
                        child: InkWell(
                          onTap: () {
                            storage.toggleTechnicianFavorite();
                            AppNotifications.showToast(
                              context,
                              storage.isTechnicianFavorited
                                  ? 'تمت إضافة ${tech.name} للمفضلة'
                                  : 'تمت الإزالة من المفضلة',
                            );
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              storage.isTechnicianFavorited
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: AppColors.terracotta,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      // Bottom tags over hero
                      Positioned(
                        bottom: 36,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.navyDark.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 13,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                '١٤ صورة ميدانية موثقة',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 36,
                        left: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.orangeAction,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            tech.badgeDistrict,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Overlapping Profile Card
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 182, 16, 0),
                  child: Container(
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
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: AppColors.navy,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              child: const Icon(
                                Icons.engineering_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tech.name, style: AppTextStyles.h2),
                                  const SizedBox(height: 2),
                                  Text(
                                    tech.specialty,
                                    style: AppTextStyles.bodySecondary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            const _TrustBadge(
                              icon: Icons.verified_outlined,
                              label: 'موثق رسمياً مع مغترب',
                              bg: AppColors.infoSoft,
                              color: AppColors.navy,
                            ),
                            const _TrustBadge(
                              icon: Icons.shield_outlined,
                              label: 'سجل جنائي نظيف معتمد',
                              bg: AppColors.surfaceMuted,
                              color: AppColors.textPrimary,
                            ),
                            _TrustBadge(
                              icon: Icons.workspace_premium_outlined,
                              label: 'خبرة ${tech.experienceYears} سنة',
                              bg: AppColors.orangeSoft,
                              color: AppColors.terracotta,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 3 Quick Stat Tiles
                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(
                          icon: Icons.star_rounded,
                          iconColor: AppColors.gold,
                          iconBg: AppColors.goldSoft,
                          value: '${tech.rating}',
                          subtitle: '${tech.reviewsCount} تقييم معتمد',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatTile(
                          icon: Icons.payments_outlined,
                          iconColor: AppColors.terracotta,
                          iconBg: AppColors.orangeSoft,
                          value: '${tech.inspectionFee} ج.م',
                          subtitle: 'معاينة وفحص دقيق',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatTile(
                          icon: Icons.access_time_rounded,
                          iconColor: AppColors.navy,
                          iconBg: AppColors.infoSoft,
                          value: tech.etaMinutes,
                          subtitle: 'على بعد ${tech.distanceMeters}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Action Buttons Row (Book Now + Call)
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: PrimaryButton(
                          label: 'طلب معاينة فورية الآن',
                          leadingIcon: Icons.bolt_rounded,
                          backgroundColor: AppColors.orangeAction,
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const BookingRequestScreen(),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 1,
                        child: SizedBox(
                          height: 50,
                          child: FilledButton(
                            onPressed: () => AppNotifications.showToast(
                              context,
                              'رقم ${tech.name}: ${tech.phone}',
                              icon: Icons.call_outlined,
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.navyDark,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.call_outlined, size: 17),
                                Text('اتصال', style: TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Warranty Charter Banner
                  const TipBanner(
                    title: 'ميثاق وضمان مغترب الشامل',
                    body: 'جميع أعمال الصيانة مشمولة بضمان تجربة مجاني لمدة ١٤ يوماً. السعر ثابت بالفاتورة الرقمية عبر التطبيق وممنوع فرض أي إكراميات إجبارية.',
                    icon: Icons.verified_user_outlined,
                    iconBg: AppColors.gold,
                    iconColor: Colors.white,
                    backgroundColor: AppColors.goldSoft,
                    borderColor: AppColors.goldBorder,
                  ),
                  const SizedBox(height: 16),

                  // Services & Price List Card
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
                        const Row(
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 19,
                              color: AppColors.terracotta,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'الخدمات وقائمة الأسعار',
                                style: AppTextStyles.h3,
                              ),
                            ),
                            Text(
                              'تسعير استرشادي شفاف',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...tech.priceList.map((item) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWarm,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  item.icon,
                                  size: 19,
                                  color: AppColors.navy,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        item.subtitle,
                                        style: AppTextStyles.caption,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${item.priceEgp} ج.م',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.terracotta,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 4),
                        const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 14,
                              color: AppColors.textMuted,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'تشمل التكلفة الأيدي العاملة فقط ولا تشمل قطع الغيار المستبدلة.',
                                style: AppTextStyles.caption,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Before & After Portfolio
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
                        const Row(
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              size: 19,
                              color: AppColors.terracotta,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'معرض الأعمال (قبل وبعد)',
                                style: AppTextStyles.h3,
                              ),
                            ),
                            Text('عرض الكل (٨)', style: AppTextStyles.caption),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: const [
                            Expanded(
                              child: _PortfolioThumb(
                                label: 'قبل الإصلاح',
                                badgeColor: AppColors.navyDark,
                                bgColor: Color(0xFF6B705C),
                                icon: Icons.water_damage_outlined,
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: _PortfolioThumb(
                                label: 'بعد المعالجة ✓',
                                badgeColor: AppColors.terracotta,
                                bgColor: Color(0xFFDDB892),
                                icon: Icons.verified_rounded,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWarm,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'تجديد شبكة حمام رئيسي كاملة',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'شارع التحرير، الدقي • نفذت منذ ٥ أيام',
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Verified Reviews Card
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
                                'تجارب المغتربين الموثقة',
                                style: AppTextStyles.h3,
                              ),
                            ),
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${tech.rating} من 5',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 17,
                                    backgroundColor: AppColors.infoSoft,
                                    child: Text(
                                      tech
                                          .featuredReview
                                          .authorName
                                          .characters
                                          .first,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              tech.featuredReview.authorName,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors.surface,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                tech.featuredReview.authorBadge,
                                                style: const TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          tech.featuredReview.serviceTitle,
                                          style: AppTextStyles.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    children: List.generate(
                                      5,
                                      (_) => const Icon(
                                        Icons.star_rounded,
                                        size: 13,
                                        color: AppColors.gold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                tech.featuredReview.comment,
                                style: AppTextStyles.body.copyWith(height: 1.5),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Text(
                                    'تمت الخدمة عبر مغترب • فحص متكامل',
                                    style: AppTextStyles.caption,
                                  ),
                                  const Spacer(),
                                  Text(
                                    tech.featuredReview.timeAgo,
                                    style: AppTextStyles.caption,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Pricing Support Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.support_agent_rounded,
                          color: AppColors.navy,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'هل تواجه أي استفسار حول التسعير؟',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'فريق خدمة مجتمع مغترب متواجد لمساعدتك لحظياً',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () =>
                              AppNotifications.showSupportSheet(context),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppColors.surface,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                          ),
                          child: const Text(
                            'تحدث معنا',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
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
    );
  }
}

class _TrustBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bg;
  final Color color;

  const _TrustBadge({
    required this.icon,
    required this.label,
    required this.bg,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String value;
  final String subtitle;

  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.value,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}

class _PortfolioThumb extends StatelessWidget {
  final String label;
  final Color badgeColor;
  final Color bgColor;
  final IconData icon;

  const _PortfolioThumb({
    required this.label,
    required this.badgeColor,
    required this.bgColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Stack(
        children: [
          Center(
            child: Icon(
              icon,
              size: 42,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          Positioned(
            bottom: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
