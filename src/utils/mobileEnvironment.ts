/**
 * mobileEnvironment — tiny, dependency-free runtime environment helpers.
 *
 * APP_ENV is baked at build time: scripts/ios-env.sh stamps it into
 * Info.plist and scripts/android-env.sh writes it to res/values/kita_env.xml,
 * while kita-web bakes it via its own build define. This module reads
 * whichever channel the current platform provides — no Capacitor, no
 * Firebase, no framework imports, so it's safe to use anywhere (including
 * during SSR, where it reports 'web' / 'unknown').
 */

export type AppEnv = 'dev' | 'prod' | 'unknown';

declare global {
  interface Window {
    __APP_ENV__?: string;
  }
  // eslint-disable-next-line no-var
  var __APP_ENV__: string | undefined;
}

/** True when running inside the Capacitor native shell. */
export function isNative(): boolean {
  if (typeof window === 'undefined') return false;
  const cap = (window as unknown as { Capacitor?: { isNativePlatform?: () => boolean } }).Capacitor;
  return cap?.isNativePlatform?.() === true;
}

/** 'dev' | 'prod' baked at build time, 'unknown' when it can't be determined. */
export function appEnv(): AppEnv {
  // 1. Build-time define injected by the bundler (kita-web convention).
  const defined = typeof __APP_ENV__ !== 'undefined' ? __APP_ENV__ : undefined;
  // 2. Runtime global set by the native shells / web entry.
  const win = typeof window !== 'undefined' ? window.__APP_ENV__ : undefined;
  // 3. Node-side env (scripts, SSR).
  const nodeEnv =
    typeof process !== 'undefined' ? process.env?.APP_ENV : undefined;

  const raw = defined ?? win ?? nodeEnv ?? '';
  return raw === 'dev' || raw === 'prod' ? raw : 'unknown';
}

export function isDev(): boolean {
  return appEnv() === 'dev';
}

export function isProd(): boolean {
  return appEnv() === 'prod';
}
