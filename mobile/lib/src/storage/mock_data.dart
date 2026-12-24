import 'package:flutter/material.dart';

import '../styles/global.dart';
import 'aswan_places.dart';

class ServiceCategory {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  const ServiceCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });
}

class NearbyPlace {
  final String id;
  final String name;
  final String categoryId;
  final String governorate;
  final String badgeText;
  final Color badgeBg;
  final Color badgeTextColor;
  final String statusPill;
  final IconData statusIcon;
  final String distanceText;
  final double? rating;
  final int? reviewsCount;
  final String actionLabel;
  final IconData actionIcon;
  final Color thumbColor;
  final IconData thumbIcon;
  final String phone;
  final String address;
  final String imageUrl;
  final List<String> images;
  final String mapsUrl;
  final String about;
  final String website;

  const NearbyPlace({
    required this.id,
    required this.name,
    required this.categoryId,
    this.governorate = 'القاهرة',
    required this.badgeText,
    required this.badgeBg,
    required this.badgeTextColor,
    required this.statusPill,
    required this.statusIcon,
    required this.distanceText,
    required this.rating,
    required this.reviewsCount,
    required this.actionLabel,
    required this.actionIcon,
    required this.thumbColor,
    required this.thumbIcon,
    required this.phone,
    required this.address,
    this.imageUrl = '',
    this.images = const [],
    this.mapsUrl = '',
    this.about = '',
    this.website = '',
  });
}

class ServicePriceItem {
  final String title;
  final String subtitle;
  final int? priceEgp;
  final IconData icon;

  /// Exact server price string when present, so decimal EGP values are kept.
  final String? priceText;

  const ServicePriceItem({
    required this.title,
    required this.subtitle,
    required this.priceEgp,
    required this.icon,
    this.priceText,
  });

  String get displayPrice => priceText ?? priceEgp?.toString() ?? '—';
}

class TechnicianReview {
  final String authorName;
  final String authorBadge;
  final String serviceTitle;
  final String comment;
  final String timeAgo;
  final double rating;

  const TechnicianReview({
    required this.authorName,
    required this.authorBadge,
    required this.serviceTitle,
    required this.comment,
    required this.timeAgo,
    required this.rating,
  });
}

class TechnicianProfile {
  final String id;
  final String name;
  final String specialty;
  final String badgeDistrict;
  final double? rating;
  final int? jobsCount;
  final int? reviewsCount;
  final String etaMinutes;
  final String distanceMeters;
  final String? inspectionFee;
  final int? experienceYears;
  final String phone;
  final String instaPayHandle;
  final String securityCode;
  final List<ServicePriceItem> priceList;
  final TechnicianReview featuredReview;

  const TechnicianProfile({
    required this.id,
    required this.name,
    required this.specialty,
    required this.badgeDistrict,
    required this.rating,
    required this.jobsCount,
    required this.reviewsCount,
    required this.etaMinutes,
    required this.distanceMeters,
    required this.inspectionFee,
    required this.experienceYears,
    required this.phone,
    required this.instaPayHandle,
    required this.securityCode,
    required this.priceList,
    required this.featuredReview,
  });
}

class ChecklistTask {
  final String id;
  final String title;
  final bool initialDone;
  final bool isRequired;

  const ChecklistTask({
    required this.id,
    required this.title,
    required this.initialDone,
    this.isRequired = false,
  });
}

class LocalTipItem {
  final int number;
  final String title;
  final String description;

  const LocalTipItem({
    required this.number,
    required this.title,
    required this.description,
  });
}

class CommunityPost {
  final String id;
  final String category;
  final String authorName;
  final String authorMeta;
  final String? authorBadge;
  final String timeAgo;
  final String questionTitle;
  final String body;
  final bool isPinned;
  final String? answerAuthor;
  final String? answerAuthorMeta;
  final String? answerBody;
  final int helpfulCount;
  final int repliesCount;
  final String? linkedTechName;
  final String? linkedTechRating;
  final String? linkedPlaceTitle;
  final String? linkedPlaceSubtitle;

  const CommunityPost({
    required this.id,
    required this.category,
    required this.authorName,
    required this.authorMeta,
    this.authorBadge,
    required this.timeAgo,
    required this.questionTitle,
    required this.body,
    this.isPinned = false,
    this.answerAuthor,
    this.answerAuthorMeta,
    this.answerBody,
    required this.helpfulCount,
    required this.repliesCount,
    this.linkedTechName,
    this.linkedTechRating,
    this.linkedPlaceTitle,
    this.linkedPlaceSubtitle,
  });

