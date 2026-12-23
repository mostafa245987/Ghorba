const { getDb, saveDb } = require('../config/db');
const { AppError } = require('../middleware/errorHandler');
const { resolveGovernorate } = require('../utils/helpers');
const {
  buildDynamicDistrictContent,
  reverseGeocode,
} = require('../services/placesApi');
const { isValidCoordinates } = require('../services/geoUtils');

function upsertDynamicGovernorate(db, loc) {
  const cleanDistrict = loc.district.toString().trim();
  const cleanCity = (loc.city || 'مصر').toString().trim();
  const cleanDisplay = (loc.displayName || `${cleanDistrict}، ${cleanCity}`).toString().trim();

  let gov = db.governorates.find(
    (g) => g.id === loc.id || (g.district === cleanDistrict && g.city === cleanCity)
  );

  if (!gov) {
    const dynamic = buildDynamicDistrictContent(cleanDistrict, cleanCity);
    gov = {
      id: loc.id || `loc-${Date.now()}`,
      country: loc.country || 'مصر',
      governorate: loc.governorate || cleanCity,
      city: cleanCity,
      district: cleanDistrict,
      displayName: cleanDisplay,
      lat: Number.parseFloat(loc.lat),
      lon: Number.parseFloat(loc.lon),
      welcomeTitle: dynamic.welcomeTitle,
      welcomeDescription: dynamic.welcomeDescription,
      communityBadge: dynamic.communityBadge,
      updatedAtLabel: dynamic.updatedAtLabel,
      featuredGuideTitle: dynamic.featuredGuideTitle,
      featuredGuideDescription: dynamic.featuredGuideDescription,
      featuredUpdatedLabel: dynamic.featuredUpdatedLabel,
      readTimeLabel: dynamic.readTimeLabel,
      dailyTipTitle: dynamic.dailyTipTitle,
      dailyTipBody: dynamic.dailyTipBody,
    };
    db.governorates.push(gov);
  } else if (isValidCoordinates(loc.lat, loc.lon)) {
    gov.lat = Number.parseFloat(loc.lat);
    gov.lon = Number.parseFloat(loc.lon);
  }

  return gov;
}

async function updateLocation(req, res, next) {
  try {
    const db = getDb();
    const body = req.body || {};
    const identifier = body.governorateId || body.governorate;

    let gov = null;

    // 1. Automatic GPS coordinates -> reverse geocode to country/governorate/city/neighborhood
    if (body.lat !== undefined && body.lon !== undefined) {
      if (!isValidCoordinates(body.lat, body.lon)) {
        throw new AppError('إحداثيات GPS غير صالحة', 400);
      }
      const geo = await reverseGeocode(body.lat, body.lon);
      gov = upsertDynamicGovernorate(db, geo);
    } else if (body.customLocation && body.customLocation.district) {
      // 2. Manual location picked from Nominatim search
      gov = upsertDynamicGovernorate(db, body.customLocation);
    } else if (identifier) {
      // 3. Manual selection from known governorates list
      gov = resolveGovernorate(db, identifier);
    } else {
      throw new AppError('يرجى إرسال governorateId أو إحداثيات (lat, lon) أو customLocation', 400);
    }

    req.user.selectedGovernorateId = gov.id;
    saveDb(db);

    res.json({
      success: true,
      message: `تم تحديد المنطقة: ${gov.displayName}`,
      data: {
        governorateId: gov.id,
        country: gov.country || 'مصر',
        governorate: gov.governorate || gov.city,
        city: gov.city,
        district: gov.district,
        displayName: gov.displayName,
        lat: gov.lat,
        lon: gov.lon,
      },
    });
  } catch (err) {
    next(err);
  }
}

function getFavorites(req, res) {
  const savedPlaceSet = new Set(req.user.savedPlaceIds || []);
  const savedPlaces = (req.user.savedPlaces || [])
    .filter((p) => savedPlaceSet.has(p.id))
    .map((p) => ({ ...p, isSaved: true }));

  const db = getDb();
  const savedGuideSet = new Set(req.user.savedGuideIds || []);
  const savedGuides = db.governorates
    .filter((g) => savedGuideSet.has(g.id))
    .map((g) => ({
      id: g.id,
      city: g.city,
      district: g.district,
      displayName: g.displayName,
      updatedAtLabel: g.updatedAtLabel,
      isGuideSaved: true,
    }));

  res.json({
    success: true,
    data: {
      savedPlaces,
      savedGuides,
    },
  });
}

module.exports = {
  updateLocation,
  getFavorites,
};
