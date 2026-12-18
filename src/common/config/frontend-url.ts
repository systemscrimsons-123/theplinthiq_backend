import type { ConfigService } from '@nestjs/config';

export const PRODUCTION_FRONTEND_URL = 'https://theplinthiq.com';
export const PRODUCTION_WWW_FRONTEND_URL = 'https://www.theplinthiq.com';
export const DEVELOPMENT_FRONTEND_URL = 'http://localhost:3000';

type ConfigReader = Pick<ConfigService, 'get'>;

function readEnv(key: string, config?: ConfigReader): string | undefined {
  const value = config ? config.get<string>(key) : process.env[key];
  return typeof value === 'string' ? value.trim() : undefined;
}

/**
 * Resolves the canonical frontend base URL without trailing slashes.
 */
export function resolveFrontendUrl(config?: ConfigReader): string {
  const configured = readEnv('FRONTEND_URL', config);
  if (configured) {
    return configured.replace(/\/+$/, '');
  }

  const isProd = readEnv('NODE_ENV', config) === 'production';
  return isProd ? PRODUCTION_FRONTEND_URL : DEVELOPMENT_FRONTEND_URL;
}

/**
 * Resolves allowed CORS origins from CORS_ORIGINS or environment defaults,
 * always ensuring the local development frontend origin is permitted.
 */
export function resolveCorsOrigins(config?: ConfigReader): string[] {
  const rawOrigins = readEnv('CORS_ORIGINS', config);
  if (rawOrigins) {
    const parsed = rawOrigins
      .split(',')
      .map((origin) => origin.trim().replace(/\/+$/, ''))
      .filter(Boolean);
    if (parsed.length > 0) {
      return Array.from(new Set([...parsed, DEVELOPMENT_FRONTEND_URL]));
    }
  }

  return Array.from(
    new Set([
      DEVELOPMENT_FRONTEND_URL,
      PRODUCTION_FRONTEND_URL,
      PRODUCTION_WWW_FRONTEND_URL,
      resolveFrontendUrl(config),
    ]),
  );
}
