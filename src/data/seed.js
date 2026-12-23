const bcrypt = require('bcryptjs');
const { CATEGORY_LIST } = require('../services/categoryConfig');

const CUSTOM_GOV_COPY = {
  'maadi-cairo': {
    welcomeDescription:
      'علشان متتوهش في أول أيامك، جمعنالك أهم الخطوات وأرقام الطوارئ ونصائح جيرانك في المعادي خطوة بخطوة.',
    featuredGuideDescription:
      'خريطة تفاعلية لأول ٧ أيام: محطات المترو، مكاتب البريد، فروع الاتصالات، وأفضل أماكن المعيشة.',
    dailyTipBody:
      'شارع 9 هو شريان الحركة والمطاعم؛ تجنب الزحام المروري بالاعتماد على محطة مترو المعادي ومحطة ثكنات المعادي.',
  },
  'nasr-city-cairo': {
    welcomeDescription:
      'دليلك العملي لأهم الشوارع والمواصلات والخدمات الأساسية وأرقام الطوارئ في مدينة نصر.',
    featuredGuideDescription:
      'كل ما تحتاجه في أول ٧ أيام: محاور الحركة، المولات، المكاتب الحكومية، وأهم خطوط المواصلات.',
    dailyTipBody:
      'استخدم شارع عباس العقاد ومكرم عبيد للخدمات السريعة، وتحرك بأتوبيسات النقل العام لتفادي زحمة أوقات الذروة.',
  },
  'heliopolis-cairo': {
    welcomeDescription:
      'خطوات سريعة تساعدك تتأقلم في مصر الجديدة وتعرف أهم شوارعها وخدماتها وأرقام الطوارئ.',
    featuredGuideDescription:
      'دليلك لأول ٧ أيام حول الكوربة وميدان روكسي وهليوبوليس والمواصلات السريعة.',
    dailyTipBody:
      'الخط الثالث للمترو (محطة هليوبوليس والأهرام) أسرع وسيلة لتفادي زحمة الكوربة وصلاح سالم.',
  },
  'zamalek-cairo': {
    welcomeDescription:
      'دليلك الهادئ لأهم الخدمات اليومية والصيدليات والمطاعم وأرقام الطوارئ داخل جزيرة الزمالك.',
    featuredGuideDescription:
      'كل ما تحتاجه في أول ٧ أيام: شارع 26 يوليو، محطة مترو صفاء حجازي، وأهم الخدمات القريبة.',
    dailyTipBody:
      'الزمالك حي مناسب جداً للمشي؛ اعتمد على محطة مترو صفاء حجازي لتجنب زحام كوبري 15 مايو و6 أكتوبر.',
  },
  'dokki-giza': {
    welcomeDescription:
      'جمعنالك كل ما يهمك في أيامك الأولى بالدقي: المترو، الخدمات الحكومية، المطاعم، وأرقام الطوارئ.',
    featuredGuideDescription:
      'دليل سريع لأول ٧ أيام حول ميدان الدقي ومحطة المترو وشارع التحرير والخدمات اليومية.',
    dailyTipBody:
      'محطة مترو الدقي والبحوث تربطك بمعظم أنحاء القاهرة والجيزة بسرعة؛ اعتمد عليهما في مشاوير وسط البلد الصباحية.',
  },
  'october-giza': {
    welcomeDescription:
      'دليلك للاستقرار في 6 أكتوبر: المحاور الرئيسية، المولات، المستشفيات، وأرقام الطوارئ.',
    featuredGuideDescription:
      'أهم خطوات أول ٧ أيام حول الحصري والمحور المركزي والخدمات الأساسية والمواصلات.',
    dailyTipBody:
      'ميدان الحصري يضم معظم الخدمات والمواصلات السريعة؛ المسافات واسعة فخطط لمشاويرك حسب الحي لتوفير الوقت.',
  },
  'smouha-alex': {
    welcomeDescription:
      'خطوات بسيطة تساعدك تستقر في سموحة بسرعة مع أهم الأماكن والمواصلات وأرقام الطوارئ.',
    featuredGuideDescription:
      'دليلك لأول ٧ أيام في سموحة: محطة سيدي جابر، الكورنيش، المولات، والمستشفيات القريبة.',
    dailyTipBody:
      'قرب سموحة من محطة قطار سيدي جابر يسهل السفر والمواصلات؛ خطط لمشاويرك وقت الذروة بعيداً عن ميدان فيكتور عمانويل.',
  },
  'mansoura-dakahlia': {
    welcomeDescription:
      'كل ما تحتاجه في أول أيامك بالمنصورة: شارع الجمهورية، المستشفيات، المطاعم، وأرقام الطوارئ.',
    featuredGuideDescription:
      'دليل عملي لأول ٧ أيام في المنصورة: منطقة الجامعة، المشاية السفلية، والخدمات اليومية.',
    dailyTipBody:
      'شارع الجمهورية والمشاية السفلية يضمان أغلب الخدمات والكافيهات؛ اعتمد على المواصلات الداخلية خارج أوقات خروج الجامعة.',
  },
  aswan: {
    welcomeDescription:
      'أهلاً بيك في عروس الجنوب! جمعنالك أهم الخطوات والأماكن الحقيقية وأرقام الطوارئ ونصائح أهل أسوان.',
    featuredGuideDescription:
      'دليلك لأول ٧ أيام في أسوان: الكورنيش، محطة القطار، السوق السياحي، المستشفيات، والخدمات اليومية.',
    dailyTipBody:
      'خلي مشاويرك الصباحية بدري وتجنّب الشمس القوية وقت الظهيرة؛ الكورنيش والسوق السياحي يضمان معظم الخدمات والمطاعم.',
  },
  luxor: {
    welcomeDescription:
      'دليلك العملي للاستقرار في الأقصر والتعرف على أهم الخدمات اليومية والمواصلات وأرقام الطوارئ.',
    featuredGuideDescription:
      'أهم خطوات أول ٧ أيام في الأقصر بين البر الشرقي والغربي والخدمات الأساسية.',
    dailyTipBody:
      'المعدية النيلية والميكروباص أسرع وسيلة بين البر الشرقي والغربي؛ احتفظ بخريطة أقرب الصيدليات والمستشفيات.',
  },
};

