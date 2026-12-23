const { Readable } = require('stream');
const { getDb, saveDb } = require('../config/db');
const { AppError } = require('../middleware/errorHandler');
const {
  resolveGovernorate,
  getCompletedTaskIdsForGov,
  getChecklistTasksForGov,
} = require('../utils/helpers');
const {
  fetchLivePlaces,
  resolvePlaceDetails,
  getCacheStats,
} = require('../services/placesApi');
const {
  isGooglePlacesEnabled,
  fetchGooglePhotoStream,
} = require('../services/googlePlaces');
const { isValidCoordinates, haversineMeters, formatDistanceAr } = require('../services/geoUtils');
const { CATEGORY_LIST } = require('../services/categoryConfig');
const { getLiveEnrichedDisplayData } = require('../services/enrichmentAgent');

function attachSavedFlag(places, user) {
  const savedSet = new Set(user.savedPlaceIds || []);
  return places.map((p) => ({
    ...p,
    isSaved: savedSet.has(p.id),
  }));
}

function getEffectiveCoords(req, gov) {
  const qLat = req.query.lat;
  const qLon = req.query.lon;
  if (qLat !== undefined && qLon !== undefined && isValidCoordinates(qLat, qLon)) {
    return { lat: Number(qLat), lon: Number(qLon) };
  }
  return { lat: gov.lat, lon: gov.lon };
}

/**
 * GET /api/home
 * Aggregate payload for HomeScreen powered exclusively by real nearby places APIs.
 */
async function getHomeDashboard(req, res, next) {
  try {
    const db = getDb();
    const user = req.user;
    const gov = resolveGovernorate(db, req.query.governorateId, user.selectedGovernorateId);
    const { lat, lon } = getEffectiveCoords(req, gov);

    const search = (req.query.search || '').toString();
    const categoryId = (req.query.categoryId || '').toString();
    const page = Number.parseInt(req.query.page, 10) || 1;
    const limit = Number.parseInt(req.query.limit, 10) || 6;
    const radius = Number.parseInt(req.query.radius, 10) || 2500;
    const refresh = req.query.refresh === 'true';
    const skipLive = req.query.live === 'false';

    const govTasks = getChecklistTasksForGov(db, gov);
    const completedIds = getCompletedTaskIdsForGov(
      user,
      gov.id,
      govTasks.map((t) => t.id)
    );

    const liveResult = skipLive
      ? {
          places: [],
          source: 'disabled',
          cached: false,
          providersTried: [],
          fetchedAt: null,
          page: 1,
          limit,
          total: 0,
          hasMore: false,
          nextPage: null,
        }
      : await fetchLivePlaces({
          lat,
          lon,
          district: gov.district,
          city: gov.city,
          categoryId,
          search,
          radius,
          page,
          limit,
          refresh,
        });

    const nearbyPlaces = attachSavedFlag(liveResult.places, user);
    const unreadNotifications = db.notifications.filter(
      (n) => n.userId === user.id && !n.isRead
    ).length;

    res.json({
      success: true,
      data: {
        user: {
          id: user.id,
          firstName: user.firstName,
          fullName: user.fullName,
          unreadNotifications,
        },
        location: {
          governorateId: gov.id,
          country: gov.country || 'مصر',
          governorate: gov.governorate || gov.city,
          city: gov.city,
          district: gov.district,
          displayName: gov.displayName,
          lat,
          lon,
        },
        availableGovernorates: db.governorates.map((g) => ({
          id: g.id,
          city: g.city,
          district: g.district,
          displayName: g.displayName,
          isSelected: g.id === gov.id,
        })),
        featuredGuide: {
          governorateId: gov.id,
          badge: 'دليل المغترب الجديد',
          title: gov.featuredGuideTitle || `أنا جديد هنا في ${gov.district}`,
          description:
            gov.featuredGuideDescription ||
            `خريطة تفاعلية لأول ٧ أيام في ${gov.district}: محطات المواصلات، الصيدليات، المطاعم، وأهم نصائح السكان.`,
          updatedLabel: gov.featuredUpdatedLabel || 'أماكن حقيقية محدثة',
          readTimeLabel: gov.readTimeLabel || 'قراءة ٤ دقائق',
          isSaved: (user.savedGuideIds || []).includes(gov.id),
          completedTasks: completedIds.length,
          totalTasks: govTasks.length,
        },
        categories: CATEGORY_LIST,
        nearbyPlacesSource: liveResult.source,
        nearbyPlacesMeta: {
          source: liveResult.source,
          cached: liveResult.cached,
          fetchedAt: liveResult.fetchedAt,
          providersTried: liveResult.providersTried,
          page: liveResult.page,
          limit: liveResult.limit,
          total: liveResult.total,
          hasMore: liveResult.hasMore,
          nextPage: liveResult.nextPage,
        },
        nearbyPlaces,
        dailyTip: {
          title: gov.dailyTipTitle || `نصيحة مغترب اليوم ب${gov.district}`,
          body:
            gov.dailyTipBody ||
            `ابدأ باستكشاف أقرب صيدلية ومواصلات حول سكنك في ${gov.district} واحفظ الأماكن المهمة في المفضلة.`,
        },
        providers: {
          primary: isGooglePlacesEnabled() ? 'google_places' : 'overpass',
          fallback: 'nominatim',
          googlePlacesEnabled: isGooglePlacesEnabled(),
        },
      },
    });
  } catch (err) {
    next(err);
  }
}

