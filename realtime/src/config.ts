export function env(key: string, fallback = ''): string {
  const value = process.env[key];
  return value === undefined || value === '' ? fallback : value;
}

export const runtimeConfig = {
  get port(): number {
    return parseInt(env('PORT', '8080'), 10);
  },
  get jwtSecret(): string {
    return env('JWT_SECRET', 'change-me-in-production-hamafza-dev-secret');
  },
  get internalKey(): string {
    return env('REALTIME_INTERNAL_KEY', 'hamafza-internal-dev-key');
  },
  get redisUrl(): string {
    return env('REDIS_URL', '');
  },
  get corsOrigin(): string {
    return env('CORS_ORIGIN', '*');
  },
};