function makeGovernorate({ id, governorate, city, district, lat, lon }) {
  const cleanDistrict = district || city || governorate;
  const cleanCity = city || governorate;
  const displayName =
    cleanDistrict === cleanCity ? cleanCity : `${cleanDistrict}، ${cleanCity}`;
  const custom = CUSTOM_GOV_COPY[id] || {};

  return {
    id,
    country: 'مصر',
    governorate,
    city: cleanCity,
    district: cleanDistrict,
    displayName,
    lat,
    lon,
    welcomeTitle: `أهلاً بيك في ${cleanDistrict}! 👋`,
    welcomeDescription:
      custom.welcomeDescription ||
      `علشان متتوهش في أول أيامك في ${cleanDistrict}، جمعنالك أهم الخطوات وأرقام الطوارئ وأماكن حقيقية قريبة منك ونصائح أهل ${cleanDistrict} خطوة بخطوة.`,
    communityBadge: `دليل مجتمعي محدّث من سكان ${cleanDistrict}`,
    updatedAtLabel: 'محدث الآن',
    featuredGuideTitle: `أنا جديد هنا في ${cleanDistrict}`,
    featuredGuideDescription:
      custom.featuredGuideDescription ||
      `خريطة تفاعلية لأول ٧ أيام في ${cleanDistrict}: أقرب المواصلات، الصيدليات، المطاعم، البنوك، وأهم نصائح السكان.`,
    featuredUpdatedLabel: 'أماكن حقيقية محدثة',
    readTimeLabel: 'قراءة ٤ دقائق',
    dailyTipTitle: `نصيحة مغترب اليوم ب${cleanDistrict}`,
    dailyTipBody:
      custom.dailyTipBody ||
      `ابدأ باستكشاف أقرب صيدلية وسوبرماركت ومحطة مواصلات حول سكنك في ${cleanDistrict}، واحفظ الأماكن المهمة في المفضلة للوصول إليها بسرعة.`,
  };
}

