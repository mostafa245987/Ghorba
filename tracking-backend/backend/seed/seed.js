/* eslint-disable no-console */
require('dotenv').config();
const { connectDB, disconnectDB } = require('../src/config/db');
const { validateEnv } = require('../src/config/env');
const User = require('../src/models/User');
const Technician = require('../src/models/Technician');
const Order = require('../src/models/Order');
const Message = require('../src/models/Message');
const SupportRequest = require('../src/models/SupportRequest');
const { ROLES, ORDER_STATUSES } = require('../src/utils/constants');
const { computeTrackingMetrics } = require('../src/services/distance.service');
const { formatArabicTime } = require('../src/services/order.service');

/**
 * Coordinates in Maadi, Cairo chosen so initial Haversine distance is ~450m
 * matching the Flutter tracking screen banner ("الفني على بعد 450 متر • المعادي").
 */
const CUSTOMER_COORDS = [31.2584, 29.9602]; // [lng, lat] - Street 10, Maadi
const TECHNICIAN_COORDS = [31.2618, 29.9630]; // [lng, lat] - ~452m northeast

const DEMO_PASSWORD = process.env.SEED_DEMO_PASSWORD || 'Moghtareb@123';

const upsertUser = async ({ email, phone, fullName, role, defaultAddress }) => {
  let user = await User.findOne({ email });
  if (!user) {
    user = await User.create({
      fullName,
      email,
      phone,
      password: DEMO_PASSWORD,
      role,
      defaultAddress,
    });
    console.log(`[Seed] Created user: ${email} (${role})`);
  } else {
    console.log(`[Seed] Existing user kept: ${email} (${role})`);
  }
  return user;
};

