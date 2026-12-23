const { env } = require('../config/env');

const EARTH_RADIUS_METERS = 6371000;

const toRadians = (degrees) => (degrees * Math.PI) / 180;

/**
 * Calculates great-circle distance in meters using the Haversine formula.
 */
const calculateDistanceMeters = (fromLat, fromLng, toLat, toLng) => {
  const lat1 = toRadians(fromLat);
  const lat2 = toRadians(toLat);
  const deltaLat = toRadians(toLat - fromLat);
  const deltaLng = toRadians(toLng - fromLng);

  const a =
    Math.sin(deltaLat / 2) * Math.sin(deltaLat / 2) +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(deltaLng / 2) * Math.sin(deltaLng / 2);

  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Math.round(EARTH_RADIUS_METERS * c);
};

/**
 * Estimates arrival time in minutes based on distance and average urban scooter speed.
 */
const calculateEtaMinutes = (distanceMeters, speedKmh = env.averageScooterSpeedKmh) => {
  if (distanceMeters <= 30) return 0;
  // Apply a mild 1.25 urban road factor so straight-line Haversine reflects street routing better.
  const roadDistanceKm = (distanceMeters / 1000) * 1.25;
  const safeSpeed = speedKmh > 0 ? speedKmh : 18;
  const rawMinutes = Math.ceil((roadDistanceKm / safeSpeed) * 60);
  return Math.max(env.minEtaMinutes, rawMinutes);
};

const formatDistanceAr = (distanceMeters) => {
  if (distanceMeters === null || distanceMeters === undefined) return 'غير متاح';
  if (distanceMeters < 1000) return `${distanceMeters} متر`;
  const km = (distanceMeters / 1000).toFixed(1);
  return `${km} كم`;
};

const formatEtaAr = (etaMinutes) => {
  if (etaMinutes === null || etaMinutes === undefined) return 'جارٍ الحساب';
  if (etaMinutes <= 0) return 'وصل الفني الآن';
  if (etaMinutes === 1) return 'خلال دقيقة واحدة';
  if (etaMinutes === 2) return 'خلال دقيقتين';
  if (etaMinutes <= 10) return `خلال ${etaMinutes} دقائق`;
  return `خلال ${etaMinutes} دقيقة`;
};

const computeTrackingMetrics = (technicianCoords, customerCoords) => {
  const [techLng, techLat] = technicianCoords;
  const [custLng, custLat] = customerCoords;

  const distanceMeters = calculateDistanceMeters(techLat, techLng, custLat, custLng);
  const etaMinutes = calculateEtaMinutes(distanceMeters);
  const estimatedArrivalAt = new Date(Date.now() + etaMinutes * 60 * 1000);

  return {
    distanceMeters,
    distanceFormattedAr: formatDistanceAr(distanceMeters),
    etaMinutes,
    etaFormattedAr: formatEtaAr(etaMinutes),
    estimatedArrivalAt,
  };
};

module.exports = {
  calculateDistanceMeters,
  calculateEtaMinutes,
  formatDistanceAr,
  formatEtaAr,
  computeTrackingMetrics,
};