  CommunityPost copyWith({int? helpfulCount, int? repliesCount}) {
    return CommunityPost(
      id: id,
      category: category,
      authorName: authorName,
      authorMeta: authorMeta,
      authorBadge: authorBadge,
      timeAgo: timeAgo,
      questionTitle: questionTitle,
      body: body,
      isPinned: isPinned,
      answerAuthor: answerAuthor,
      answerAuthorMeta: answerAuthorMeta,
      answerBody: answerBody,
      helpfulCount: helpfulCount ?? this.helpfulCount,
      repliesCount: repliesCount ?? this.repliesCount,
      linkedTechName: linkedTechName,
      linkedTechRating: linkedTechRating,
      linkedPlaceTitle: linkedPlaceTitle,
      linkedPlaceSubtitle: linkedPlaceSubtitle,
    );
  }
}

class InvoiceLineItem {
  final String title;
  final String subtitle;
  final int amountEgp;
  final bool isDiscount;
  final bool hasReceiptBadge;

  const InvoiceLineItem({
    required this.title,
    required this.subtitle,
    required this.amountEgp,
    this.isDiscount = false,
    this.hasReceiptBadge = false,
  });
}

abstract final class MockData {
  static const List<String> governorates = [
    'القاهرة — المعادي',
    'أسوان — المحطة',
    'أسوان — العقاد',
    'أسوان — أطلس',
    'أسوان — السيل',
    'أسوان — النفق',
    'أسوان — فريال وشارع الفنادق',
    'أسوان — وسط أسوان',
    'الجيزة — الدقي',
    'القاهرة — مدينة نصر',
    'الإسكندرية — سموحة',
    'أسيوط — حي شرق',
    'المنصورة — حي الجامعة',
  ];

  static List<NearbyPlace> nearbyPlacesFor(String city) {
    if (city == 'أسوان') return aswanNearbyPlaces;
    return nearbyPlaces;
  }

  static List<ServiceCategory> categoriesFor(String city) {
    if (city == 'أسوان') return [...categories, ...aswanExtraCategories];
    return categories;
  }

  static const List<ServiceCategory> aswanExtraCategories = [
    ServiceCategory(
      id: 'banks',
      title: 'بنوك وخدمات مالية',
      subtitle: 'فروع أسوان',
      icon: Icons.account_balance_outlined,
      iconBg: Color(0xFFE6F0FC),
      iconColor: Color(0xFF1D4ED8),
    ),
    ServiceCategory(
      id: 'fitness',
      title: 'رياضة ولياقة',
      subtitle: 'صالات رياضية',
      icon: Icons.fitness_center_outlined,
      iconBg: Color(0xFFF3E8FF),
      iconColor: Color(0xFF7E22CE),
    ),
  ];

  static const List<ServiceCategory> categories = [
    ServiceCategory(
      id: 'restaurants',
      title: 'مطاعم وكافيهات',
      subtitle: '١٤+ مكان',
      icon: Icons.restaurant,
      iconBg: Color(0xFFFDE8E4),
      iconColor: AppColors.terracotta,
    ),
    ServiceCategory(
      id: 'hospitals',
      title: 'مستشفيات وعيادات',
      subtitle: 'طوارئ ٢٤ س',
      icon: Icons.local_hospital_outlined,
      iconBg: Color(0xFFFEE8E8),
      iconColor: Color(0xFFB91C1C),
    ),
    ServiceCategory(
      id: 'pharmacies',
      title: 'صيدليات ٢٤ س',
      subtitle: 'توصيل سريع',
      icon: Icons.medication_outlined,
      iconBg: Color(0xFFE6F0FC),
      iconColor: Color(0xFF1D4ED8),
    ),
    ServiceCategory(
      id: 'supermarket',
      title: 'سوبرماركت',
      subtitle: 'بقالة وتموين',
      icon: Icons.shopping_cart_outlined,
      iconBg: Color(0xFFFFF5D6),
      iconColor: Color(0xFFB45309),
    ),
    ServiceCategory(
      id: 'technicians',
      title: 'صنايعية وفنيين',
      subtitle: 'تقييم موثق',
      icon: Icons.handyman_outlined,
      iconBg: Color(0xFFEBF1F5),
      iconColor: AppColors.navy,
    ),
    ServiceCategory(
      id: 'housing',
      title: 'سكن وإيجار',
      subtitle: 'غرف وشقق',
      icon: Icons.apartment_outlined,
      iconBg: Color(0xFFFDF0E6),
      iconColor: Color(0xFFC2410C),
    ),
  ];

