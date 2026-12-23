function haversineMeters(lat1, lon1, lat2, lon2) {
  if (
    !Number.isFinite(lat1) ||
    !Number.isFinite(lon1) ||
    !Number.isFinite(lat2) ||
    !Number.isFinite(lon2)
  ) {
    return null;
  }
  const toRad = (deg) => (deg * Math.PI) / 180;
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return Math.round(2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)));
}

function formatDistanceAr(meters) {
  if (!Number.isFinite(meters)) return null;
  if (meters < 1000) return `${meters} م`;
  return `${(meters / 1000).toFixed(1)} كم`;
}

function isValidCoordinates(lat, lon) {
  const nLat = Number(lat);
  const nLon = Number(lon);
  return (
    Number.isFinite(nLat) &&
    Number.isFinite(nLon) &&
    nLat >= -90 &&
    nLat <= 90 &&
    nLon >= -180 &&
    nLon <= 180
  );
}

function extractValidImageUrl(tags = {}) {
  const raw = tags.image || tags['contact:image'] || '';
  if (typeof raw === 'string' && /^https:\/\/[^\s]+$/i.test(raw.trim())) {
    if (/\.(jpe?g|png|webp)(\?.*)?$/i.test(raw.trim())) {
      return raw.trim();
    }
  }
  const commons = tags.wikimedia_commons || '';
  if (typeof commons === 'string' && commons.startsWith('File:')) {
    const fileName = commons.slice(5).trim();
    if (fileName) {
      return `https://commons.wikimedia.org/wiki/Special:FilePath/${encodeURIComponent(
        fileName
      )}?width=600`;
    }
  }
  return null;
}

function normalizeUrl(raw) {
  if (!raw || typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!trimmed) return null;
  if (/^https?:\/\//i.test(trimmed)) return trimmed;
  if (/^[a-z0-9.-]+\.[a-z]{2,}/i.test(trimmed)) return `https://${trimmed}`;
  return null;
}

function formatOsmTagsAddress(tags = {}, fallbackDistrict = '', fallbackCity = '') {
  const parts = [];
  const streetLine = [tags['addr:housenumber'], tags['addr:street'] || tags['addr:street:ar']]
    .filter(Boolean)
    .join(' ');
  if (streetLine) parts.push(streetLine);
  const area =
    tags['addr:neighbourhood'] ||
    tags['addr:suburb'] ||
    tags['addr:district'] ||
    fallbackDistrict;
  if (area && !parts.includes(area)) parts.push(area);
  const city = tags['addr:city'] || tags['addr:governorate'] || fallbackCity;
  if (city && !parts.includes(city)) parts.push(city);
  return parts.length > 0 ? parts.join('، ') : null;
}

module.exports = {
  haversineMeters,
  formatDistanceAr,
  isValidCoordinates,
  extractValidImageUrl,
  normalizeUrl,
  formatOsmTagsAddress,
};
