import '../board_page.dart';
import '../auth_api.dart';

import 'package:flutter/material.dart';

import '../../components/app_top_bar.dart';
import '../../components/community_post_card.dart';
import '../../components/primary_button.dart';
import '../../storage/app_storage.dart';
import '../../styles/global.dart';
import '../../utils/notifications.dart';
import '../service_detail_screen.dart';

/// Screen 8: Community Q&A ("Almujtama" - مغتربو المعادي — القاهرة).
class CommunityScreen extends StatefulWidget {
  final VoidCallback onProfileTap;

  const CommunityScreen({super.key, required this.onProfileTap});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  String _searchQuery = '';

  void _openAskQuestionSheet(AppStorage storage) {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String selectedCat = 'سكن وإيجارات';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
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
                  const Text(
                    'اسأل أهل الحي / سؤال جديد',
                    style: AppTextStyles.h3,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: ['سكن وإيجارات', 'صنايعية وفنيين', 'أفضل مطاعم']
                        .map((cat) {
                          final active = selectedCat == cat;
                          return ChoiceChip(
                            label: Text(cat),
                            selected: active,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setSheetState(() => selectedCat = cat),
                            selectedColor: AppColors.navy,
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              color: active
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                          );
                        })
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      hintText: 'عنوان سؤالك باختصار...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bodyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'اكتب التفاصيل لتصل لإجابة أدق من جيرانك...',
                    ),
                  ),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: 'نشر السؤال للمجتمع',
                    backgroundColor: AppColors.terracotta,
                    onPressed: () {
                      final title = titleCtrl.text.trim();
                      final body = bodyCtrl.text.trim();
                      if (title.isEmpty) {
                        AppNotifications.showToast(
                          context,
                          'اكتب عنوان السؤال أولاً',
                          isError: true,
                        );
                        return;
                      }
                      storage.addCommunityPost(
                        category: selectedCat,
                        title: title,
                        body: body.isEmpty ? title : body,
                      );
                      Navigator.pop(ctx);
                      AppNotifications.showToast(
                        context,
                        'تم نشر سؤالك في مجتمع ${storage.currentDistrict}',
                      );
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AuthApi.enabled) return BoardPage(onProfileTap: widget.onProfileTap);
    final storage = AppStorageScope.of(context);
    final posts = storage.filteredCommunityPosts.where((post) {
      if (_searchQuery.trim().isEmpty) return true;
      return post.questionTitle.contains(_searchQuery) ||
          post.body.contains(_searchQuery);
    }).toList();

    final filters = [
      ('الكل', Icons.verified_user_outlined),
      ('سكن وإيجارات', Icons.location_on_outlined),
      ('أفضل مطاعم', Icons.restaurant_outlined),
      ('صنايعية وفنيين', Icons.build_outlined),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(
        title: 'Almujtama',
        showShare: false,
        onBackTap: () {},
        onProfileTap: widget.onProfileTap,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Active Community Header Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.border),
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
                          color: AppColors.orangeSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.terracotta,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'المجتمع المحلي النشط',
                              style: AppTextStyles.caption,
                            ),
                            Text(
                              'مغتربو ${storage.currentDistrict} — ${storage.currentCity}',
                              style: AppTextStyles.h3,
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
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 7, color: AppColors.gold),
                            SizedBox(width: 4),
                            Text(
                              '1,240 متواجد',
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
                  const SizedBox(height: 12),

                  // Search field
                  TextField(
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText:
                          'ابحث في تجارب وأسئلة سكان ${storage.currentDistrict}..',
                      prefixIcon: const Icon(Icons.search_rounded, size: 19),
                      suffixIcon: const Icon(Icons.tune_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Ask Question CTA + Bookmark Icon
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: 'اسأل أهل الحي / سؤال جديد',
                          leadingIcon: Icons.add_circle_outline_rounded,
                          backgroundColor: AppColors.terracotta,
                          height: 46,
                          onPressed: () => _openAskQuestionSheet(storage),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => AppNotifications.showToast(
                          context,
                          'عرض الأسئلة المحفوظة في مفضلتك',
                        ),
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Icon(
                            Icons.bookmark_border_rounded,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Filter Pills
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final (label, icon) = filters[index];
                  final active = storage.selectedCommunityFilter == label;
                  return ChoiceChip(
                    avatar: Icon(
                      icon,
                      size: 15,
                      color: active ? Colors.white : AppColors.navy,
                    ),
                    label: Text(label),
                    selected: active,
                    showCheckmark: false,
                    onSelected: (_) => storage.setCommunityFilter(label),
                    selectedColor: AppColors.navyDark,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: active ? Colors.white : AppColors.textPrimary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      side: BorderSide(
                        color: active ? AppColors.navyDark : AppColors.border,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // Community Posts Feed
            ...posts.map((post) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CommunityPostCard(
                  post: post,
                  isUpvoted: storage.isPostUpvoted(post.id),
                  onUpvoteTap: () => storage.toggleUpvotePost(post.id),
                  onReplyTap: () => AppNotifications.showToast(
                    context,
                    'يمكنك إضافة ردك على "${post.authorName}" قريباً',
                  ),
                  onTechPhoneTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ServiceDetailScreen(),
                      ),
                    );
                  },
                ),
              );
            }),

            // Bottom Share Experience Dark Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.navyDark,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: const Icon(
                          Icons.workspace_premium_outlined,
                          color: AppColors.goldBright,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'شارك خبرتك وانصح وافداً جديداً',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'إجاباتك الصادقة تمنحك شارة "ابن البلد المعتمد" وتساعد آلاف الأسر والمغتربين في الاستقرار بأمان وطمأنينة.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11.5,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_outlined,
                        size: 14,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(width: 5),
                      const Expanded(
                        child: Text(
                          'شارة الثقة المعتمدة 2024',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                      FilledButton(
                        onPressed: () => _openAskQuestionSheet(storage),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.orangeAction,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                        ),
                        child: const Text(
                          'تصفح أسئلة تنتظر إجابتك',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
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
