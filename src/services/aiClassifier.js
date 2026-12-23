const { haversineMeters } = require('./geoUtils');
const { normalizeText, scoreCandidateMatch } = require('./placeMatcher');
const { CATEGORY_CONFIG } = require('./categoryConfig');

const SUBCATEGORY_RULES = [
  { pattern: /مترو|subway|metro/i, categoryId: 'transport', subcategory: 'محطة مترو' },
  { pattern: /قطار|train\s*station|railway/i, categoryId: 'transport', subcategory: 'محطة قطار' },
  { pattern: /أتوبيس|اتوبيس|موقف|bus\s*station/i, categoryId: 'transport', subcategory: 'محطة أتوبيس' },
  { pattern: /صيدل|pharmacy/i, categoryId: 'health', subcategory: 'صيدلية' },
  { pattern: /مستشف|hospital|مبرة|مجمع طبي/i, categoryId: 'health', subcategory: 'مستشفى' },
  { pattern: /عياد|مركز|clinic|doctor|طبيب|dental|أسنان/i, categoryId: 'health', subcategory: 'عيادة / مركز طبي' },
  { pattern: /كافيه|مقهى|قهو|cafe|coffee|cilantro|starbucks|costa/i, categoryId: 'food', subcategory: 'كافيه' },
  { pattern: /مخبز|فرن|حلوان|bakery|pastry|waffle/i, categoryId: 'shopping', subcategory: 'مخبز وحلواني' },
  { pattern: /مطعم|مشويات|كشري|بيتزا|برجر|شاورما|restaurant|burger|pizza|grill|sushi/i, categoryId: 'food', subcategory: 'مطعم' },
  { pattern: /atm|صراف آلي|ماكينة صراف/i, categoryId: 'banks', subcategory: 'ماكينة ATM' },
  { pattern: /بنك|مصرف|bank|cib|qnb|hsbc|nbd|nbe|eg\s*bank/i, categoryId: 'banks', subcategory: 'بنك' },
  { pattern: /فندق|نزل|hotel|inn|resort|hilton|marriott|novotel|sofitel/i, categoryId: 'housing', subcategory: 'فندق' },
  { pattern: /شقق فندق|hostel|guest\s*house|apartment/i, categoryId: 'housing', subcategory: 'سكن / بيت ضيافة' },
  { pattern: /سوبر\s*ماركت|هايبر|كارفور|فتح الله|سبينس|supermarket|hyper|carrefour|metro market/i, categoryId: 'essentials', subcategory: 'سوبرماركت' },
  { pattern: /بقال|ماركت|market|grocery|convenience/i, categoryId: 'essentials', subcategory: 'بقالة' },
  { pattern: /جامعة|جامعات|university|أكاديمية|معهد عال|كلية/i, categoryId: 'education', subcategory: 'جامعة / معهد' },
  { pattern: /مدرس[ةه]|school|kindergarten|لغات/i, categoryId: 'education', subcategory: 'مدرسة' },
  { pattern: /مكتب[ةه]|library/i, categoryId: 'education', subcategory: 'مكتبة' },
  { pattern: /مسجد|جامع(?!ة|ات)|mosque/i, categoryId: 'religious', subcategory: 'مسجد' },
  { pattern: /كنيس[ةه]|church|cathedral|monastery/i, categoryId: 'religious', subcategory: 'كنيسة' },
  { pattern: /معبد|synagogue/i, categoryId: 'religious', subcategory: 'معبد' },
  { pattern: /بريد|post\s*office/i, categoryId: 'government', subcategory: 'مكتب بريد' },
  { pattern: /شرط[ةه]|قسم شرطة|police/i, categoryId: 'government', subcategory: 'قسم شرطة' },
  { pattern: /محكم[ةه]|courthouse|نيابة|سجل مدني|الشهر العقاري/i, categoryId: 'government', subcategory: 'مصلحة حكومية' },
  { pattern: /مول|mall|plaza|بلازا/i, categoryId: 'shopping', subcategory: 'مول تجاري' },
  { pattern: /صيان|ورشة|تصليح|سباك|كهربا|repair|plumber|electrician|mechanic|hardware/i, categoryId: 'maintenance', subcategory: 'خدمة صيانة' },
];

/**
 * Classifies a place using its verified name, OSM tags, and Google types.
 * Organizes only actually available verified fields into structured details.
 */