// All 27 Egyptian governorates + popular districts
const RAW_LOCATIONS = [
  // Popular districts (kept for seamless compatibility)
  { id: 'maadi-cairo', governorate: 'القاهرة', city: 'القاهرة', district: 'المعادي', lat: 29.9602, lon: 31.2569 },
  { id: 'nasr-city-cairo', governorate: 'القاهرة', city: 'القاهرة', district: 'مدينة نصر', lat: 30.0511, lon: 31.3656 },
  { id: 'heliopolis-cairo', governorate: 'القاهرة', city: 'القاهرة', district: 'مصر الجديدة', lat: 30.091, lon: 31.3249 },
  { id: 'zamalek-cairo', governorate: 'القاهرة', city: 'القاهرة', district: 'الزمالك', lat: 30.0609, lon: 31.2197 },
  { id: 'dokki-giza', governorate: 'الجيزة', city: 'الجيزة', district: 'الدقي', lat: 30.0385, lon: 31.2121 },
  { id: 'october-giza', governorate: 'الجيزة', city: 'الجيزة', district: '6 أكتوبر', lat: 29.9723, lon: 30.9412 },
  { id: 'smouha-alex', governorate: 'الإسكندرية', city: 'الإسكندرية', district: 'سموحة', lat: 31.2136, lon: 29.9465 },

  // All 27 Governorates of Egypt
  { id: 'cairo', governorate: 'القاهرة', city: 'القاهرة', district: 'القاهرة', lat: 30.0444, lon: 31.2357 },
  { id: 'giza', governorate: 'الجيزة', city: 'الجيزة', district: 'الجيزة', lat: 30.0131, lon: 31.2089 },
  { id: 'alexandria', governorate: 'الإسكندرية', city: 'الإسكندرية', district: 'الإسكندرية', lat: 31.2001, lon: 29.9187 },
  { id: 'qalyubia', governorate: 'القليوبية', city: 'بنها', district: 'بنها', lat: 30.4591, lon: 31.1786 },
  { id: 'dakahlia', governorate: 'الدقهلية', city: 'المنصورة', district: 'المنصورة', lat: 31.0409, lon: 31.3785 },
  { id: 'gharbia', governorate: 'الغربية', city: 'طنطا', district: 'طنطا', lat: 30.7865, lon: 31.0004 },
  { id: 'sharqia', governorate: 'الشرقية', city: 'الزقازيق', district: 'الزقازيق', lat: 30.5877, lon: 31.502 },
  { id: 'monufia', governorate: 'المنوفية', city: 'شبين الكوم', district: 'شبين الكوم', lat: 30.5526, lon: 31.0091 },
  { id: 'beheira', governorate: 'البحيرة', city: 'دمنهور', district: 'دمنهور', lat: 31.0341, lon: 30.4682 },
  { id: 'kafr-el-sheikh', governorate: 'كفر الشيخ', city: 'كفر الشيخ', district: 'كفر الشيخ', lat: 31.1107, lon: 30.9388 },
  { id: 'damietta', governorate: 'دمياط', city: 'دمياط', district: 'دمياط', lat: 31.4165, lon: 31.8133 },
  { id: 'port-said', governorate: 'بورسعيد', city: 'بورسعيد', district: 'بورسعيد', lat: 31.2653, lon: 32.3019 },
  { id: 'ismailia', governorate: 'الإسماعيلية', city: 'الإسماعيلية', district: 'الإسماعيلية', lat: 30.5965, lon: 32.2715 },
  { id: 'suez', governorate: 'السويس', city: 'السويس', district: 'السويس', lat: 29.9668, lon: 32.5498 },
  { id: 'north-sinai', governorate: 'شمال سيناء', city: 'العريش', district: 'العريش', lat: 31.1321, lon: 33.8033 },
  { id: 'south-sinai', governorate: 'جنوب سيناء', city: 'شرم الشيخ', district: 'شرم الشيخ', lat: 27.9158, lon: 34.3299 },
  { id: 'matrouh', governorate: 'مطروح', city: 'مرسى مطروح', district: 'مرسى مطروح', lat: 31.3543, lon: 27.2373 },
  { id: 'red-sea', governorate: 'البحر الأحمر', city: 'الغردقة', district: 'الغردقة', lat: 27.2579, lon: 33.8116 },
  { id: 'new-valley', governorate: 'الوادي الجديد', city: 'الخارجة', district: 'الخارجة', lat: 25.439, lon: 30.5586 },
  { id: 'fayoum', governorate: 'الفيوم', city: 'الفيوم', district: 'الفيوم', lat: 29.3084, lon: 30.8428 },
  { id: 'beni-suef', governorate: 'بني سويف', city: 'بني سويف', district: 'بني سويف', lat: 29.0661, lon: 31.0994 },
  { id: 'minya', governorate: 'المنيا', city: 'المنيا', district: 'المنيا', lat: 28.0871, lon: 30.7618 },
  { id: 'asyut', governorate: 'أسيوط', city: 'أسيوط', district: 'أسيوط', lat: 27.1809, lon: 31.1837 },
  { id: 'sohag', governorate: 'سوهاج', city: 'سوهاج', district: 'سوهاج', lat: 26.5569, lon: 31.6948 },
  { id: 'qena', governorate: 'قنا', city: 'قنا', district: 'قنا', lat: 26.1551, lon: 32.716 },
  { id: 'luxor', governorate: 'الأقصر', city: 'الأقصر', district: 'الأقصر', lat: 25.6872, lon: 32.6396 },
  { id: 'aswan', governorate: 'أسوان', city: 'أسوان', district: 'أسوان', lat: 24.0889, lon: 32.8998 },
];

