import 'board_page.dart' show reportButton;

import 'package:flutter/material.dart';

import '../components/app_top_bar.dart';
import '../components/primary_button.dart';
import '../components/tip_banner.dart';
import '../core/session.dart';
import '../data/booking.dart';
import '../data/directory.dart';
import '../data/live_gui.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import '../utils/open_url.dart';
import 'app_layout.dart';
import 'booking_request_screen.dart';

/// Live-data version of the original Service Detail design.
/// Renders server records with the original layout, colors and spacing.
class LiveServiceDetailScreen extends StatefulWidget {
  final String kind;
  final String id;
  const LiveServiceDetailScreen({
    super.key,
    required this.kind,
    required this.id,
  });

  @override
  State<LiveServiceDetailScreen> createState() =>
      _LiveServiceDetailScreenState();
}

class _LiveServiceDetailScreenState extends State<LiveServiceDetailScreen> {
  DirectoryRepository? _repo;
  bool _ready = false;
  bool _busy = true;
  bool _saving = false;
  int _ticket = 0;
  String? _error;
  Json _item = {};
  List<Json> _reviews = [];
  String _role = '';
  bool _saved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      _ready = true;
      _repo = DirectoryRepository(SessionScope.of(context));
      _load();
    }
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = _repo!;
      final results = await Future.wait([
        repo.get('/directory/items/${widget.kind}/${widget.id}'),
        repo.get('/me'),
        if (widget.kind == 'provider')
          BookingRepository(repo.session)
              .read('/providers/${widget.id}/reviews'),
      ]);
      if (!mounted || ticket != _ticket) return;
      final item = results.first;
      final reviews = widget.kind == 'provider'
          ? records(results.last)
          : <Json>[];
      setState(() {
        _item = item;
        _role = liveText(results[1]['role']);
        _reviews = reviews;
        _saved = flagValue(item['saved']);
        _busy = false;
      });
    } catch (e) {
      if (mounted && ticket == _ticket) {
        setState(() {
          _busy = false;
          _error = ApiFailure.message(e);
        });
      }
    }
  }

  Future<void> _toggleSaved() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final next = !_saved;
      await _repo!.put('saved/${widget.kind}/${widget.id}', {'saved': next});
      if (mounted) {
        setState(() {
          _saved = next;
          _saving = false;
        });
        AppNotifications.showToast(
          context,
          next ? 'تمت الإضافة للمفضلة' : 'تمت الإزالة من المفضلة',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppNotifications.showToast(
          context,
          ApiFailure.message(e),
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: const AppTopBar(title: 'Service Detail', showShare: false),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _load,
                  child: const Text('إعادة التحميل'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final x = _item;
    final kind = widget.kind;
    final isProvider = kind == 'provider';
    final name = liveText(x['name']);
    final neighborhood = liveText(x['neighborhood']);
    final category = liveText(x['category']);
    final description = liveText(x['description']);
    final status = liveText(x['status']);
    final availability = liveText(x['availability']);
    final hours = liveText(x['hours']);
    final ratingText = liveInt(x['reviews']) > 0 ? liveText(x['rating']) : '';
    final reviews = liveText(x['reviews']);
    final feeText = liveFeeText(x);
    final services = isProvider ? records(x, 'services') : <Json>[];
    final placeModel = livePlace(x);
    final about = liveText(x['about']);
    final website = liveText(x['website']);
    final plusCode = liveText(x['plusCode']);
    final socialLinks = x['socialLinks'] is List
        ? [
            for (final s in x['socialLinks'] as List)
              if (liveText(s).trim().isNotEmpty) liveText(s).trim(),
          ]
        : const <String>[];
    final coverImage = isProvider ? '' : placeModel.imageUrl;
    final galleryImages = isProvider ? const <String>[] : placeModel.images;
    final mapsUrl = isProvider ? '' : placeModel.mapsUrl;
    final statusLabel = isProvider
        ? (moderationLabels[status] ?? status)
        : (moderationLabels[status] ?? status);
    final availabilityLabel = isProvider
        ? (availabilityLabels[availability] ?? 'غير محددة')
        : '';
    final topPill = isProvider
        ? '$availabilityLabel • ${statusLabel.isEmpty ? 'حالة غير محددة' : statusLabel}'
        : [
            if (statusLabel.isNotEmpty) statusLabel,
            if (hours.isNotEmpty) hours,
          ].join(' • ');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppTopBar(title: 'Service Detail', shareLabel: name),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                    fit: StackFit.expand,
                    children: [
                      if (coverImage.isNotEmpty)
                        Image.network(
                          coverImage,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Center(
                            child: Icon(
                              placeModel.thumbIcon,
                              size: 92,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                        )
                      else
                        Center(
                          child: Icon(
                            isProvider
                                ? Icons.plumbing_rounded
                                : placeModel.thumbIcon,
                            size: 92,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                      if (coverImage.isNotEmpty)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.35),
                                Colors.black.withValues(alpha: 0.1),
                                Colors.black.withValues(alpha: 0.55),
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        top: 12,
                        right: 14,
                        left: 60,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: AppColors.orangeAction,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    topPill.isEmpty ? 'تفاصيل' : topPill,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.navyDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 14,
                        child: InkWell(
                          onTap: _saving ? null : _toggleSaved,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _saved
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: AppColors.terracotta,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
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
                          child: Row(
                            children: [
                              const Icon(
                                Icons.category_outlined,
                                size: 13,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                category.isEmpty
                                    ? (isProvider ? 'فنّي' : 'مكان')
                                    : category,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (neighborhood.isNotEmpty)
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
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              neighborhood,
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
                              child: Icon(
                                isProvider
                                    ? Icons.engineering_rounded
                                    : placeModel.thumbIcon,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: AppTextStyles.h2,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (category.isNotEmpty) category,
                                      if (neighborhood.isNotEmpty) neighborhood,
                                    ].join(' • '),
                                    style: AppTextStyles.bodySecondary,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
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
                            _LiveBadge(
                              icon: Icons.verified_outlined,
                              label: statusLabel.isEmpty
                                  ? 'حالة غير محددة'
                                  : statusLabel,
                              bg: AppColors.infoSoft,
                              color: AppColors.navy,
                            ),
                            if (isProvider)
                              _LiveBadge(
                                icon: Icons.schedule_outlined,
                                label: availabilityLabel,
                                bg: AppColors.surfaceMuted,
                                color: AppColors.textPrimary,
                              ),
                            if (!isProvider && hours.isNotEmpty)
                              _LiveBadge(
                                icon: Icons.access_time_rounded,
                                label: hours,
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
                  Row(
                    children: [
                      Expanded(
                        child: _LiveStatTile(
                          icon: Icons.star_rounded,
                          iconColor: AppColors.gold,
                          iconBg: AppColors.goldSoft,
                          value: ratingText.isEmpty ? '—' : ratingText,
                          subtitle: reviews.isEmpty
                              ? 'لا توجد بيانات'
                              : '$reviews تقييم',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _LiveStatTile(
                          icon: isProvider
                              ? Icons.payments_outlined
                              : Icons.verified_outlined,
                          iconColor: AppColors.terracotta,
                          iconBg: AppColors.orangeSoft,
                          value: isProvider
                              ? (feeText.isEmpty ? '—' : '$feeText ج.م')
                              : (statusLabel.isEmpty ? '—' : statusLabel),
                          subtitle: isProvider
                              ? 'معاينة وفحص دقيق'
                              : 'حالة التوثيق',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _LiveStatTile(
                          icon: Icons.location_on_outlined,
                          iconColor: AppColors.navy,
                          iconBg: AppColors.infoSoft,
                          value: isProvider
                              ? availabilityLabel
                              : (hours.isEmpty ? '—' : hours),
                          subtitle: isProvider ? 'حالة التوفر' : 'ساعات العمل',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AdaptiveLine(
                    children: [
                      Expanded(
                        flex: 3,
                        child: PrimaryButton(
                          label: isProvider ? 'طلب معاينة' : 'الموقع',
                          leadingIcon: isProvider
                              ? Icons.bolt_rounded
                              : Icons.location_on_outlined,
                          backgroundColor: AppColors.orangeAction,
                          onPressed: () {
                            if (isProvider && _role == 'user') {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => BookingRequestScreen(
                                    providerId: widget.id,
                                    providerName: name,
                                  ),
                                ),
                              );
                            } else if (isProvider) {
                              AppNotifications.showToast(
                                context,
                                'الحجز متاح لحساب المستخدم فقط',
                              );
                            } else if (mapsUrl.isNotEmpty) {
                              openExternalLink(
                                context,
                                mapsUrl,
                                failMessage: 'تعذر فتح الموقع على خرائط جوجل',
                              );
                            } else {
                              AppNotifications.showToast(
                                context,
                                '${liveText(x['lat'])} ، ${liveText(x['lon'])}',
                                icon: Icons.place_outlined,
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const TipBanner(
                    title: 'سلامتك أولاً',
                    body: 'استخدم التطبيق لتسجيل الطلبات والبلاغات. الدفع هنا محاكاة فقط ولا يتطلب تحويل أموال.',
                    icon: Icons.verified_user_outlined,
                    iconBg: AppColors.gold,
                    iconColor: Colors.white,
                    backgroundColor: AppColors.goldSoft,
                    borderColor: AppColors.goldBorder,
                  ),
                  const SizedBox(height: 16),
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
                        AdaptiveLine(
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 19,
                              color: AppColors.terracotta,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isProvider
                                    ? 'الخدمات وقائمة الأسعار'
                                    : 'تفاصيل المكان',
                                style: AppTextStyles.h3,
                              ),
                            ),
                            Text(
                              isProvider
                                  ? 'تسعير استرشادي شفاف'
                                  : 'بيانات الدليل',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (isProvider) ...[
                          if (services.isEmpty)
                            const Text(
                              'لا توجد خدمات مسجلة حالياً.',
                              style: AppTextStyles.bodySecondary,
                            ),
                          ...services.map((s) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceWarm,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              child: AdaptiveLine(
                                children: [
                                  const Icon(
                                    Icons.handyman_outlined,
                                    size: 19,
                                    color: AppColors.navy,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      liveText(s['name']),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${liveText(s['price'])} ج.م',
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
                          if (description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              description,
                              style: AppTextStyles.bodySecondary,
                            ),
                          ],
                        ] else ...[
                          if (about.isNotEmpty)
                            _LiveRow(
                              icon: Icons.info_outline_rounded,
                              text: about,
                            ),
                          _LiveRow(
                            icon: Icons.description_outlined,
                            text: description.isEmpty
                                ? 'لا يوجد عنوان مسجل.'
                                : 'العنوان: $description',
                          ),
                          if (hours.isNotEmpty)
                            _LiveRow(
                              icon: Icons.access_time_rounded,
                              text: 'ساعات العمل: $hours',
                            ),
                          if (neighborhood.isNotEmpty)
                            _LiveRow(
                              icon: Icons.location_city_outlined,
                              text: 'الحي: $neighborhood',
                            ),
                          if (plusCode.isNotEmpty)
                            _LiveRow(
                              icon: Icons.qr_code_2_rounded,
                              text: 'Plus Code: $plusCode',
                            ),
                          if (mapsUrl.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                onTap: () => openExternalLink(
                                  context,
                                  mapsUrl,
                                  failMessage: 'تعذر فتح الموقع على خرائط جوجل',
                                ),
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 18,
                                        color: AppColors.terracotta,
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'الموقع',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.terracotta,
                                          decoration: TextDecoration.underline,
                                          decorationColor: AppColors.terracotta,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        '(فتح على خرائط جوجل)',
                                        style: AppTextStyles.caption,
                                      ),
                                      const Spacer(),
                                      const Icon(
                                        Icons.open_in_new_rounded,
                                        size: 15,
                                        color: AppColors.terracotta,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            _LiveRow(
                              icon: Icons.my_location_rounded,
                              text:
                                  'الإحداثيات: ${liveText(x['lat'])} ، ${liveText(x['lon'])}',
                            ),
                          if (website.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                onTap: () => openExternalLink(
                                  context,
                                  website,
                                  failMessage: 'تعذر فتح الموقع الإلكتروني',
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.language_rounded,
                                      size: 18,
                                      color: AppColors.navy,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'الموقع الإلكتروني: $website',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.navy,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (socialLinks.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (final link in socialLinks)
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 15,
                                    ),
                                    label: Text(
                                      link.contains('facebook')
                                          ? 'فيسبوك'
                                          : link.contains('instagram')
                                          ? 'إنستجرام'
                                          : 'صفحة التواصل',
                                    ),
                                    onPressed: () =>
                                        openExternalLink(context, link),
                                  ),
                              ],
                            ),
                          if (galleryImages.length > 1) ...[
                            const SizedBox(height: 12),
                            const Text(
                              'صور المكان',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 110,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: galleryImages.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (_, index) => ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  child: Image.network(
                                    galleryImages[index],
                                    width: 148,
                                    height: 110,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 148,
                                      height: 110,
                                      color: AppColors.surfaceMuted,
                                      child: Icon(
                                        placeModel.thumbIcon,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  if (isProvider) ...[
                    const SizedBox(height: 14),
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
                                '${ratingText.isEmpty ? '—' : ratingText} من 5',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_reviews.isEmpty)
                            const Text(
                              'لا توجد تقييمات موثقة بعد.',
                              style: AppTextStyles.bodySecondary,
                            )
                          else
                            ..._reviews.take(3).map((review) {
                              final r = reviewFrom(review);
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceWarm,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (review['id'] != null)
                                      reportButton(
                                        context,
                                        'review',
                                        liveText(review['id']),
                                      ),
                                    AdaptiveLine(
                                      children: [
                                        const CircleAvatar(
                                          radius: 17,
                                          backgroundColor: AppColors.infoSoft,
                                          child: Icon(
                                            Icons.person_rounded,
                                            size: 18,
                                            color: AppColors.navy,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                r.authorName,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              Text(
                                                r.timeAgo,
                                                style: AppTextStyles.caption,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          children: List.generate(
                                            5,
                                            (i) => Icon(
                                              Icons.star_rounded,
                                              size: 13,
                                              color: i < r.rating.round()
                                                  ? AppColors.gold
                                                  : AppColors.border,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (r.comment.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        r.comment,
                                        style: AppTextStyles.body.copyWith(
                                          height: 1.5,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                  reportButton(context, widget.kind, widget.id),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bg;
  final Color color;
  const _LiveBadge({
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
      child: AdaptiveLine(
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

class _LiveStatTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String value;
  final String subtitle;
  const _LiveStatTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.value,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}

class _LiveRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _LiveRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarm,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.navy),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppTextStyles.body)),
        ],
      ),
    );
  }
}