function classifyAndOrganizePlace(place) {
  if (!place) return place;

  const signal = [
    place.name,
    place.primaryType,
    Array.isArray(place.types) ? place.types.join(' ') : '',
    place.speciality,
    place.cuisine,
    place.religion,
  ]
    .filter(Boolean)
    .join(' ');

  let categoryId = place.categoryId || 'essentials';
  let subcategory = null;

  // Also keep explicit restaurant/food-court names properly classified
  for (const rule of SUBCATEGORY_RULES) {
    if (rule.pattern.test(signal)) {
      // Do not relabel a strongly-typed OSM/Google category with an unrelated keyword
      if (
        place.categoryId &&
        place.categoryId !== 'essentials' &&
        place.categoryId !== 'all' &&
        rule.categoryId !== place.categoryId &&
        !(place.categoryId === 'food' && rule.subcategory === 'مخبز وحلواني')
      ) {
        continue;
      }
      subcategory = rule.subcategory;
      if (!place.categoryId || place.categoryId === 'essentials' || place.categoryId === 'all') {
        categoryId = rule.categoryId;
      }
      break;
    }
  }

  const catCfg = CATEGORY_CONFIG[categoryId];
  const categoryTitle = catCfg?.title || place.categoryTitle || 'خدمات عامة';
  const badgeText = subcategory || catCfg?.badgeText || place.badgeText || 'مكان قريب';

  // Compute honest data quality completeness score (0-100) from verified fields only
  let qualityScore = 0;
  if (place.name) qualityScore += 15;
  if (Number.isFinite(place.lat) && Number.isFinite(place.lon)) qualityScore += 15;
  if (place.address) qualityScore += 15;
  if (place.hasRealPhoto && place.imageUrl) qualityScore += 20;
  if (place.phone) qualityScore += 10;
  if (place.openingHours) qualityScore += 10;
  if (Number.isFinite(place.rating)) qualityScore += 10;
  if (place.website || place.description) qualityScore += 5;

  // Build structured verified details array (never contains invented values)
  const organizedDetails = [];
  if (subcategory || categoryTitle) {
    organizedDetails.push({
      label: 'التصنيف',
      value: subcategory && subcategory !== categoryTitle ? `${categoryTitle} — ${subcategory}` : categoryTitle,
    });
  }
  if (place.address) organizedDetails.push({ label: 'العنوان', value: place.address });
  if (place.phone) organizedDetails.push({ label: 'الهاتف', value: place.phone });
  if (place.openingHours) organizedDetails.push({ label: 'ساعات العمل', value: place.openingHours });
  if (place.operator) organizedDetails.push({ label: 'الإدارة', value: place.operator });
  if (place.speciality) organizedDetails.push({ label: 'التخصص', value: place.speciality });
  if (place.cuisine) organizedDetails.push({ label: 'المطبخ', value: place.cuisine });
  if (place.religion) organizedDetails.push({ label: 'الديانة', value: place.religion });
  if (Array.isArray(place.features) && place.features.length > 0) {
    organizedDetails.push({ label: 'الخدمات المتاحة', value: place.features.join(' • ') });
  }

  return {
    ...place,
    categoryId,
    categoryTitle,
    subcategory,
    badgeText,
    dataQualityScore: Math.min(100, qualityScore),
    organizedDetails,
  };
}

/**
 * Merges two representations of the same physical place without inventing data.
 */
function mergePlacePair(primary, secondary) {
  const featuresSet = new Set([
    ...(Array.isArray(primary.features) ? primary.features : []),
    ...(Array.isArray(secondary.features) ? secondary.features : []),
  ]);

  const primaryQuality = primary.dataQualityScore || 0;
  const secondaryQuality = secondary.dataQualityScore || 0;
  const base = primaryQuality >= secondaryQuality ? primary : secondary;
  const donor = base === primary ? secondary : primary;

  return {
    ...donor,
    ...base,
    osmId: base.osmId || donor.osmId || null,
    googlePlaceId: base.googlePlaceId || donor.googlePlaceId || null,
    address: base.address || donor.address || null,
    phone: base.phone || donor.phone || null,
    website: base.website || donor.website || null,
    openingHours: base.openingHours || donor.openingHours || null,
    description: base.description || donor.description || null,
    imageUrl: base.hasRealPhoto ? base.imageUrl : donor.hasRealPhoto ? donor.imageUrl : null,
    hasRealPhoto: Boolean(base.hasRealPhoto || donor.hasRealPhoto),
    photoSource: base.hasRealPhoto ? base.photoSource : donor.hasRealPhoto ? donor.photoSource : null,
    rating: Number.isFinite(base.rating) ? base.rating : Number.isFinite(donor.rating) ? donor.rating : null,
    reviewsCount: Number.isFinite(base.reviewsCount)
      ? base.reviewsCount
      : Number.isFinite(donor.reviewsCount)
      ? donor.reviewsCount
      : null,
    features: Array.from(featuresSet),
    wikipedia: base.wikipedia || donor.wikipedia || null,
    wikidata: base.wikidata || donor.wikidata || null,
  };
}