  static const List<NearbyPlace> nearbyPlaces = [
    NearbyPlace(
      id: 'el_ezaby',
      name: 'صيدليات العزبي — فرع شارع ٩',
      categoryId: 'pharmacies',
      badgeText: 'صيدلية',
      badgeBg: Color(0xFF15803D),
      badgeTextColor: Colors.white,
      statusPill: 'مفتوح ٢٤ ساعة',
      statusIcon: Icons.access_time_filled,
      distanceText: '١٥٠ متر',
      rating: 4.8,
      reviewsCount: 52,
      actionLabel: 'الاتصال السريع',
      actionIcon: Icons.call_outlined,
      thumbColor: Color(0xFF0E4D3B),
      thumbIcon: Icons.local_pharmacy,
      phone: '19600',
      address: 'شارع 9 الرئيسي، أمام محطة مترو المعادي',
    ),
    NearbyPlace(
      id: 'koshary_tahrir',
      name: 'كشري التحرير — ميدان الحرية',
      categoryId: 'restaurants',
      badgeText: 'أكلات شعبية',
      badgeBg: Color(0xFFB83B0B),
      badgeTextColor: Colors.white,
      statusPill: 'جلسات عائلية وتيك أواي',
      statusIcon: Icons.storefront_outlined,
      distanceText: '٨٠ متر',
      rating: 4.7,
      reviewsCount: 124,
      actionLabel: 'الاتجاهات',
      actionIcon: Icons.directions_outlined,
      thumbColor: Color(0xFF7C2D12),
      thumbIcon: Icons.rice_bowl,
      phone: '19719',
      address: 'ميدان الحرية، المعادي، القاهرة',
    ),
    NearbyPlace(
      id: 'seoudi_market',
      name: 'سوبرماركت سعودي — المعادي',
      categoryId: 'supermarket',
      badgeText: 'بقالة',
      badgeBg: Color(0xFFB45309),
      badgeTextColor: Colors.white,
      statusPill: 'توصيل خلال 30 دقيقة',
      statusIcon: Icons.delivery_dining_outlined,
      distanceText: '٣٢٠ متر',
      rating: 4.6,
      reviewsCount: 89,
      actionLabel: 'الاتصال السريع',
      actionIcon: Icons.call_outlined,
      thumbColor: Color(0xFF1E3A5F),
      thumbIcon: Icons.shopping_bag,
      phone: '19226',
      address: 'شارع النصر، المعادي الجديدة',
    ),
    NearbyPlace(
      id: 'maadi_hospital',
      name: 'مستشفى المعادي العسكري التخصصي',
      categoryId: 'hospitals',
      badgeText: 'طوارئ',
      badgeBg: Color(0xFFB91C1C),
      badgeTextColor: Colors.white,
      statusPill: 'استقبال طوارئ ٢٤ ساعة',
      statusIcon: Icons.emergency_outlined,
      distanceText: '١.٢ كم',
      rating: 4.8,
      reviewsCount: 210,
      actionLabel: 'الاتجاهات',
      actionIcon: Icons.directions_outlined,
      thumbColor: Color(0xFF7F1D1D),
      thumbIcon: Icons.local_hospital,
      phone: '19655',
      address: 'كورنيش النيل، المعادي',
    ),
    NearbyPlace(
      id: 'degla_housing',
      name: 'تجمع سكن المغتربين — دجلة المعادي',
      categoryId: 'housing',
      badgeText: 'سكن موثق',
      badgeBg: AppColors.navy,
      badgeTextColor: Colors.white,
      statusPill: 'عقود إلكترونية بدون سمسار',
      statusIcon: Icons.verified_user_outlined,
      distanceText: '٤٥٠ متر',
      rating: 4.9,
      reviewsCount: 41,
      actionLabel: 'التفاصيل',
      actionIcon: Icons.info_outline,
      thumbColor: Color(0xFF284B63),
      thumbIcon: Icons.home_work,
      phone: '010XXXX0001',
      address: 'شارع 206 متفرع من شارع النصر، دجلة',
    ),
  ];

