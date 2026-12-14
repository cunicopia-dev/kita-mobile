# kita-mobile

The Capacitor iOS/Android wrapper for **kita** (Keith's Information Technology Architecture) apps — a reusable micro-SaaS framework module that turns any kita-web Nuxt app into native App Store and Play Store binaries.

kita-mobile assumes your app already exists as a kita-web project. It provides the native shell, the build/release machinery, and the native-bridge code (auth sync, haptics, keyboard, app state), all as templates you adopt with find-and-replace. It never owns your app's business logic; it owns everything between `nuxt generate` and the store listing.

## What's inside

| Path | What it is |
|---|---|
| `capacitor.config.template.ts` | Capacitor config with every knob we learned the hard way pre-set (link preview off, app-bound domains, live-reload server block, plugin defaults). |
| `package.json.template.json` | Deps + the script surface (`dev:*`, `build:*`, `release:*`, `version:sync`). |
| `.env.example` | Every variable the scripts need, with shape comments. |
| `src/composables/useNativeFeatures.template.ts` | TypeScript facade over Capacitor plugins — native-first, web-safe no-ops. |
| `src/services/capacitorAuthService.template.ts` | Native Google/Apple sign-in → Firebase credential sync pattern. |
| `src/utils/mobileEnvironment.ts` | `isNative()` + baked `APP_ENV`, dependency-free. |
| `scripts/ios-env.sh`, `scripts/android-env.sh` | Swap per-env Firebase configs into the generated native shells. |
| `scripts/set-version.sh` | package.json is the single source of truth for version + build numbers. |
| `scripts/materialize-export-options.sh` | Renders the iOS export options plist from a template. |
| `scripts/release/release-ios.sh` | Archive → export → TestFlight, with a `--dry-run` human gate. |
| `scripts/release/release-android.sh` | JDK 21 pin → signed AAB; Play upload stays a human step. |
| `ios/App/exportOptions.plist.template` | Tracked template for the export plist (the only thing under `ios/` that is). |
| `config/README.md` | Where your per-env Firebase files live. |
| `resources/README.md` | Icon/splash guidance + `@capacitor/assets` step. |
| `docs/gotchas.md` | Eleven incidents, generalized. Read before you touch native code. |
| `docs/app-store-checklist.md` | Pre-submission checklist from past App Store reviews. |

## How it works with kita-web

Assumed layout:

```
my-app/
  kita-web/      ← the Nuxt app (its own module)
  kita-mobile/   ← this module
```

Two modes:

**Dev (live-reload).** You run kita-web's dev server (`npm run dev` on port 7777), then `CAP_LIVE_RELOAD=1 npm run dev:ios` from here. The native shell loads `http://<your-lan-ip>:7777` over cleartext, so taps in the simulator hit your local Nuxt server and hot-reload like the web. No bundle rebuild between changes. iOS needs the ATS note documented in Configuration — real devices refuse cleartext HTTP by default.

**Prod (bundle).** `npm run build:mobile` runs `MOBILE_BUILD=1 nuxi generate` inside `$KITA_WEB_DIR`, then `npx cap sync` copies `dist/` into both native shells as a static bundle. The released app ships the bundle, no dev server involved. (The old codebase never had live-reload — dev was static-bundle builds too, and it was miserable. That's why the dev path exists now.)

Native shells (`ios/`, `android/`) are generated and gitignored. Regenerate freely with `cap:sync`; only `ios/App/exportOptions.plist.template` is tracked.

## Quick start

1. Copy this module next to your kita-web: `cp -r kita-mobile my-app/kita-mobile && cd my-app/kita-mobile`.
2. Rename templates: `mv package.json.template.json package.json`, `mv capacitor.config.template.ts capacitor.config.ts`, and likewise for the files under `src/`. Fill every `{{PLACEHOLDER}}` (`{{APP_ID}}`, `{{APP_NAME}}`, `{{app-name}}`) — `grep -r '{{' src capacitor.config.ts package.json` should return nothing when you're done.
3. `cp .env.example .env` and fill it in (see Configuration).
4. Drop per-env Firebase files where `config/README.md` says, and your icon/splash where `resources/README.md` says.
5. `npm install && npm run cap:add:ios && npm run cap:add:android`.
6. Dev: start kita-web on port 7777, then `npm run dev:ios` (or `dev:android`). Prod: `npm run build:mobile`.

Prune anything you don't need. Unwritten host-specific steps are explicit TODO stubs that fail fast with helpful messages — if a script exits 1, read the message; it tells you exactly what to create and where.

## Configuration

All variables live in `.env`; `.env.example` documents every one. The load-bearing ones:

| Variable | Meaning |
|---|---|
| `APP_ID` | Reverse-DNS app id, e.g. `com.example.myapp`. Baked into both native projects. |
| `APP_NAME` | Display name. |
| `APP_ENV` | `dev` or `prod`. Baked at build time; `ios-env.sh`/`android-env.sh` use it to pick Firebase configs. |
| `KITA_WEB_DIR` | Path to the kita-web app (default `../kita-web`). |
| `CAP_LIVE_RELOAD` | Set to `1` to load the dev server instead of the bundle. |
| `CAP_DEV_URL` | Dev server URL. Defaults to `http://<lan-ip>:7777`; override on VPNs or weird networks. |
| `APP_BOUND_DOMAINS` | Comma-separated allowlist for `limitsNavigationsToAppBoundDomains` (your API, OAuth domains). First-class config — not buried in code. |
| `FIREBASE_PROJECT_DEV` / `FIREBASE_PROJECT_PROD` | Which Firebase project `*-env.sh` swaps in. |
| `APPLE_TEAM_ID` | Needed to materialize the export plist. |
| `ANDROID_KEYSTORE_PATH` / `ANDROID_KEYSTORE_ALIAS` | Signing for the release AAB. Passwords go in the environment, never in the file. |
| `IAP_ID_PREFIX` | Prefix for in-app purchase product ids. Products must exist in App Store Connect **before** submission (see checklist). |
| `DEEP_LINK_SCHEME` | Custom URL scheme for OAuth callbacks. |

## Conventions

Rules below exist because each one cost us a release. Incident first, rule second.

- **Native shells are generated, not edited.** `ios/` and `android/` are gitignored and rebuilt by `cap sync`. Anything you hand-edit there will be lost on the next sync — that's not a bug, it's the design. The one tracked exception is the export-options template.
- **package.json is the single source of truth for versions.** `version:sync` propagates `version` → iOS `MARKETING_VERSION` and Android `versionName`, auto-incrementing build numbers. We shipped a version-mismatch rejection once; never again.
- **Unwritten steps fail fast.** Scripts that need a host-specific file you haven't created yet print the exact path to create and exit 1. No silent defaults, no guessing.
- **Web-safe by default.** Every native call goes through `useNativeFeatures()` — `checkIsNative()` guard, graceful no-op on web, dynamic imports only. Capacitor plugins must never be imported at module scope in code that also runs during SSR/SSG.
- **Firebase auth is synced manually, never assumed.** Native sign-in yields an idToken; the web session is established with `signInWithCredential` + `indexedDBLocalPersistence`. Skip the persistence and auth silently dies on app restart.
- **Keyboard resize is `native`.** Not `none`, not `body`. iOS webview scrolling fights you otherwise, and the fight is not winnable.
- **Live-reload is a dev tool, never a release.** `CAP_LIVE_RELOAD=1` must never reach a production build. The release scripts don't check for it because trusting the config would be lazier than we are — double-check your env.
- **Entitlements stay minimal.** Only declare what the app uses. A stray PassKit entitlement once triggered a review question we couldn't answer quickly.
- **IAP products exist before submission.** Creating the product after the binary is in review is a rejection with extra steps.

## App Store / Play checklist (summary)

Full version in `docs/app-store-checklist.md`. The four that keep biting:

1. Account deletion must be **discoverable** in-app, not just exist somewhere.
2. No login wall without guest browsing — reviewers bounce off forced sign-in.
3. Entitlements hygiene — declare only what you use.
4. IAP products must exist in App Store Connect before the binary goes in.

## Sibling kita repos

kita-mobile is one module of the kita federation (Keith's Information Technology Architecture), a family of private generalized micro-SaaS modules:

- [kita-web](https://github.com/cunicopia-dev/kita-web) — Nuxt 3 app skeleton/starter
- [kita-api](https://github.com/cunicopia-dev/kita-api)
- [kita-auth](https://github.com/cunicopia-dev/kita-auth)
- [kita-db](https://github.com/cunicopia-dev/kita-db)
- [kita-infra](https://github.com/cunicopia-dev/kita-infra)
- [kita-agentcore](https://github.com/cunicopia-dev/kita-agentcore)
- [kita-mcp-server](https://github.com/cunicopia-dev/kita-mcp-server)
- [kita-py-client](https://github.com/cunicopia-dev/kita-py-client)
- [kita-seo-engine](https://github.com/cunicopia-dev/kita-seo-engine)
- [kita-brand](https://github.com/cunicopia-dev/kita-brand)
- [kita-twitter-bot](https://github.com/cunicopia-dev/kita-twitter-bot)
- [kita-affiliate](https://github.com/cunicopia-dev/kita-affiliate)
- [kita-batch](https://github.com/cunicopia-dev/kita-batch)
- [kita-lakehouse](https://github.com/cunicopia-dev/kita-lakehouse)
- [kita-digest](https://github.com/cunicopia-dev/kita-digest)

## License

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
If you build on kita-mobile, keep the NOTICE with your copy.

kita-mobile is part of [kita](https://github.com/cunicopia-dev/kita), a kit of small parts for building micro-SaaS.