/**
 * Deduplicates physical places across overlapping OSM / Google queries.
 */
function deduplicatePlaces(rawPlaces = []) {
  const kept = [];
  let duplicatesRemoved = 0;

  for (const item of rawPlaces) {
    const classified = classifyAndOrganizePlace(item);
    let duplicateIndex = -1;

    for (let i = 0; i < kept.length; i += 1) {
      const existing = kept[i];

      if (
        (classified.osmId && existing.osmId && classified.osmId === existing.osmId) ||
        (classified.googlePlaceId &&
          existing.googlePlaceId &&
          classified.googlePlaceId === existing.googlePlaceId)
      ) {
        duplicateIndex = i;
        break;
      }

      const dist = haversineMeters(
        Number(existing.lat),
        Number(existing.lon),
        Number(classified.lat),
        Number(classified.lon)
      );

      if (dist !== null && dist <= 75) {
        const sameNormName = normalizeText(existing.name) === normalizeText(classified.name);
        const matchScore = scoreCandidateMatch(existing, classified);
        if (sameNormName || (matchScore.breakdown.nameScore >= 0.78 && matchScore.breakdown.categoryScore >= 0.8)) {
          duplicateIndex = i;
          break;
        }
      }
    }

    if (duplicateIndex >= 0) {
      kept[duplicateIndex] = classifyAndOrganizePlace(
        mergePlacePair(kept[duplicateIndex], classified)
      );
      duplicatesRemoved += 1;
    } else {
      kept.push(classified);
    }
  }

  return { places: kept, duplicatesRemoved };
}

/**
 * Optional Gemini-powered disambiguation for borderline manual_review matches.
 * Strictly server-side; disabled gracefully if GEMINI_API_KEY is not configured.
 */
async function aiVerifyAmbiguousMatch(sourcePlace, candidate) {
  const apiKey = (process.env.GEMINI_API_KEY || '').trim();
  if (!apiKey) return null;

  const prompt = [
    'Determine if these two business entries refer to the EXACT same physical location in Egypt.',
    'Respond with JSON only: {"samePlace": true|false, "confidence": 0.0-1.0, "reason": "short"}',
    `Source: name="${sourcePlace.name}", address="${sourcePlace.address || ''}", lat=${sourcePlace.lat}, lon=${sourcePlace.lon}, category="${sourcePlace.categoryId || ''}"`,
    `Candidate: name="${candidate.name}", address="${candidate.address || ''}", lat=${candidate.lat}, lon=${candidate.lon}, types="${(candidate.types || []).join(',')}"`,
  ].join('\n');

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 4500);

  try {
    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${encodeURIComponent(
        apiKey
      )}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0, maxOutputTokens: 120 },
        }),
        signal: controller.signal,
      }
    );
    if (!res.ok) return null;
    const json = await res.json();
    const raw = json?.candidates?.[0]?.content?.parts?.[0]?.text || '';
    const match = raw.match(/\{[\s\S]*\}/);
    if (!match) return null;
    const parsed = JSON.parse(match[0]);
    if (typeof parsed.samePlace !== 'boolean') return null;
    return {
      samePlace: parsed.samePlace,
      confidence: Number.isFinite(Number(parsed.confidence)) ? Number(parsed.confidence) : null,
      reason: typeof parsed.reason === 'string' ? parsed.reason.slice(0, 120) : null,
    };
  } catch (_err) {
    return null;
  } finally {
    clearTimeout(timeout);
  }
}

module.exports = {
  classifyAndOrganizePlace,
  mergePlacePair,
  deduplicatePlaces,
  aiVerifyAmbiguousMatch,
};
