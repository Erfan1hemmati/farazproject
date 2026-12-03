"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.runtimeConfig = void 0;
exports.env = env;
function env(key, fallback = '') {
    const value = process.env[key];
    return value === undefined || value === '' ? fallback : value;
}
exports.runtimeConfig = {
    get port() {
        return parseInt(env('PORT', '8080'), 10);
    },
    get jwtSecret() {
        return env('JWT_SECRET', 'change-me-in-production-hamafza-dev-secret');
    },
    get internalKey() {
        return env('REALTIME_INTERNAL_KEY', 'hamafza-internal-dev-key');
    },
    get redisUrl() {
        return env('REDIS_URL', '');
    },
    get corsOrigin() {
        return env('CORS_ORIGIN', '*');
    },
};
//# sourceMappingURL=config.js.map