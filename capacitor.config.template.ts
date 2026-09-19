import { networkInterfaces } from 'node:os';
import type { CapacitorConfig } from '@capacitor/cli';

/**
 * kita-mobile Capacitor config template.
 *
 * Adoption: copy to capacitor.config.ts, replace {{APP_ID}} / {{APP_NAME}},
 * set APP_BOUND_DOMAINS in your .env. Every choice below is annotated with
 * the incident that produced it — read them before changing anything.
 */

// LAN IP detection for the live-reload dev path.
// The native shell runs on a device/simulator, so `localhost` points at the
// device, not at your kita-web dev server. We serve the config-time URL of
// your machine's LAN address; override with CAP_DEV_URL on VPNs or odd networks.
function lanIp(): string {
  const ifs = networkInterfaces();
  for (const addrs of Object.values(ifs)) {
    for (const a of addrs ?? []) {
      if (a.family === 'IPv4' && !a.internal) return a.address;
    }
  }
  return '127.0.0.1';
}

const liveReload = process.env.CAP_LIVE_RELOAD === '1';
const devUrl = process.env.CAP_DEV_URL || `http://${lanIp()}:7777`;

// App-bound domains: limitsNavigationsToAppBoundDomains locks iOS WKWebView
// navigation to your own domains. INCIDENT: we first set the flag with no
// allowlist and OAuth + API calls silently broke in the shell while working
// fine on web. The allowlist is first-class config (APP_BOUND_DOMAINS,
// comma-separated) written into Info.plist's WKAppBoundDomains by
// scripts/ios-env.sh — so it can't be forgotten again.
const boundDomains = (process.env.APP_BOUND_DOMAINS ?? '')
  .split(',')
  .map((d) => d.trim())
  .filter(Boolean);

const config: CapacitorConfig = {
  appId: '{{APP_ID}}',
  appName: '{{APP_NAME}}',

  // kita-web emits a static bundle via `nuxt generate` (MOBILE_BUILD=1).
  // KITA_WEB_DIR defaults to the sibling checkout; the webDir is resolved
  // at config load so a relocated kita-web needs no config edit.
  webDir: `${process.env.KITA_WEB_DIR ?? '../kita-web'}/dist`,

  ios: {
    // INCIDENT: iOS link previews turned long-presses into broken popovers
    // inside the webview. Off, permanently.
    allowsLinkPreview: false,

    // INCIDENT: with no allowlist this flag broke OAuth/API navigation
    // (see above). Keep the flag, keep the allowlist current.
    limitsNavigationsToAppBoundDomains: true,
  },

  plugins: {
    FirebaseAuthentication: {
      // INCIDENT: letting the native SDK own the session caused silent auth
      // drift between native and web. We take the idToken from the native
      // sign-in and establish the Firebase web session ourselves
      // (see src/services/capacitorAuthService.template.ts).
      skipNativeAuth: true,
      providers: ['apple.com', 'google.com'],
    },
    Keyboard: {
      // INCIDENT: 'none' and 'body' both lost the fight with iOS webview
      // scrolling — the keyboard covered inputs or the page jumped. 'native'
      // is the only mode that behaves. Don't "try" the others; we did.
      resize: 'native',
      style: 'dark',
    },
  },

  // Live-reload dev path. When CAP_LIVE_RELOAD=1 the shell loads your running
  // kita-web dev server (port 7777) instead of the static bundle.
  // INCIDENT: the old codebase had no live-reload — every dev iteration was
  // a full generate + sync, which made mobile iteration dead on arrival.
  // cleartext is required because the dev URL is plain HTTP on your LAN.
  // NEVER ship a build with CAP_LIVE_RELOAD=1 set.
  ...(liveReload
    ? {
        server: {
          url: devUrl,
          cleartext: true,
        },
      }
    : {}),
};

// Surface the bound domains where iOS expects them: Info.plist's
// WKAppBoundDomains key. scripts/ios-env.sh writes it from APP_BOUND_DOMAINS
// on every build (there is no capacitor.config key for this — the flag alone
// without the plist allowlist is what broke us).

export default config;