const runSeed = async () => {
  try {
    validateEnv({ requireMongo: true });
    await connectDB();

    // 1. Sample Customer
    const customer = await upsertUser({
      fullName: 'أحمد محمود',
      email: 'customer@moghtareb.app',
      phone: '01001112233',
      role: ROLES.CUSTOMER,
      defaultAddress: {
        label: 'ش 10',
        street: 'شارع 10',
        neighborhood: 'المعادي',
        city: 'القاهرة',
        location: { type: 'Point', coordinates: CUSTOMER_COORDS },
      },
    });

    // 2. Sample Technician User (replace displayName/phone to match your local mock_data.dart if desired)
    const techUser = await upsertUser({
      fullName: 'م. محمود حسن',
      email: 'tech@moghtareb.app',
      phone: '01004445566',
      role: ROLES.TECHNICIAN,
      defaultAddress: {
        label: 'مركز المعادي',
        street: 'شارع 9',
        neighborhood: 'المعادي',
        city: 'القاهرة',
        location: { type: 'Point', coordinates: TECHNICIAN_COORDS },
      },
    });

    // 3. Sample Support Supervisor
    await upsertUser({
      fullName: 'مشرف دعم حي المعادي',
      email: 'support@moghtareb.app',
      phone: '01007778899',
      role: ROLES.SUPPORT,
      defaultAddress: {
        label: 'مكتب المعادي',
        street: 'شارع النصر',
        neighborhood: 'المعادي',
        city: 'القاهرة',
        location: { type: 'Point', coordinates: [31.268, 29.964] },
      },
    });

    // 4. Technician Profile (matches "★ 4.9 في سباكة وكهرباء معتمد (184 تقييم حقيقي)")
    let technician = await Technician.findOne({ user: techUser._id });
    if (!technician) {
      technician = await Technician.create({
        user: techUser._id,
        displayName: 'م. محمود حسن',
        phone: '01004445566',
        title: 'سباكة وكهرباء معتمد',
        skills: ['سباكة', 'كهرباء'],
        bio: 'فني صيانة منزلية معتمد لدى منصة مغترب بخبرة 8 سنوات في السباكة والكهرباء بحي المعادي.',
        neighborhood: 'المعادي',
        rating: 4.9,
        reviewsCount: 184,
        completedJobsCount: 216,
        vehicleType: 'scooter',
        nationalIdVerified: true,
        isAvailable: true,
        currentLocation: { type: 'Point', coordinates: TECHNICIAN_COORDS },
        lastLocationUpdatedAt: new Date(),
      });
      console.log(`[Seed] Created technician profile: ${technician.displayName}`);
    } else {
      console.log(`[Seed] Existing technician kept: ${technician.displayName}`);
    }

    // 5. Order #9284 (matches "طلب صيانة طارئة #9284" in tracking_screen.dart)
    let order = await Order.findOne({ orderNumber: '9284' });
    if (!order) {
      const confirmedAt = new Date(Date.now() - 15 * 60 * 1000);
      const onTheWayAt = new Date(Date.now() - 5 * 60 * 1000);
      const metrics = computeTrackingMetrics(TECHNICIAN_COORDS, CUSTOMER_COORDS);

      order = new Order({
        orderNumber: '9284',
        customer: customer._id,
        technician: technician._id,
        serviceCategory: 'سباكة وكهرباء',
        orderType: 'emergency',
        orderTypeLabel: 'طلب صيانة طارئة',
        issueDescription: 'تسريب مياه أسفل حوض المطبخ ومراجعة قاطع كهربائي.',
        status: ORDER_STATUSES.ON_THE_WAY,
        securityCode: 'MGT-4829',
        customerAddress: {
          label: 'ش 10',
          street: 'شارع 10',
          neighborhood: 'المعادي',
          city: 'القاهرة',
          building: '14',
          apartment: '6',
          notes: 'الدور الثالث، شقة يمين السلم',
        },
        customerLocation: { type: 'Point', coordinates: CUSTOMER_COORDS },
        technicianLocation: { type: 'Point', coordinates: TECHNICIAN_COORDS },
        technicianLocationUpdatedAt: onTheWayAt,
        distanceMeters: metrics.distanceMeters,
        etaMinutes: metrics.etaMinutes,
        estimatedArrivalAt: metrics.estimatedArrivalAt,
        pricing: {
          currency: 'EGP',
          currencyLabelAr: 'ج.م',
          inspectionFeeEgp: 50,
          inspectionFeeDeductedOnRepair: true,
          estimatedRepairCostEgp: null,
          partsCostEgp: 0,
          laborCostEgp: 0,
          discountEgp: 0,
          finalRepairCostEgp: null,
          paymentMethods: ['cash', 'instapay_wallet'],
          selectedPaymentMethod: null,
          paymentStatus: 'pending',
        },
        warranty: {
          durationDays: 14,
          labelAr: 'ضمان 14 يوم',
        },
        supportSupervisor: {
          areaLabelAr: 'مشرف دعم حي المعادي جاهز للتواصل فوراً.',
          isOnline: true,
        },
      });

      order.appendTimelineEvent(ORDER_STATUSES.CONFIRMED, {
        badgeText: formatArabicTime(confirmedAt),
        timestamp: confirmedAt,
        updatedBy: techUser._id,
      });
      order.appendTimelineEvent(ORDER_STATUSES.ON_THE_WAY, {
        badgeText: `وصول متوقع ${formatArabicTime(metrics.estimatedArrivalAt)}`,
        timestamp: onTheWayAt,
        updatedBy: techUser._id,
      });

      await order.save();
      console.log(`[Seed] Created order #${order.orderNumber} (id: ${order._id})`);
    } else {
      console.log(`[Seed] Existing order kept: #${order.orderNumber} (id: ${order._id})`);
    }

    // 6. Seed initial chat message if none exist for order #9284
    const msgCount = await Message.countDocuments({ order: order._id });
    if (msgCount === 0) {
      await Message.create({
        order: order._id,
        sender: techUser._id,
        receiver: customer._id,
        senderRole: ROLES.TECHNICIAN,
        content: 'أنا في الطريق إليك بالسكوتر، تقريباً أمام أول شارع 10 وسأصل خلال دقائق.',
        messageType: 'text',
      });
      console.log('[Seed] Seeded initial technician message for order #9284');
    }

    // 7. Ensure clean report on existing support tickets
    const supportCount = await SupportRequest.countDocuments({ order: order._id });
    console.log(`[Seed] Existing support tickets for order #9284: ${supportCount}`);

    console.log('\n========================================');
    console.log('Seed completed successfully!');
    console.log('Demo Credentials (change password in production):');
    console.log(`  Customer   : customer@moghtareb.app / ${DEMO_PASSWORD}`);
    console.log(`  Technician : tech@moghtareb.app     / ${DEMO_PASSWORD}`);
    console.log(`  Support    : support@moghtareb.app  / ${DEMO_PASSWORD}`);
    console.log(`  Order ID   : ${order._id}`);
    console.log(`  Order #    : ${order.orderNumber}`);
    console.log(`  Tech Code  : MGT-4829 (returned ONLY to authenticated customer)`);
    console.log('========================================\n');
  } catch (err) {
    console.error('[Seed] Failed:', err);
    process.exitCode = 1;
  } finally {
    await disconnectDB();
  }
};

runSeed();