function getCategories(_req, res) {
  res.json({
    success: true,
    data: CATEGORY_LIST,
  });
}

async function getPlaces(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(
      db,
      req.query.governorateId,
      req.user.selectedGovernorateId
    );
    const { lat, lon } = getEffectiveCoords(req, gov);

    const liveResult = await fetchLivePlaces({
      lat,
      lon,
      district: gov.district,
      city: gov.city,
      categoryId: req.query.categoryId || '',
      search: req.query.search || '',
      radius: Number.parseInt(req.query.radius, 10) || 2500,
      page: Number.parseInt(req.query.page, 10) || 1,
      limit: Number.parseInt(req.query.limit, 10) || 10,
      refresh: req.query.refresh === 'true',
    });

    res.json({
      success: true,
      meta: {
        governorateId: gov.id,
        district: gov.district,
        lat,
        lon,
        source: liveResult.source,
        cached: liveResult.cached,
        fetchedAt: liveResult.fetchedAt,
        providersTried: liveResult.providersTried,
        duplicatesRemoved: liveResult.duplicatesRemoved || 0,
        autoRegistered: liveResult.autoRegistered || null,
        page: liveResult.page,
        limit: liveResult.limit,
        total: liveResult.total,
        hasMore: liveResult.hasMore,
        nextPage: liveResult.nextPage,
      },
      data: attachSavedFlag(liveResult.places, req.user),
    });
  } catch (err) {
    next(err);
  }
}

async function getPlaceById(req, res, next) {
  try {
    const db = getDb();
    const gov = resolveGovernorate(db, req.query.governorateId, req.user.selectedGovernorateId);
    const { lat, lon } = getEffectiveCoords(req, gov);
    const placeId = req.params.placeId;

    // Fetch live Google Places details if placeId is linked to a persistent googlePlaceId
    const enrichedLive = await getLiveEnrichedDisplayData(placeId, { userLat: lat, userLon: lon });
    let place = enrichedLive?.data || (await resolvePlaceDetails(placeId, { userLat: lat, userLon: lon }));

    if (!place) {
      place = (req.user.savedPlaces || []).find((p) => p.id === placeId) || null;
      if (place && isValidCoordinates(lat, lon) && isValidCoordinates(place.lat, place.lon)) {
        const d = haversineMeters(lat, lon, Number(place.lat), Number(place.lon));
        place = { ...place, distanceMeters: d, distance: formatDistanceAr(d) };
      }
    }

    if (!place) {
      throw new AppError('المكان غير موجود أو انتهت صلاحية بياناته المؤقتة، يرجى تحديث القائمة', 404);
    }

    res.json({
      success: true,
      data: {
        ...place,
        googlePlaceId: enrichedLive?.googlePlaceId || place.googlePlaceId || null,
        policyCompliantStorage: enrichedLive?.policyCompliantStorage || null,
        isSaved: (req.user.savedPlaceIds || []).includes(place.id),
      },
    });
  } catch (err) {
    next(err);
  }
}

/**
 * GET /api/places/photo?ref=...&maxWidth=600
 * Server-side proxy for Google Places Photos so the API key stays strictly hidden.
 * Uses short private caching in compliance with Google Maps Platform Terms.
 */
