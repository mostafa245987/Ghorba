const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const { getDb, saveDb } = require('../config/db');
const { AppError } = require('../middleware/errorHandler');
const { signToken, sanitizeUser } = require('../middleware/auth');
const { resolveGovernorate } = require('../utils/helpers');
const { reverseGeocode, buildDynamicDistrictContent } = require('../services/placesApi');
const { isValidCoordinates } = require('../services/geoUtils');

async function resolveSignupGovernorate(db, { governorateId, governorate, lat, lon }) {
  if (lat !== undefined && lon !== undefined && isValidCoordinates(lat, lon)) {
    const geo = await reverseGeocode(lat, lon);
    let existing = db.governorates.find(
      (g) => g.id === geo.id || (g.district === geo.district && g.city === geo.city)
    );
    if (!existing) {
      const dynamic = buildDynamicDistrictContent(geo.district, geo.city);
      existing = {
        id: geo.id,
        country: geo.country || 'مصر',
        governorate: geo.governorate || geo.city,
        city: geo.city,
        district: geo.district,
        displayName: geo.displayName,
        lat: geo.lat,
        lon: geo.lon,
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
      db.governorates.push(existing);
    }
    return existing;
  }

  return resolveGovernorate(db, governorateId || governorate, 'maadi-cairo');
}

async function register(req, res, next) {
  try {
    const db = getDb();
    const { fullName, name, email, password, governorateId, governorate, lat, lon } =
      req.body || {};

    const resolvedName = (fullName || name || '').toString().trim();
    const normalizedEmail = (email || '').toString().trim().toLowerCase();
    const rawPassword = (password || '').toString();

    if (!resolvedName || !normalizedEmail || rawPassword.length < 6) {
      throw new AppError(
        'يرجى إدخال الاسم والبريد الإلكتروني وكلمة مرور لا تقل عن 6 أحرف',
        400
      );
    }

    const exists = db.users.some((u) => u.email.toLowerCase() === normalizedEmail);
    if (exists) {
      throw new AppError('البريد الإلكتروني مسجل بالفعل', 409);
    }

    const gov = await resolveSignupGovernorate(db, { governorateId, governorate, lat, lon });
    const firstName = resolvedName.split(/\s+/)[0];

    const newUser = {
      id: `user-${crypto.randomUUID().slice(0, 8)}`,
      fullName: resolvedName,
      firstName,
      email: normalizedEmail,
      passwordHash: bcrypt.hashSync(rawPassword, 10),
      selectedGovernorateId: gov.id,
      savedPlaceIds: [],
      savedPlaces: [],
      savedGuideIds: [],
      checklistProgress: {},
      createdAt: new Date().toISOString(),
    };

    db.users.push(newUser);
    saveDb(db);

    const token = signToken(newUser);
    res.status(201).json({
      success: true,
      message: 'تم إنشاء الحساب بنجاح',
      data: {
        token,
        user: {
          ...sanitizeUser(newUser),
          country: gov.country || 'مصر',
          governorate: gov.governorate || gov.city,
          city: gov.city,
          district: gov.district,
          displayName: gov.displayName,
        },
        location: {
          governorateId: gov.id,
          country: gov.country || 'مصر',
          governorate: gov.governorate || gov.city,
          city: gov.city,
          district: gov.district,
          displayName: gov.displayName,
          lat: gov.lat,
          lon: gov.lon,
        },
      },
    });
  } catch (err) {
    next(err);
  }
}

function login(req, res, next) {
  try {
    const db = getDb();
    const { email, password } = req.body || {};

    const normalizedEmail = (email || '').toString().trim().toLowerCase();
    const rawPassword = (password || '').toString();

    if (!normalizedEmail || !rawPassword) {
      throw new AppError('يرجى إدخال البريد الإلكتروني وكلمة المرور', 400);
    }

    const user = db.users.find((u) => u.email.toLowerCase() === normalizedEmail);
    if (!user || !bcrypt.compareSync(rawPassword, user.passwordHash)) {
      throw new AppError('البريد الإلكتروني أو كلمة المرور غير صحيحة', 401);
    }

    const gov = resolveGovernorate(db, user.selectedGovernorateId, 'maadi-cairo');
    const token = signToken(user);
    res.json({
      success: true,
      message: 'تم تسجيل الدخول بنجاح',
      data: {
        token,
        user: {
          ...sanitizeUser(user),
          country: gov.country || 'مصر',
          governorate: gov.governorate || gov.city,
          city: gov.city,
          district: gov.district,
          displayName: gov.displayName,
        },
        location: {
          governorateId: gov.id,
          country: gov.country || 'مصر',
          governorate: gov.governorate || gov.city,
          city: gov.city,
          district: gov.district,
          displayName: gov.displayName,
          lat: gov.lat,
          lon: gov.lon,
        },
      },
    });
  } catch (err) {
    next(err);
  }
}

function getMe(req, res) {
  const db = getDb();
  const gov = resolveGovernorate(db, req.user.selectedGovernorateId, 'maadi-cairo');
  const unreadNotifications = db.notifications.filter(
    (n) => n.userId === req.user.id && !n.isRead
  ).length;

  res.json({
    success: true,
    data: {
      authMode: req.authMode,
      user: {
        ...sanitizeUser(req.user),
        country: gov.country || 'مصر',
        governorate: gov.governorate || gov.city,
        city: gov.city,
        district: gov.district,
        displayName: gov.displayName,
        unreadNotifications,
      },
    },
  });
}

module.exports = {
  register,
  login,
  getMe,
};
