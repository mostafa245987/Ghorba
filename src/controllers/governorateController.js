const { getDb, saveDb } = require('../config/db');
const { AppError } = require('../middleware/errorHandler');
const {
  resolveGovernorate,
  getCompletedTaskIdsForGov,
  getChecklistTasksForGov,
  getTipsForGov,
} = require('../utils/helpers');
const { searchEgyptianLocations, reverseGeocode } = require('../services/placesApi');
const { isValidCoordinates } = require('../services/geoUtils');

function buildChecklistPayload(db, user, gov) {
  const tasks = getChecklistTasksForGov(db, gov);
  const completedIds = getCompletedTaskIdsForGov(
    user,
    gov.id,
    tasks.map((t) => t.id)
  );
  const completedSet = new Set(completedIds);

  const totalCount = tasks.length;
  const completedCount = completedIds.length;
  const progress = totalCount === 0 ? 0 : Number((completedCount / totalCount).toFixed(2));

  return {
    completedCount,
    totalCount,
    progress,
    progressLabel: `أنجز ${completedCount} من ${totalCount}`,
    items: tasks.map((task) => ({
      ...task,
      isDone: completedSet.has(task.id),
    })),
  };
}

function getEmergencyForGov(db, govId) {
  return db.emergencyContacts.filter(
    (c) => c.governorateId === null || c.governorateId === govId
  );
}

function listGovernorates(req, res) {
  const db = getDb();
  const selectedId = req.user.selectedGovernorateId;

  res.json({
    success: true,
    data: db.governorates.map((g) => ({
      id: g.id,
      city: g.city,
      district: g.district,
      displayName: g.displayName,
      lat: g.lat,
      lon: g.lon,
      updatedAtLabel: g.updatedAtLabel,
      isSelected: g.id === selectedId,
      isGuideSaved: (req.user.savedGuideIds || []).includes(g.id),
    })),
  });
}

async function searchLocations(req, res, next) {
  try {
    const q = (req.query.q || '').toString().trim();
    if (q.length < 2) {
      return res.json({ success: true, data: [] });
    }
    const results = await searchEgyptianLocations(q);
    return res.json({
      success: true,
      meta: { query: q, total: results.length, source: 'openstreetmap' },
      data: results,
    });
  } catch (err) {
    return next(err);
  }
}

async function reverseGeocodeLocation(req, res, next) {
  try {
    const { lat, lon } = req.query;
    if (!isValidCoordinates(lat, lon)) {
      throw new AppError('يرجى إرسال إحداثيات صالحة (lat, lon)', 400);
    }
    const result = await reverseGeocode(lat, lon);
    res.json({
      success: true,
      data: result,
    });
  } catch (err) {
    next(err);
  }
}

/**
 * GET /api/governorates/:id/guide
 * Aggregate payload tailored for Flutter's GovernorateDetailScreen (Screens 5 & 6).
 */
function getGovernorateGuide(req, res, next) {
  try {
    const db = getDb();
    const user = req.user;
    const gov = resolveGovernorate(db, req.params.id, user.selectedGovernorateId);

    const emergencyContacts = getEmergencyForGov(db, gov.id);
    const checklist = buildChecklistPayload(db, user, gov);
    const tips = getTipsForGov(db, gov);
    const isGuideSaved = (user.savedGuideIds || []).includes(gov.id);

    res.json({
      success: true,
      data: {
        governorate: {
          id: gov.id,
          city: gov.city,
          district: gov.district,
          displayName: gov.displayName,
          lat: gov.lat,
          lon: gov.lon,
        },
        screenTitle: 'كتيب البداية السريعة',
        shareLabel: `دليل البداية السريعة في ${gov.district}`,
        welcomeCard: {
          title: gov.welcomeTitle || `أهلاً بيك في ${gov.district}! 👋`,
          description:
            gov.welcomeDescription ||
            `علشان متتوهش في أول أيامك في ${gov.district}، جمعنالك أهم الخطوات وأرقام الطوارئ ونصائح أهل المنطقة خطوة بخطوة.`,
          communityBadge: gov.communityBadge || `دليل مجتمعي محدّث من سكان ${gov.district}`,
          updatedAtLabel: gov.updatedAtLabel || 'محدث الآن',
        },
        emergencySection: {
          title: 'SOS طوارئ المغترب السريعة',
          contacts: emergencyContacts,
        },
        checklist,
        tipsSection: {
          title: `نصائح أهل ${gov.district} للوافد الجديد 💡`,
          items: tips,
        },
        isGuideSaved,
      },
    });
  } catch (err) {
    next(err);
  }
}