function createSeedData() {
  const demoPasswordHash = bcrypt.hashSync('123456', 10);

  return {
    users: [
      {
        id: 'user-ahmed',
        fullName: 'أحمد محمد',
        firstName: 'أحمد',
        email: 'ahmed@moghtareb.app',
        passwordHash: demoPasswordHash,
        selectedGovernorateId: 'maadi-cairo',
        savedPlaceIds: [],
        savedPlaces: [],
        savedGuideIds: [],
        checklistProgress: {
          'maadi-cairo': ['task-1'],
        },
        createdAt: '2026-01-10T10:00:00.000Z',
      },
    ],

    governorates: RAW_LOCATIONS.map(makeGovernorate),

    emergencyContacts: [
      { id: 'emg-ambulance', governorateId: null, label: 'إسعاف', number: '123', description: 'هيئة الإسعاف المصرية' },
      { id: 'emg-police', governorateId: null, label: 'النجدة', number: '122', description: 'شرطة النجدة والطوارئ' },
      { id: 'emg-gas', governorateId: null, label: 'طوارئ غاز', number: '129', description: 'بلاغات تسريب الغاز الطبيعي' },
      { id: 'emg-fire', governorateId: null, label: 'المطافئ', number: '180', description: 'الدفاع المدني والحماية المدنية' },
    ],

    checklistTasks: [
      // المعادي
      {
        id: 'task-1',
        governorateId: 'maadi-cairo',
        order: 1,
        title: 'حفظ أقرب محطة مترو وطرق الخروج',
        subtitle: 'تعرف على محطتي مترو المعادي وثكنات المعادي ومواعيد التشغيل.',
        category: 'transport',
      },
      {
        id: 'task-2',
        governorateId: 'maadi-cairo',
        order: 2,
        title: 'تحديد أقرب صيدلية ومستشفى 24 ساعة',
        subtitle: 'سجل أرقام الصيدليات اللي بتعمل دليفري طوال اليوم في منطقتك.',
        category: 'health',
      },
      {
        id: 'task-3',
        governorateId: 'maadi-cairo',
        order: 3,
        title: 'استخراج أو تحديث خط الإنترنت والموبايل',
        subtitle: 'فروع شركات الاتصالات الرئيسية متوفرة في شارع 9 وجراند مول.',
        category: 'telecom',
      },
      {
        id: 'task-4',
        governorateId: 'maadi-cairo',
        order: 4,
        title: 'زيارة مكتب البريد أو فرع البنك الأقرب',
        subtitle: 'اعرف ساعات العمل ومكان أقرب ماكينة ATM بدون زحام.',
        category: 'finance',
      },
      {
        id: 'task-5',
        governorateId: 'maadi-cairo',
        order: 5,
        title: 'التعرف على السوبرماركت ومحلات الخضار الموثوقة',
        subtitle: 'قارن الأسعار واختر أقرب مكان للمشتريات اليومية.',
        category: 'shopping',
      },
    ],

    tips: [
      // المعادي
      {
        id: 'tip-maadi-1',
        governorateId: 'maadi-cairo',
        number: 1,
        title: 'المترو هو أسرع وسيلة في وقت الذروة',
        description: 'بدلاً من زحام الأوتوستراد وكورنيش النيل، اعتمد على محطة مترو المعادي أو ثكنات المعادي للوصول لوسط البلد في حوالي 20 دقيقة.',
      },
      {
        id: 'tip-maadi-2',
        governorateId: 'maadi-cairo',
        number: 2,
        title: 'شارع 9 للمشي والخدمات السريعة',
        description: 'أغلب المطاعم والكافيهات وفروع البنوك والاتصالات موجودة على امتداد شارع 9، تقدر تقضي معظم مشاويرك مشياً.',
      },
      {
        id: 'tip-maadi-3',
        governorateId: 'maadi-cairo',
        number: 3,
        title: 'استخدم الصيدليات والخدمات الـ 24 ساعة القريبة',
        description: 'سجّل أقرب صيدلية تعمل طوال اليوم في منطقتك بالمعادي لتوفير الوقت في الحالات الطارئة.',
      },
      // أسوان
      {
        id: 'tip-aswan-1',
        governorateId: 'aswan',
        number: 1,
        title: 'رتّب مشاويرك صباحاً أو مساءً',
        description: 'الجو بيكون أحلى بكتير بدري الصبح أو بعد العصر، خصوصاً عند المشي على الكورنيش أو زيارة السوق.',
      },
      {
        id: 'tip-aswan-2',
        governorateId: 'aswan',
        number: 2,
        title: 'الكورنيش والسوق السياحي لأغلب احتياجاتك',
        description: 'معظم الصيدليات والمطاعم والبنوك والخدمات اليومية متجمعة حول الكورنيش وشارع السوق ومحطة القطار.',
      },
      {
        id: 'tip-aswan-3',
        governorateId: 'aswan',
        number: 3,
        title: 'احفظ أماكن الصيدليات والمستشفيات القريبة',
        description: 'استخدم التطبيق لمعرفة أقرب صيدلية ومستشفى ليك في أسوان واحفظها في المفضلة للوصول السريع.',
      },
    ],

    categories: CATEGORY_LIST,

    // No mock business places — all nearby places are fetched live from real APIs
    places: [],

    notifications: [
      {
        id: 'notif-1',
        userId: 'user-ahmed',
        title: 'مرحباً بك في دليل المغترب',
        body: 'اختر منطقتك لترى الأماكن الحقيقية القريبة منك ونصائح أهل الحي.',
        isRead: true,
        createdAt: '2026-01-10T10:05:00.000Z',
      },
    ],
  };
}

module.exports = { createSeedData };