async function proxyPlacePhoto(req, res, next) {
  try {
    const ref = (req.query.ref || '').toString().trim();
    if (!ref || !/^places\/[A-Za-z0-9_-]+\/photos\/[A-Za-z0-9_-]+$/.test(ref)) {
      throw new AppError('مرجع الصورة غير صالح', 400);
    }
    if (!isGooglePlacesEnabled()) {
      throw new AppError('Google Places غير مفعّل على السيرفر', 503);
    }

    const upstream = await fetchGooglePhotoStream(ref, req.query.maxWidth || 600);
    if (!upstream.ok) {
      throw new AppError('تعذر جلب الصورة من المصدر', upstream.status);
    }

    res.setHeader('Content-Type', upstream.headers.get('content-type') || 'image/jpeg');
    res.setHeader('Cache-Control', 'private, max-age=300, must-revalidate');

    if (upstream.body) {
      Readable.fromWeb(upstream.body).pipe(res);
    } else {
      const buf = Buffer.from(await upstream.arrayBuffer());
      res.end(buf);
    }
  } catch (err) {
    next(err);
  }
}

function getPlacesStatus(_req, res) {
  res.json({
    success: true,
    data: getCacheStats(),
  });
}

async function togglePlaceBookmark(req, res, next) {
  try {
    const db = getDb();
    const placeId = req.params.placeId;
    const bodyPlace = req.body && typeof req.body.name === 'string' ? req.body : null;

    if (!Array.isArray(req.user.savedPlaceIds)) {
      req.user.savedPlaceIds = [];
    }
    if (!Array.isArray(req.user.savedPlaces)) {
      req.user.savedPlaces = [];
    }

    const idx = req.user.savedPlaceIds.indexOf(placeId);
    let isSaved;
    let displayName = bodyPlace?.name || 'المكان';

    if (idx >= 0) {
      const existing = req.user.savedPlaces.find((p) => p.id === placeId);
      if (existing?.name) displayName = existing.name;
      req.user.savedPlaceIds.splice(idx, 1);
      req.user.savedPlaces = req.user.savedPlaces.filter((p) => p.id !== placeId);
      isSaved = false;
    } else {
      const cachedPlace = await resolvePlaceDetails(placeId);
      const placeToStore = bodyPlace
        ? { ...(cachedPlace || {}), ...bodyPlace, id: placeId }
        : cachedPlace;
      if (!placeToStore || !placeToStore.name) {
        throw new AppError('بيانات المكان غير متوفرة للحفظ', 404);
      }
      displayName = placeToStore.name;
      // Google Maps Platform ToS compliance: do NOT permanently persist restricted Google content
      const isGoogle = placeToStore.source === 'google_places' || Boolean(placeToStore.googlePlaceId);
      const compliantRecord = isGoogle
        ? {
            id: placeId,
            googlePlaceId: placeToStore.googlePlaceId || null,
            name: placeToStore.name,
            categoryId: placeToStore.categoryId || null,
            categoryTitle: placeToStore.categoryTitle || null,
            badgeText: placeToStore.badgeText || null,
            lat: placeToStore.lat,
            lon: placeToStore.lon,
            source: 'google_places_ref', // Fetch fresh rating/photos/hours/reviews on demand
            isSaved: true,
          }
        : { ...placeToStore, isSaved: true };

      req.user.savedPlaceIds.push(placeId);
      req.user.savedPlaces = req.user.savedPlaces.filter((p) => p.id !== placeId);
      req.user.savedPlaces.push(compliantRecord);
      isSaved = true;
    }

    saveDb(db);

    res.json({
      success: true,
      message: isSaved
        ? `تم حفظ ${displayName} في المفضلة`
        : `تم إزالة ${displayName} من المفضلة`,
      data: {
        placeId,
        isSaved,
        savedPlaceIds: req.user.savedPlaceIds,
      },
    });
  } catch (err) {
    next(err);
  }
}

function getNotifications(req, res) {
  const db = getDb();
  const list = db.notifications
    .filter((n) => n.userId === req.user.id)
    .sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));

  res.json({
    success: true,
    meta: {
      total: list.length,
      unreadCount: list.filter((n) => !n.isRead).length,
    },
    data: list,
  });
}

function markNotificationRead(req, res, next) {
  try {
    const db = getDb();
    const notification = db.notifications.find(
      (n) => n.id === req.params.id && n.userId === req.user.id
    );
    if (!notification) {
      throw new AppError('الإشعار غير موجود', 404);
    }

    notification.isRead = true;
    saveDb(db);

    res.json({
      success: true,
      data: notification,
    });
  } catch (err) {
    next(err);
  }
}

module.exports = {
  getHomeDashboard,
  getCategories,
  getPlaces,
  getPlaceById,
  proxyPlacePhoto,
  getPlacesStatus,
  togglePlaceBookmark,
  getNotifications,
  markNotificationRead,
};