  static const TechnicianProfile primaryTechnician = TechnicianProfile(
    id: 'ahmed_shazly',
    name: 'الأسطى أحمد الشاذلي',
    specialty: 'سباكة متقدمة وصيانة منزلية وتأسيس',
    badgeDistrict: 'معتمد بحي المعادي',
    rating: 4.9,
    jobsCount: 881,
    reviewsCount: 128,
    etaMinutes: '١٠ دقائق',
    distanceMeters: '٨٠ متر',
    inspectionFee: '50',
    experienceYears: 12,
    phone: '010XXXX0002',
    instaPayHandle: 'demo@example.invalid',
    securityCode: '#MG-842',
    priceList: [
      ServicePriceItem(
        title: 'كشف وفحص عيوب السباكة الدقيق',
        subtitle: 'تحديد مسار التسريب بجهاز كهرومغناطيسي',
        priceEgp: 50,
        icon: Icons.search_rounded,
      ),
      ServicePriceItem(
        title: 'تسليك شبكات بالضغط والنيتروجين',
        subtitle: 'تسليك البالوعات الرئيسية ومواسير الصرف',
        priceEgp: 120,
        icon: Icons.build_outlined,
      ),
      ServicePriceItem(
        title: 'تركيب خلاطات وشاور دفن ألماني',
        subtitle: 'تثبيت مع عزل مانع للرطوبة وتجربة الضغط',
        priceEgp: 250,
        icon: Icons.plumbing_outlined,
      ),
    ],
    featuredReview: TechnicianReview(
      authorName: 'عمر فاروق',
      authorBadge: 'مغترب سوري',
      serviceTitle: 'مقيم في المعادي • خدمة صيانة طارئة',
      comment: '"وصل في نص ساعة بالظبط، أمين ومحترم جداً والأسعار نفس المتفق عليها على التطبيق تماماً بدون أي مبالغة أو إحراج. أنقذنا من تسريب كبير بالليل"',
      timeAgo: 'منذ يومين',
      rating: 5.0,
    ),
  );

  static const List<ChecklistTask> firstWeekChecklist = [
    ChecklistTask(
      id: 'sim',
      title: 'استخراج شريحة هاتف وخط إنترنت منزلي',
      initialDone: true,
    ),
    ChecklistTask(
      id: 'hospital',
      title: 'معرفة أقرب مستشفى طوارئ (مستشفى المعادي)',
      initialDone: true,
    ),
    ChecklistTask(
      id: 'pharmacy',
      title: 'حفظ أقرب صيدلية 24 ساعة وأرقام التوصيل',
      initialDone: false,
      isRequired: true,
    ),
    ChecklistTask(
      id: 'supermarket',
      title: 'تحديد أقرب سوبرماركت جملة (سعودي / خير زمان)',
      initialDone: false,
    ),
    ChecklistTask(
      id: 'metro',
      title: 'حفظ محطة المترو الأقرب وخطوط السرفيس',
      initialDone: false,
    ),
  ];

  static const List<LocalTipItem> maadiTips = [
    LocalTipItem(
      number: 1,
      title: 'شارع 9 شريان الحياة',
      description: 'كل الخدمات، الكافيهات، وماكينات الصرافة متوفرة هناك. يفضل التمشية بدل العربية في أوقات الذروة لصعوبة الركنة.',
    ),
    LocalTipItem(
      number: 2,
      title: 'سوق الخضار الأسبوعي',
      description: 'أفضل وأنضف خضار وفاكهة طازجة بأسعار الجملة هتلاقيه في سوق الجمعة قريب من ميدان الحرية.',
    ),
    LocalTipItem(
      number: 3,
      title: 'مترو ثكنات المعادي والمواصلات',
      description: 'لو مشوارك لوسط البلد فالخط الأول للمترو هو المنقذ لتفادي زحمة الكورنيش وطريق الأوتوستراد تماماً.',
    ),
  ];

