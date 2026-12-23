/**
 * Unified category definitions mapping application categories to:
 * - OpenStreetMap Overpass tag filters
 * - Nominatim fallback search queries
 * - Google Places API (New) includedTypes
 */
const CATEGORY_CONFIG = {
  transport: {
    id: 'transport',
    title: 'مواصلات ومترو',
    subtitle: 'محطات وخطوط',
    badgeText: 'مواصلات ومترو',
    icon: 'directions_subway_rounded',
    color: '#1B3A5C',
    overpassFilters: [
      'nwr["railway"~"station|subway_entrance"](around:{R},{LAT},{LON});',
      'nwr["amenity"="bus_station"](around:{R},{LAT},{LON});',
      'nwr["public_transport"="station"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['subway station', 'bus station', 'train station'],
    googleTypes: ['subway_station', 'train_station', 'bus_station', 'transit_station'],
  },
  food: {
    id: 'food',
    title: 'مطاعم وكافيهات',
    subtitle: 'أكل ومشروبات',
    badgeText: 'مطاعم وكافيهات',
    icon: 'restaurant_rounded',
    color: '#D96B43',
    overpassFilters: [
      'nwr["amenity"~"restaurant|cafe|fast_food"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['restaurant', 'cafe'],
    googleTypes: ['restaurant', 'cafe'],
  },
  health: {
    id: 'health',
    title: 'صيدليات ومستشفيات',
    subtitle: 'خدمات طبية',
    badgeText: 'صيدليات ومستشفيات',
    icon: 'local_pharmacy_rounded',
    color: '#2A9D8F',
    overpassFilters: [
      'nwr["amenity"~"pharmacy|hospital|clinic|doctors"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['pharmacy', 'hospital'],
    googleTypes: ['pharmacy', 'hospital', 'doctor'],
  },
  banks: {
    id: 'banks',
    title: 'بنوك و ATM',
    subtitle: 'فروع وماكينات',
    badgeText: 'بنوك و ATM',
    icon: 'account_balance_rounded',
    color: '#E9A93B',
    overpassFilters: [
      'nwr["amenity"~"bank|atm"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['bank', 'atm'],
    googleTypes: ['bank', 'atm'],
  },
  housing: {
    id: 'housing',
    title: 'فنادق وسكن',
    subtitle: 'إقامة قريبة',
    badgeText: 'فنادق وسكن',
    icon: 'home_work_rounded',
    color: '#5A6F8C',
    overpassFilters: [
      'nwr["tourism"~"hotel|hostel|guest_house|apartment|motel"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['hotel', 'hostel'],
    googleTypes: ['hotel', 'lodging'],
  },
  essentials: {
    id: 'essentials',
    title: 'سوبرماركت وبقالة',
    subtitle: 'احتياجات يومية',
    badgeText: 'سوبرماركت وبقالة',
    icon: 'local_grocery_store_rounded',
    color: '#8D5B4C',
    overpassFilters: [
      'nwr["shop"~"supermarket|convenience|greengrocer|grocery"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['supermarket', 'grocery'],
    googleTypes: ['supermarket', 'grocery_store'],
  },
  religious: {
    id: 'religious',
    title: 'مساجد ودور عبادة',
    subtitle: 'أماكن دينية',
    badgeText: 'أماكن دينية',
    icon: 'mosque_rounded',
    color: '#2F6F4E',
    overpassFilters: [
      'nwr["amenity"="place_of_worship"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['mosque', 'church'],
    googleTypes: ['mosque', 'church', 'place_of_worship'],
  },
  government: {
    id: 'government',
    title: 'خدمات حكومية',
    subtitle: 'بريد وأقسام',
    badgeText: 'خدمات حكومية',
    icon: 'account_balance_wallet_rounded',
    color: '#465A75',
    overpassFilters: [
      'nwr["amenity"~"post_office|police|townhall|courthouse"](around:{R},{LAT},{LON});',
      'nwr["office"="government"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['post office', 'police'],
    googleTypes: ['post_office', 'police', 'city_hall', 'courthouse', 'local_government_office'],
  },
  shopping: {
    id: 'shopping',
    title: 'تسوق ومتاجر',
    subtitle: 'مولات ومحلات',
    badgeText: 'تسوق ومتاجر',
    icon: 'shopping_bag_rounded',
    color: '#B56576',
    overpassFilters: [
      'nwr["shop"~"mall|department_store|clothes|electronics|shoes|bakery"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['mall', 'bakery'],
    googleTypes: ['shopping_mall', 'clothing_store', 'electronics_store', 'store'],
  },
  maintenance: {
    id: 'maintenance',
    title: 'خدمات صيانة',
    subtitle: 'أدوات وتصليح',
    badgeText: 'خدمات صيانة',
    icon: 'build_rounded',
    color: '#6C757D',
    overpassFilters: [
      'nwr["craft"~"plumber|electrician|carpenter|hvac|locksmith|electronics_repair"](around:{R},{LAT},{LON});',
      'nwr["shop"~"hardware|car_repair|electronics_repair"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['hardware', 'car repair'],
    googleTypes: ['car_repair', 'hardware_store', 'plumber', 'electrician', 'locksmith'],
  },
  education: {
    id: 'education',
    title: 'خدمات تعليمية',
    subtitle: 'مدارس وجامعات',
    badgeText: 'خدمات تعليمية',
    icon: 'school_rounded',
    color: '#3D5A80',
    overpassFilters: [
      'nwr["amenity"~"school|university|college|library|kindergarten"](around:{R},{LAT},{LON});',
    ],
    nominatimQueries: ['school', 'university', 'library'],
    googleTypes: ['school', 'university', 'library'],
  },
};

const CATEGORY_LIST = Object.values(CATEGORY_CONFIG).map(
  ({ id, title, subtitle, icon, color }) => ({
    id,
    title,
    subtitle,
    icon,
    color,
    route: 'explore',
  })
);

function getCategoryConfig(categoryId) {
  return CATEGORY_CONFIG[categoryId] || null;
}

function inferCategoryFromOsmTags(tags = {}, fallback = 'essentials') {
  if (fallback && fallback !== 'all' && CATEGORY_CONFIG[fallback]) return fallback;
  const amenity = (tags.amenity || '').toLowerCase();
  const shop = (tags.shop || '').toLowerCase();
  const tourism = (tags.tourism || '').toLowerCase();
  const railway = (tags.railway || '').toLowerCase();
  const craft = (tags.craft || '').toLowerCase();
  const office = (tags.office || '').toLowerCase();

  if (['restaurant', 'cafe', 'fast_food'].includes(amenity)) return 'food';
  if (['pharmacy', 'hospital', 'clinic', 'doctors'].includes(amenity)) return 'health';
  if (['bank', 'atm'].includes(amenity)) return 'banks';
  if (['place_of_worship'].includes(amenity)) return 'religious';
  if (['post_office', 'police', 'townhall', 'courthouse'].includes(amenity) || office === 'government') {
    return 'government';
  }
  if (['school', 'university', 'college', 'library', 'kindergarten'].includes(amenity)) {
    return 'education';
  }
  if (['station', 'subway_entrance'].includes(railway) || amenity === 'bus_station' || tags.public_transport === 'station') {
    return 'transport';
  }
  if (['hotel', 'hostel', 'guest_house', 'apartment', 'motel'].includes(tourism)) return 'housing';
  if (['supermarket', 'convenience', 'greengrocer', 'grocery'].includes(shop)) return 'essentials';
  if (['hardware', 'car_repair', 'electronics_repair'].includes(shop) || craft) return 'maintenance';
  if (shop) return 'shopping';
  return 'essentials';
}

function inferCategoryFromText(text = '', fallback = 'essentials') {
  if (fallback && fallback !== 'all' && CATEGORY_CONFIG[fallback]) return fallback;
  const t = text.toLowerCase();
  if (/pharmacy|hospital|clinic|doctor|صيدل|مستشف|عياد/.test(t)) return 'health';
  if (/restaurant|cafe|coffee|fast_food|مطعم|كافيه|قهو/.test(t)) return 'food';
  if (/bank|atm|بنك/.test(t)) return 'banks';
  if (/mosque|church|worship|مسجد|جامع|كنيس/.test(t)) return 'religious';
  if (/post_office|police|courthouse|government|بريد|شرط|حكوم|محكم/.test(t)) return 'government';
  if (/school|university|college|library|مدرس|جامع|كلي|مكتب/.test(t)) return 'education';
  if (/station|subway|metro|bus|مترو|محط/.test(t)) return 'transport';
  if (/hotel|hostel|apartment|lodging|فندق|سكن/.test(t)) return 'housing';
  if (/supermarket|grocery|convenience|سوبرماركت|بقال/.test(t)) return 'essentials';
  if (/repair|plumber|electrician|hardware|صيان|سباك|كهرب|تصليح/.test(t)) return 'maintenance';
  if (/mall|shop|store|bakery|مول|متجر|محل/.test(t)) return 'shopping';
  return 'essentials';
}

module.exports = {
  CATEGORY_CONFIG,
  CATEGORY_LIST,
  getCategoryConfig,
  inferCategoryFromOsmTags,
  inferCategoryFromText,
};
