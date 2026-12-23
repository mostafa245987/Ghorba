const Technician = require('../models/Technician');
const { computeTrackingMetrics } = require('./distance.service');

const buildTrackingPayload = (order) => {
  const techCoords = order.technicianLocation?.coordinates || [31.2621, 29.9628];
  const custCoords = order.customerLocation?.coordinates || [31.2584, 29.9602];
  const metrics = computeTrackingMetrics(techCoords, custCoords);

  return {
    orderId: order._id,
    orderNumber: order.orderNumber,
    status: order.status,
    neighborhood: order.customerAddress?.neighborhood || 'المعادي',
    customerAddressLabel: order.customerAddress?.label || 'ش 10',
    customerLocation: {
      lat: custCoords[1],
      lng: custCoords[0],
    },
    technicianLocation: {
      lat: techCoords[1],
      lng: techCoords[0],
      updatedAt: order.technicianLocationUpdatedAt || order.updatedAt,
    },
    distanceMeters: metrics.distanceMeters,
    distanceFormattedAr: metrics.distanceFormattedAr,
    etaMinutes: metrics.etaMinutes,
    etaFormattedAr: metrics.etaFormattedAr,
    estimatedArrivalAt: metrics.estimatedArrivalAt,
    bannerTextAr: `الفني على بعد ${metrics.distanceFormattedAr} • ${order.customerAddress?.neighborhood || 'المعادي'}`,
  };
};

const updateOrderTechnicianLocation = async (order, lat, lng) => {
  const coords = [Number(lng), Number(lat)];
  const now = new Date();

  order.technicianLocation = {
    type: 'Point',
    coordinates: coords,
  };
  order.technicianLocationUpdatedAt = now;

  const metrics = computeTrackingMetrics(coords, order.customerLocation.coordinates);
  order.distanceMeters = metrics.distanceMeters;
  order.etaMinutes = metrics.etaMinutes;
  order.estimatedArrivalAt = metrics.estimatedArrivalAt;

  await order.save();

  const techId = order.technician?._id || order.technician;
  if (techId) {
    await Technician.findByIdAndUpdate(techId, {
      currentLocation: { type: 'Point', coordinates: coords },
      lastLocationUpdatedAt: now,
    });
  }

  return buildTrackingPayload(order);
};

module.exports = { buildTrackingPayload, updateOrderTechnicianLocation };
