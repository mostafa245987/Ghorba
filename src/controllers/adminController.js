const { getDb } = require('../config/db');
const { AppError } = require('../middleware/errorHandler');
const {
  collectAllDatabasePlaces,
  processSinglePlace,
  startBackgroundEnrichment,
  stopBackgroundEnrichment,
  getJobStatus,
  verifyManualMatch,
  getLiveEnrichedDisplayData,
  buildEnrichmentReport,
} = require('../services/enrichmentAgent');

function getReport(req, res) {
  const report = buildEnrichmentReport({
    status: (req.query.status || '').toString().trim(),
    missing: (req.query.missing || '').toString().trim(),
    page: req.query.page,
    limit: req.query.limit,
  });
  res.json({ success: true, data: report });
}

function getJob(req, res) {
  res.json({ success: true, data: getJobStatus() });
}

function runAgent(req, res) {
  const { batchSize, delayMs, onlyPending, forceReprocess, placeIds } = req.body || {};
  const result = startBackgroundEnrichment({
    batchSize,
    delayMs,
    onlyPending: onlyPending !== false,
    forceReprocess: forceReprocess === true,
    placeIds: Array.isArray(placeIds) ? placeIds : null,
  });

  if (!result.started) {
    return res.status(409).json({
      success: false,
      message: 'الـ Agent يعمل بالفعل في الخلفية',
      data: result,
    });
  }

  return res.status(202).json({
    success: true,
    message: `تم تشغيل معالجة ${result.queuedCount} مكان في الخلفية`,
    data: result,
  });
}

function stopAgent(_req, res) {
  const result = stopBackgroundEnrichment();
  res.json({
    success: true,
    message: result.stopped ? 'تم إرسال طلب إيقاف المعالجة' : 'الـ Agent غير مشغّل حالياً',
    data: result,
  });
}

async function processOne(req, res, next) {
  try {
    const db = getDb();
    const allPlaces = collectAllDatabasePlaces(db);
    const place = allPlaces.find((p) => p.id === req.params.placeId);
    if (!place) {
      throw new AppError('المكان غير موجود في قاعدة البيانات', 404);
    }

    const record = await processSinglePlace(place, { persist: true });
    res.json({
      success: true,
      message: `تم تحديث حالة المكان: ${record.status}`,
      data: record,
    });
  } catch (err) {
    next(err);
  }
}

async function verifyMatch(req, res, next) {
  try {
    const { action, googlePlaceId } = req.body || {};
    const record = await verifyManualMatch(req.params.placeId, { action, googlePlaceId });
    if (!record) {
      throw new AppError('المكان غير موجود في قاعدة البيانات', 404);
    }

    res.json({
      success: true,
      message:
        action === 'approve'
          ? 'تم اعتماد المطابقة وربط googlePlaceId بنجاح'
          : 'تم رفض المرشح والإبقاء على بيانات OpenStreetMap',
      data: record,
    });
  } catch (err) {
    next(err);
  }
}

async function getLivePlace(req, res, next) {
  try {
    const lat = req.query.lat !== undefined ? Number(req.query.lat) : undefined;
    const lon = req.query.lon !== undefined ? Number(req.query.lon) : undefined;
    const result = await getLiveEnrichedDisplayData(req.params.placeId, {
      userLat: lat,
      userLon: lon,
    });
    if (!result) {
      throw new AppError('المكان غير موجود', 404);
    }
    res.json({ success: true, data: result });
  } catch (err) {
    next(err);
  }
}

module.exports = {
  getReport,
  getJob,
  runAgent,
  stopAgent,
  processOne,
  verifyMatch,
  getLivePlace,
};
