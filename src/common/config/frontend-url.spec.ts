import { afterEach, describe, expect, it } from '@jest/globals';
import {
  DEVELOPMENT_FRONTEND_URL,
  PRODUCTION_FRONTEND_URL,
  PRODUCTION_WWW_FRONTEND_URL,
  resolveCorsOrigins,
  resolveFrontendUrl,
} from './frontend-url';

const makeConfig = (values: Record<string, string | undefined>) => ({
  get: <T = string>(key: string): T | undefined => values[key] as T | undefined,
});

describe('frontend-url config helpers', () => {
  const originalEnv = { ...process.env };

  afterEach(() => {
    process.env = { ...originalEnv };
  });

  it('defaults to theplinthiq.com in production when FRONTEND_URL is unset or blank', () => {
    expect(resolveFrontendUrl(makeConfig({ NODE_ENV: 'production' }))).toBe(
      PRODUCTION_FRONTEND_URL,
    );
    expect(
      resolveFrontendUrl(makeConfig({ NODE_ENV: 'production', FRONTEND_URL: '   ' })),
    ).toBe(PRODUCTION_FRONTEND_URL);
  });

  it('defaults to localhost:3000 outside production when FRONTEND_URL is unset', () => {
    expect(resolveFrontendUrl(makeConfig({ NODE_ENV: 'development' }))).toBe(
      DEVELOPMENT_FRONTEND_URL,
    );
    expect(resolveFrontendUrl(makeConfig({}))).toBe(DEVELOPMENT_FRONTEND_URL);
  });

  it('uses explicit FRONTEND_URL and trims whitespace and trailing slashes', () => {
    expect(
      resolveFrontendUrl(
        makeConfig({
          NODE_ENV: 'production',
          FRONTEND_URL: ' https://theplinthiq.com/// ',
        }),
      ),
    ).toBe('https://theplinthiq.com');
  });

  it('falls back to process.env when no ConfigService is passed', () => {
    process.env.NODE_ENV = 'production';
    delete process.env.FRONTEND_URL;
    expect(resolveFrontendUrl()).toBe(PRODUCTION_FRONTEND_URL);

    process.env.FRONTEND_URL = 'https://staging.theplinthiq.com/';
    expect(resolveFrontendUrl()).toBe('https://staging.theplinthiq.com');
  });

  it('resolves default CORS origins including theplinthiq.com when CORS_ORIGINS is unset', () => {
    expect(resolveCorsOrigins(makeConfig({ NODE_ENV: 'production' }))).toEqual([
      DEVELOPMENT_FRONTEND_URL,
      PRODUCTION_FRONTEND_URL,
      PRODUCTION_WWW_FRONTEND_URL,
    ]);
  });

  it('includes custom FRONTEND_URL in default CORS origins when CORS_ORIGINS is unset', () => {
    expect(
      resolveCorsOrigins(
        makeConfig({
          NODE_ENV: 'production',
          FRONTEND_URL: 'https://preview.theplinthiq.com/',
        }),
      ),
    ).toEqual([
      DEVELOPMENT_FRONTEND_URL,
      PRODUCTION_FRONTEND_URL,
      PRODUCTION_WWW_FRONTEND_URL,
      'https://preview.theplinthiq.com',
    ]);
  });

  it('parses and normalizes comma-separated CORS_ORIGINS and retains localhost:3000', () => {
    expect(
      resolveCorsOrigins(
        makeConfig({
          CORS_ORIGINS:
            ' https://theplinthiq.com/ , https://www.theplinthiq.com, https://theplinthiq.com ',
        }),
      ),
    ).toEqual([
      'https://theplinthiq.com',
      'https://www.theplinthiq.com',
      DEVELOPMENT_FRONTEND_URL,
    ]);
  });

  it('deduplicates localhost:3000 when already listed in CORS_ORIGINS', () => {
    expect(
      resolveCorsOrigins(
        makeConfig({
          CORS_ORIGINS: 'http://localhost:3000/, https://theplinthiq.com',
        }),
      ),
    ).toEqual([DEVELOPMENT_FRONTEND_URL, 'https://theplinthiq.com']);
  });
});
