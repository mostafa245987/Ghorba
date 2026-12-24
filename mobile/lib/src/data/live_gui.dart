import 'package:flutter/material.dart';

import '../core/session.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';

/// Maps live API records into the original GUI component models so the
/// original design stays intact while every value comes from the server.

String liveText(Object? value) => value == null ? '' : '$value';

double liveNumber(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? fallback;

int liveInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

const availabilityLabels = {
  'available': 'متاح',
  'busy': 'مشغول',
  'offline': 'غير متاح',
};

const moderationLabels = {
  'approved': 'معتمد',
  'pending': 'قيد المراجعة',
  'rejected': 'مرفوض',
  'suspended': 'موقوف',
  'verified': 'مكان موثّق',
  'unverified': 'مكان غير موثّق',
};

String liveFeeText(Json x) => liveText(x['fee']);

String liveProviderMeta(Json x) {
  final availability = liveText(x['availability']);
  return availabilityLabels[availability] ?? 'غير محددة';
}

String liveDistance(Object? meters) {
  if (meters == null) return '';
  final value = liveNumber(meters, -1);
  if (value < 0) return '';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)} كم';
  return '${value.round()} متر';
}

class _CatStyle {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Color thumbColor;
  final String subtitle;
  const _CatStyle(
    this.icon,
    this.iconBg,
    this.iconColor,
    this.thumbColor,
    this.subtitle,
  );
}

_CatStyle _style(String name, String kind) {
  final n = name.toLowerCase();
  if (n.contains('مطاعم') || n.contains('كافيه') || n.contains('restaurant')) {
    return const _CatStyle(
      Icons.restaurant,
      Color(0xFFFDE8E4),
      AppColors.terracotta,
      Color(0xFFB83B0B),
      'أماكن',
    );
  }
  if (n.contains('مستشف') || n.contains('عياد') || n.contains('hospital')) {
    return const _CatStyle(
      Icons.local_hospital_outlined,
      Color(0xFFFEE8E8),
      Color(0xFFB91C1C),
      Color(0xFF7F1D1D),
      'صحة',
    );
  }
  if (n.contains('صيدل') || n.contains('pharmac')) {
    return const _CatStyle(
      Icons.medication_outlined,
      Color(0xFFE6F0FC),
      Color(0xFF1D4ED8),
      Color(0xFF0E4D3B),
      'صيدليات',
    );
  }
  if (n.contains('سوبر') || n.contains('سوق') || n.contains('super')) {
    return const _CatStyle(
      Icons.shopping_cart_outlined,
      Color(0xFFFFF5D6),
      Color(0xFFB45309),
      Color(0xFF1E3A5F),
      'بقالة وتموين',
    );
  }
  if (n.contains('صنايع') || n.contains('فني') || n.contains('techn')) {
    return const _CatStyle(
      Icons.handyman_outlined,
      Color(0xFFEBF1F5),
      AppColors.navy,
      AppColors.navy,
      'خدمات',
    );
  }
  if (n.contains('سكن') || n.contains('إيجار') || n.contains('housing')) {
    return const _CatStyle(
      Icons.apartment_outlined,
      Color(0xFFFDF0E6),
      Color(0xFFC2410C),
      Color(0xFF284B63),
      'غرف وشقق',
    );
  }
  return _CatStyle(
    kind == 'provider_service'
        ? Icons.handyman_outlined
        : Icons.storefront_outlined,
    AppColors.infoSoft,
    AppColors.navy,
    AppColors.navy,
    kind == 'provider_service' ? 'خدمات' : 'أماكن',
  );
}

List<ServiceCategory> liveCategories(List<Json> rows) => [
  for (final row in rows)
    () {
      final name = liveText(row['name']);
      final kind = liveText(row['kind']);
      final s = _style(name, kind);
      return ServiceCategory(
        id: liveText(row['id']),
        title: name,
        subtitle: s.subtitle,
        icon: s.icon,
        iconBg: s.iconBg,
        iconColor: s.iconColor,
      );
    }(),
];

