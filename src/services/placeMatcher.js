const { CATEGORY_CONFIG } = require('./categoryConfig');
const { haversineMeters } = require('./geoUtils');

const MATCH_THRESHOLD_AUTO = Number(process.env.MATCH_THRESHOLD_AUTO) || 0.78;
const MATCH_THRESHOLD_REVIEW = Number(process.env.MATCH_THRESHOLD_REVIEW) || 0.5;

const NOISE_WORDS = new Set([
  'the', 'and', 'of', 'in', 'el', 'al', 'branch', 'cairo', 'egypt', 'giza', 'alex',
  'alexandria', 'maadi', 'dokki', 'nasr', 'city', 'street', 'st', 'rd', 'road',
  'pharmacy', 'hospital', 'clinic', 'restaurant', 'cafe', 'bank', 'atm', 'hotel',
  'supermarket', 'store', 'shop', 'mall', 'school', 'university', 'mosque', 'church',
  'في', 'من', 'على', 'ال', 'فرع', 'شارع', 'مصر', 'القاهره', 'الجيزه', 'الاسكندريه',
  'المعادي', 'الدقي', 'صيدليه', 'صيدليات', 'مستشفي', 'عياده', 'مطعم', 'كافيه',
  'بنك', 'فندق', 'سوبرماركت', 'محل', 'متجر', 'مول', 'مدرسه', 'جامعه', 'مسجد', 'كنيسه',
]);

function normalizeText(value) {
  return (value || '')
    .toString()
    .trim()
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, '') // Arabic diacritics
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/[^\p{L}\p{N}\s]/gu, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function tokenize(value, { stripNoise = true } = {}) {
  const norm = normalizeText(value);
  if (!norm) return [];
  const raw = norm.split(' ').filter((t) => t.length >= 2);
  if (!stripNoise) return raw;
  const filtered = raw.filter((t) => !NOISE_WORDS.has(t));
  return filtered.length > 0 ? filtered : raw;
}

function diceBigrams(a, b) {
  if (!a || !b) return 0;
  if (a === b) return 1;
  if (a.length < 2 || b.length < 2) return 0;

  const bigramsA = new Map();
  for (let i = 0; i < a.length - 1; i += 1) {
    const bg = a.slice(i, i + 2);
    bigramsA.set(bg, (bigramsA.get(bg) || 0) + 1);
  }

  let intersections = 0;
  for (let i = 0; i < b.length - 1; i += 1) {
    const bg = b.slice(i, i + 2);
    const count = bigramsA.get(bg) || 0;
    if (count > 0) {
      bigramsA.set(bg, count - 1);
      intersections += 1;
    }
  }
  return (2 * intersections) / (a.length - 1 + b.length - 1);
}

function computeNameScore(sourceName, candidateName) {
  const aNorm = normalizeText(sourceName);
  const bNorm = normalizeText(candidateName);
  if (!aNorm || !bNorm) return 0;
  if (aNorm === bNorm) return 1;

  const aTokens = tokenize(sourceName);
  const bTokens = tokenize(candidateName);
  const aSet = new Set(aTokens);
  const bSet = new Set(bTokens);

  let common = 0;
  for (const t of aSet) {
    if (bSet.has(t)) common += 1;
  }
  const unionSize = new Set([...aSet, ...bSet]).size || 1;
  const jaccard = common / unionSize;
  const minSize = Math.min(aSet.size, bSet.size) || 1;
  const overlapCoeff = common / minSize;

  const aJoined = aTokens.join(' ');
  const bJoined = bTokens.join(' ');
  const bigramScore = diceBigrams(aJoined || aNorm, bJoined || bNorm);
  const containsBonus =
    (aNorm.includes(bNorm) || bNorm.includes(aNorm)) && Math.min(aNorm.length, bNorm.length) >= 4
      ? 0.2
      : 0;
  // Reward bilingual Google Places names where the core Arabic/English token matches 100%
  const tokenMatchScore = common > 0 && overlapCoeff === 1 ? Math.max(jaccard, 0.88) : jaccard;

  return Math.min(
    1,
    Number((Math.max(tokenMatchScore, bigramScore) * 0.85 + containsBonus).toFixed(3))
  );
}

