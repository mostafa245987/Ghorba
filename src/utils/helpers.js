const { AppError } = require('../middleware/errorHandler');
const { buildDynamicDistrictContent } = require('../services/placesApi');

function normalizeArabicText(value) {
  return (value || '')
    .toString()
    .trim()
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, '')
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/^محافظه\s+/g, '')
    .replace(/\s+/g, ' ');
}

/**
 * Finds a governorate or district by id, 'current', or normalized Arabic name
 * (e.g. 'aswan', 'أسوان', 'اسوان', 'محافظة أسوان', 'dokki-giza', 'الدقي').
 */
function resolveGovernorate(db, identifier, fallbackId) {
  const target = (identifier || fallbackId || 'maadi-cairo').toString().trim();

  if (target === 'current') {
    const current = db.governorates.find((g) => g.id === fallbackId);
    if (current) return current;
  }

  const lower = target.toLowerCase();
  const norm = normalizeArabicText(target);

  // 1. Exact ID or normalized district match first (so "الدقي" picks Dokki before Giza)
  const exact = db.governorates.find(
    (g) =>
      g.id.toLowerCase() === lower ||
      normalizeArabicText(g.district) === norm ||
      normalizeArabicText(g.displayName) === norm ||
      normalizeArabicText(`${g.city} - ${g.district}`) === norm
  );
  if (exact) return exact;

  // 2. Match by governorate or city name (preferring the governorate capital record)
  const byGovOrCity =
    db.governorates.find(
      (g) =>
        normalizeArabicText(g.governorate) === norm &&
        normalizeArabicText(g.district) === normalizeArabicText(g.city)
    ) ||
    db.governorates.find(
      (g) =>
        normalizeArabicText(g.city) === norm ||
        normalizeArabicText(g.governorate) === norm
    );

  if (byGovOrCity) return byGovOrCity;

  throw new AppError(`المحافظة أو الحي غير موجود: ${target}`, 404);
}

function getCompletedTaskIdsForGov(user, governorateId, validTaskIds) {
  const progressMap = user.checklistProgress || {};
  const completedIds = Array.isArray(progressMap[governorateId])
    ? progressMap[governorateId]
    : [];
  const validSet = new Set(validTaskIds);
  return completedIds.filter((id) => validSet.has(id));
}

function getChecklistTasksForGov(db, gov) {
  const existing = db.checklistTasks
    .filter((t) => t.governorateId === gov.id)
    .sort((a, b) => a.order - b.order);

  if (existing.length > 0) return existing;

  return buildDynamicDistrictContent(gov.district, gov.city).defaultChecklist.map((t) => ({
    ...t,
    id: `${gov.id}-task-${t.order}`,
    governorateId: gov.id,
  }));
}

function getTipsForGov(db, gov) {
  const existing = db.tips
    .filter((t) => t.governorateId === gov.id)
    .sort((a, b) => a.number - b.number);

  if (existing.length > 0) return existing;

  return buildDynamicDistrictContent(gov.district, gov.city).defaultTips.map((tip) => ({
    ...tip,
    id: `${gov.id}-tip-${tip.number}`,
    governorateId: gov.id,
  }));
}

module.exports = {
  resolveGovernorate,
  getCompletedTaskIdsForGov,
  getChecklistTasksForGov,
  getTipsForGov,
  normalizeArabicText,
};