NearbyPlace livePlace(Json x) {
  final name = liveText(x['name']);
  final category = liveText(x['category']);
  final kind = liveText(x['kind']);
  final s = _style(category, kind);
  final status = liveText(x['status']);
  final hours = liveText(x['hours']);
  final distance = liveDistance(x['distance']);
  final pill = hours.isNotEmpty && hours.length <= 22
      ? hours
      : moderationLabels[status] ?? (category.isEmpty ? 'مكان' : category);
  return NearbyPlace(
    id: liveText(x['id']),
    name: name,
    categoryId: liveText(x['categoryId']),
    badgeText: category.isEmpty ? 'مكان' : category,
    badgeBg: AppColors.navy,
    badgeTextColor: Colors.white,
    statusPill: pill,
    statusIcon: hours.isNotEmpty
        ? Icons.access_time_filled
        : status == 'verified'
        ? Icons.verified_outlined
        : Icons.info_outline,
    distanceText: distance.isEmpty ? liveText(x['neighborhood']) : distance,
    rating: liveInt(x['reviews']) > 0
        ? double.tryParse(liveText(x['rating']))
        : null,
    reviewsCount: int.tryParse(liveText(x['reviews'])),
    actionLabel: 'التفاصيل',
    actionIcon: Icons.info_outline,
    thumbColor: s.thumbColor,
    thumbIcon: s.icon,
    phone: '',
    address: liveText(x['description']),
  );
}

TechnicianReview reviewFrom(Json? review) {
  if (review == null) {
    return const TechnicianReview(
      authorName: 'مستخدم',
      authorBadge: '',
      serviceTitle: 'خدمات',
      comment: '',
      timeAgo: '',
      rating: 0,
    );
  }
  final created = liveText(review['created']);
  return TechnicianReview(
    authorName: 'مستخدم',
    authorBadge: '',
    serviceTitle: 'خدمات',
    comment: liveText(review['comment']),
    timeAgo: created.length >= 10 ? created.substring(0, 10) : created,
    rating: liveNumber(review['rating']),
  );
}

TechnicianProfile liveTechnician(
  Json x, {
  List<Json> services = const [],
  Json? review,
}) {
  final distance = liveDistance(x['distance']);
  final neighborhood = liveText(x['neighborhood']);
  final category = liveText(x['category']);
  return TechnicianProfile(
    id: liveText(x['id']),
    name: liveText(x['name']),
    specialty: [
      if (category.isNotEmpty) category,
      if (neighborhood.isNotEmpty) neighborhood,
    ].join(' • '),
    badgeDistrict: neighborhood.isEmpty ? 'مقدم خدمة معتمد' : neighborhood,
    rating: liveInt(x['reviews']) > 0
        ? double.tryParse(liveText(x['rating']))
        : null,
    jobsCount: null,
    reviewsCount: int.tryParse(liveText(x['reviews'])),
    // No arrival ETA is returned by the API, so it stays unavailable.
    etaMinutes: '',
    distanceMeters: distance.isEmpty ? neighborhood : distance,
    inspectionFee: x['fee']?.toString(),
    // Experience years are not provided by the API and stay unknown.
    experienceYears: null,
    phone: '',
    instaPayHandle: '',
    securityCode: '',
    priceList: [
      for (final s in services)
        ServicePriceItem(
          title: liveText(s['name']),
          subtitle: 'خدمة',
          priceEgp: null,
          priceText: liveText(s['price']),
          icon: Icons.handyman_outlined,
        ),
    ],
    featuredReview: reviewFrom(review),
  );
}

String itemSubtitle(Json x) => [
  liveText(x['category']),
  liveText(x['neighborhood']),
].where((s) => s.isNotEmpty).join(' • ');

String itemSaved(Json x) => flagValue(x['saved']) ? '1' : '0';

bool flagValue(Object? v) => v == 1 || v == '1' || v == true;
