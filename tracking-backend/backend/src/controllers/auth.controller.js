const jwt = require('jsonwebtoken');
const User = require('../models/User');
const Technician = require('../models/Technician');
const { env } = require('../config/env');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { sendSuccess } = require('../utils/response');
const { ROLES } = require('../utils/constants');

const signToken = (user) =>
  jwt.sign(
    {
      sub: user._id.toString(),
      role: user.role,
    },
    env.jwtSecret,
    { expiresIn: env.jwtExpiresIn }
  );

const register = asyncHandler(async (req, res) => {
  const { fullName, email, phone, password, role = ROLES.CUSTOMER, technicianProfile } = req.body;

  const existing = await User.findOne({ $or: [{ email }, { phone }] });
  if (existing) {
    throw new ApiError(409, 'البريد الإلكتروني أو رقم الهاتف مستخدم بالفعل / Email or phone already registered', {
      code: 'USER_EXISTS',
    });
  }

  const user = await User.create({
    fullName,
    email,
    phone,
    password,
    role,
  });

  let technician = null;
  if (role === ROLES.TECHNICIAN) {
    technician = await Technician.create({
      user: user._id,
      displayName: technicianProfile?.displayName || fullName,
      phone,
      title: technicianProfile?.title || 'سباكة وكهرباء معتمد',
      skills:
        Array.isArray(technicianProfile?.skills) && technicianProfile.skills.length > 0
          ? technicianProfile.skills
          : ['سباكة', 'كهرباء'],
      bio: technicianProfile?.bio || '',
      neighborhood: technicianProfile?.neighborhood || 'المعادي',
      vehicleType: technicianProfile?.vehicleType || 'scooter',
    });
  }

  const token = signToken(user);

  return sendSuccess(res, 201, 'تم إنشاء الحساب بنجاح / Account created successfully', {
    token,
    user: user.toJSON(),
    ...(technician ? { technician: technician.toJSON() } : {}),
  });
});

const login = asyncHandler(async (req, res) => {
  const { identifier, email, phone, password } = req.body;
  const loginValue = (identifier || email || phone || '').trim();

  if (!loginValue) {
    throw new ApiError(400, 'يرجى إدخال البريد الإلكتروني أو رقم الهاتف / Email or phone is required', {
      code: 'IDENTIFIER_REQUIRED',
    });
  }

  const filter = loginValue.includes('@')
    ? { email: loginValue.toLowerCase() }
    : { phone: loginValue };

  const user = await User.findOne(filter).select('+password');
  if (!user || !user.isActive) {
    throw new ApiError(401, 'بيانات الدخول غير صحيحة / Invalid credentials', {
      code: 'INVALID_CREDENTIALS',
    });
  }

  const isMatch = await user.comparePassword(password);
  if (!isMatch) {
    throw new ApiError(401, 'بيانات الدخول غير صحيحة / Invalid credentials', {
      code: 'INVALID_CREDENTIALS',
    });
  }

  user.lastLoginAt = new Date();
  await user.save({ validateBeforeSave: false });

  let technician = null;
  if (user.role === ROLES.TECHNICIAN) {
    technician = await Technician.findOne({ user: user._id });
  }

  const token = signToken(user);

  return sendSuccess(res, 200, 'تم تسجيل الدخول بنجاح / Login successful', {
    token,
    user: user.toJSON(),
    ...(technician ? { technician: technician.toJSON() } : {}),
  });
});

const getMe = asyncHandler(async (req, res) => {
  let technician = null;
  if (req.user.role === ROLES.TECHNICIAN) {
    technician = await Technician.findOne({ user: req.user._id });
  }

  return sendSuccess(res, 200, 'بيانات الحساب / Current user profile', {
    user: req.user.toJSON(),
    ...(technician ? { technician: technician.toJSON() } : {}),
  });
});

module.exports = { register, login, getMe };