  static const List<CommunityPost> initialCommunityPosts = [
    CommunityPost(
      id: 'post_1',
      category: 'سكن وإيجارات',
      authorName: 'عمر السوري',
      authorMeta: 'يبحث عن شقة عائلية',
      authorBadge: 'مغترب جديد (أسبوع)',
      timeAgo: 'منذ ٣ ساعات',
      questionTitle: 'إيه أحسن وأهدى شوارع للسكن العائلي في دجلة المعادي؟ ومعدل أسعار الشقق؟',
      body: 'السلام عليكم يا أهل الكرم، لسه واصل مصر بعائلتي ومحتاج نصيحتكم الصادقة: الشوارع القريبة من الخدمات وتكون هادية وفيها مساحات خضراء للأولاد، ومتوسط الإيجارات الحقيقي حالياً؟ شكراً جزيلاً.',
      isPinned: true,
      answerAuthor: 'م. طارق عبد الحميد (سكان دجلة منذ ٢٠ سنة)',
      answerAuthorMeta: 'منذ ساعتين',
      answerBody: 'أهلاً بيك ونورت المعادي يا عمر! ركز على الشوارع من ٢٠٦ لـ ٢١٨ متفرعة من شارع النصر، هادية جداً وقريبة من كارفور ونوادي الرياضة. الإيجار المفروش المعقول للعائلات بيتراوح بين ٢٥ إلى ٣٥ ألف جنيه مصري حسب التجهيز والدور.',
      helpfulCount: 42,
      repliesCount: 18,
    ),
    CommunityPost(
      id: 'post_2',
      category: 'صنايعية وفنيين',
      authorName: 'سارة المرابط',
      authorMeta: 'المعادي القديمة — مقيمة منذ ١ أشهر',
      timeAgo: 'منذ ٥ ساعات',
      questionTitle:
          'محتاج سباك شاطر وأمين لصيانة ماسورة مياه بدون مبالغة في الأسعار؟',
      body: 'عندي تسريب في الحمام والموضوع عاجل، محتاجة صنايعي ملتزم بالموعد وتجربتكم معاه كانت كويسة في المنطقة.',
      helpfulCount: 12,
      repliesCount: 9,
      linkedTechName: 'الأسطى أحمد الشاذلي (سباك)',
      linkedTechRating: '4.9 (رشحه ١٤ من أهل الحي)',
    ),
    CommunityPost(
      id: 'post_3',
      category: 'أفضل مطاعم',
      authorName: 'زياد باوزير',
      authorMeta: 'طالب وافد بجامعة حلوان',
      timeAgo: 'منذ ٨ ساعات',
      questionTitle:
          'أرخص مكان أشتري منه مستلزمات البيت والخضار الطازة في المعادي؟',
      body: 'المحلات الكبيرة في شارع 9 أسعارها غالية شوية على ميزانية طالب. هل فيه سوق شعبي أو تجمع مزارعين أسبوعي قريب؟',
      helpfulCount: 15,
      repliesCount: 7,
      linkedPlaceTitle: 'سوق الخضار الأسبوعي — ميدان الحرية',
      linkedPlaceSubtitle: 'الجمعة والسبت صباحاً، أسعار الجملة بنصف التكلفة.',
    ),
  ];

  static const List<String> problemChips = [
    'تسريب مياه مفاجئ 💧',
    'تركيب خلاط أو شاور 🚿',
    'انسداد صرف 🚰',
    'صيانة سخان مياه 🔥',
  ];

  static const List<InvoiceLineItem> invoiceItems = [
    InvoiceLineItem(
      title: 'كشف ومعاينة فنية مبدئية',
      subtitle: 'خصم ترحيبي تلقائي لطلب الصيانة الأول',
      amountEgp: 50,
      isDiscount: true,
    ),
    InvoiceLineItem(
      title: 'صيانة وتغيير محبس دفن ألماني 3/4 بوصة',
      subtitle: 'شامل العمالة واختبار ضغط المياه',
      amountEgp: 180,
    ),
    InvoiceLineItem(
      title: 'معالجة تسريب صرف وتثبيت مانع الرطوبة',
      subtitle: 'عزل فوري ومعالجة فواصل السيليكون',
      amountEgp: 120,
    ),
    InvoiceLineItem(
      title: 'قطع غيار أصلية مستخدمة',
      subtitle: 'محبس نحاس إيطالي + جلد سيليكوني كماع تسريب',
      amountEgp: 150,
      hasReceiptBadge: true,
    ),
  ];

  static const List<String> praiseChips = [
    'ملتزم بالتسعيرة المتفق عليها',
    'سريع ودقيق في الموعد',
    'لم يطلب أي إكراميات إضافية',
    'نظيف وأمين جداً في السكن',
    'قدم نصائح فنية وقائية',
  ];
}