function computeDistanceScore(distanceMeters) {
  if (!Number.isFinite(distanceMeters)) return 0.3;
  if (distanceMeters <= 50) return 1.0;
  if (distanceMeters <= 150) return 0.88;
  if (distanceMeters <= 400) return 0.68;
  if (distanceMeters <= 800) return 0.42;
  if (distanceMeters <= 1500) return 0.2;
  return 0.0;
}

function computeCategoryScore(sourceCategoryId, candidate) {
  if (!sourceCategoryId) return 0.5;
  const cfg = CATEGORY_CONFIG[sourceCategoryId];
  if (!cfg) return 0.5;
  const candTypes = new Set(
    [candidate.primaryType, ...(Array.isArray(candidate.types) ? candidate.types : [])]
      .filter(Boolean)
      .map((t) => t.toLowerCase())
  );
  if (candidate.categoryId === sourceCategoryId) return 1.0;
  if (cfg.googleTypes.some((gt) => candTypes.has(gt.toLowerCase()))) return 0.9;
  return 0.15;
}

function computeAddressScore(sourceAddress, candidateAddress) {
  if (!sourceAddress || !candidateAddress) return 0.4; // neutral when missing
  const aTokens = new Set(tokenize(sourceAddress));
  const bTokens = new Set(tokenize(candidateAddress));
  if (aTokens.size === 0 || bTokens.size === 0) return 0.4;
  let common = 0;
  for (const t of aTokens) {
    if (bTokens.has(t)) common += 1;
  }
  const denom = Math.min(aTokens.size, bTokens.size) || 1;
  return Number(Math.min(1, common / denom).toFixed(3));
}

/**
 * Evaluates a Google Places candidate against an existing DB place.
 * Returns { score, decision, breakdown, distanceMeters }.
 */
function scoreCandidateMatch(sourcePlace, candidate) {
  const distanceMeters = haversineMeters(
    Number(sourcePlace.lat),
    Number(sourcePlace.lon),
    Number(candidate.lat),
    Number(candidate.lon)
  );

  const nameScore = computeNameScore(sourcePlace.name, candidate.name);
  const distanceScore = computeDistanceScore(distanceMeters);
  const categoryScore = computeCategoryScore(sourcePlace.categoryId, candidate);
  const addressScore = computeAddressScore(sourcePlace.address, candidate.address);

  const weighted =
    nameScore * 0.5 + distanceScore * 0.3 + categoryScore * 0.12 + addressScore * 0.08;
  const score = Number(Math.max(0, Math.min(1, weighted)).toFixed(3));

  // Safety guard: never auto-match completely different names or very far locations
  let decision = 'no_match';
  if (score >= MATCH_THRESHOLD_AUTO && nameScore >= 0.45 && (distanceMeters === null || distanceMeters <= 1000)) {
    decision = 'matched';
  } else if (score >= MATCH_THRESHOLD_REVIEW && (nameScore >= 0.3 || distanceScore >= 0.68)) {
    decision = 'manual_review';
  }

  return {
    score,
    decision,
    distanceMeters,
    breakdown: {
      nameScore,
      distanceScore,
      categoryScore,
      addressScore,
    },
  };
}

function selectBestMatch(sourcePlace, candidates = []) {
  if (!Array.isArray(candidates) || candidates.length === 0) {
    return null;
  }

  const ranked = candidates
    .map((candidate) => ({
      candidate,
      ...scoreCandidateMatch(sourcePlace, candidate),
    }))
    .sort((a, b) => b.score - a.score);

  return {
    best: ranked[0],
    alternatives: ranked.slice(1, 3),
  };
}

module.exports = {
  MATCH_THRESHOLD_AUTO,
  MATCH_THRESHOLD_REVIEW,
  normalizeText,
  scoreCandidateMatch,
  selectBestMatch,
};