function getEmergencyContacts(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(db, req.params.id, req.user.selectedGovernorateId);
    res.json({
      success: true,
      meta: { governorateId: gov.id, district: gov.district },
      data: getEmergencyForGov(db, gov.id),
    });
  } catch (err) {
    next(err);
  }
}

function getChecklist(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(db, req.params.id, req.user.selectedGovernorateId);
    res.json({
      success: true,
      meta: { governorateId: gov.id, district: gov.district },
      data: buildChecklistPayload(db, req.user, gov),
    });
  } catch (err) {
    next(err);
  }
}

function toggleChecklistTask(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(db, req.params.id, req.user.selectedGovernorateId);
    const tasks = getChecklistTasksForGov(db, gov);
    const task = tasks.find((t) => t.id === req.params.taskId);

    if (!task) {
      throw new AppError('المهمة غير موجودة في دليل هذه المنطقة', 404);
    }

    if (!req.user.checklistProgress || typeof req.user.checklistProgress !== 'object') {
      req.user.checklistProgress = {};
    }
    if (!Array.isArray(req.user.checklistProgress[gov.id])) {
      req.user.checklistProgress[gov.id] = [];
    }

    const list = req.user.checklistProgress[gov.id];
    const idx = list.indexOf(task.id);
    let isDone;
    if (idx >= 0) {
      list.splice(idx, 1);
      isDone = false;
    } else {
      list.push(task.id);
      isDone = true;
    }

    saveDb(db);

    res.json({
      success: true,
      message: isDone ? 'تم إنجاز المهمة بنجاح' : 'تم إلغاء تحديد المهمة',
      data: {
        taskId: task.id,
        isDone,
        checklist: buildChecklistPayload(db, req.user, gov),
      },
    });
  } catch (err) {
    next(err);
  }
}

function setChecklistTaskState(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(db, req.params.id, req.user.selectedGovernorateId);
    const tasks = getChecklistTasksForGov(db, gov);
    const task = tasks.find((t) => t.id === req.params.taskId);

    if (!task) {
      throw new AppError('المهمة غير موجودة في دليل هذه المنطقة', 404);
    }

    if (typeof req.body?.isDone !== 'boolean') {
      throw new AppError('يرجى إرسال حقل isDone بقيمة منطقية (true/false)', 400);
    }

    if (!req.user.checklistProgress || typeof req.user.checklistProgress !== 'object') {
      req.user.checklistProgress = {};
    }
    if (!Array.isArray(req.user.checklistProgress[gov.id])) {
      req.user.checklistProgress[gov.id] = [];
    }

    const list = req.user.checklistProgress[gov.id];
    const idx = list.indexOf(task.id);

    if (req.body.isDone && idx === -1) {
      list.push(task.id);
    } else if (!req.body.isDone && idx >= 0) {
      list.splice(idx, 1);
    }

    saveDb(db);

    res.json({
      success: true,
      data: {
        taskId: task.id,
        isDone: req.body.isDone,
        checklist: buildChecklistPayload(db, req.user, gov),
      },
    });
  } catch (err) {
    next(err);
  }
}

function getTips(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(db, req.params.id, req.user.selectedGovernorateId);
    const tips = getTipsForGov(db, gov);

    res.json({
      success: true,
      meta: { governorateId: gov.id, district: gov.district },
      data: tips,
    });
  } catch (err) {
    next(err);
  }
}

function toggleSaveGuide(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(db, req.params.id, req.user.selectedGovernorateId);

    if (!Array.isArray(req.user.savedGuideIds)) {
      req.user.savedGuideIds = [];
    }

    const idx = req.user.savedGuideIds.indexOf(gov.id);
    let isGuideSaved;
    if (idx >= 0) {
      req.user.savedGuideIds.splice(idx, 1);
      isGuideSaved = false;
    } else {
      req.user.savedGuideIds.push(gov.id);
      isGuideSaved = true;
    }

    saveDb(db);

    res.json({
      success: true,
      message: isGuideSaved
        ? `تم حفظ دليل ${gov.district} في المفضلة`
        : 'تم إزالة الدليل من المفضلة',
      data: {
        governorateId: gov.id,
        isGuideSaved,
        savedGuideIds: req.user.savedGuideIds,
      },
    });
  } catch (err) {
    next(err);
  }
}

module.exports = {
  listGovernorates,
  searchLocations,
  reverseGeocodeLocation,
  getGovernorateGuide,
  getEmergencyContacts,
  getChecklist,
  toggleChecklistTask,
  setChecklistTaskState,
  getTips,
  toggleSaveGuide,
};
