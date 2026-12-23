/* eslint-disable no-console */
const assert = require('assert');
const {
  calculateDistanceMeters,
  calculateEtaMinutes,
  formatDistanceAr,
  formatEtaAr,
  computeTrackingMetrics,
} = require('../src/services/distance.service');
const { generateSecurityCode, verifySecurityCode } = require('../src/utils/securityCode');

// Maadi Street 10 -> ~450m northeast
const d = calculateDistanceMeters(29.963, 31.2618, 29.9602, 31.2584);
assert(d >= 400 && d <= 500, `Expected ~450m, got ${d}m`);

const eta = calculateEtaMinutes(d);
assert(eta >= 2 && eta <= 10, `Expected reasonable ETA minutes, got ${eta}`);

assert.strictEqual(formatDistanceAr(450), '450 متر');
assert.strictEqual(formatDistanceAr(1500), '1.5 كم');
assert.strictEqual(formatEtaAr(7), 'خلال 7 دقائق');
assert.strictEqual(formatEtaAr(0), 'وصل الفني الآن');

const metrics = computeTrackingMetrics([31.2618, 29.963], [31.2584, 29.9602]);
assert(typeof metrics.distanceMeters === 'number');
assert(metrics.estimatedArrivalAt instanceof Date);

// Security code generation & constant-time verification
const code = generateSecurityCode();
assert(/^MGT-\d{4}$/.test(code), `Unexpected code format: ${code}`);
assert.strictEqual(verifySecurityCode(code, code.toLowerCase()), true);
assert.strictEqual(verifySecurityCode(code, 'MGT-0000' === code ? 'MGT-0001' : 'MGT-0000'), false);

console.log('All unit tests passed:', { distanceMeters: d, etaMinutes: eta, sampleCode: code });
