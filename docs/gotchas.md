# Gotchas

Eleven ways native mobile has bitten us, generalized so you don't have to
bleed for them yourself. Read this before touching native code, before your
first TestFlight, and again before your first App Store submission.

## 1. In-app-purchase libraries touch `window` at module scope

**Incident:** importing an IAP plugin at the top of a module broke the entire
`nuxt generate` prerender — the plugin touched `window` on import, and SSR
has no window. The build failed with an error that pointed nowhere near the
cause.

**Rule:** Capacitor plugins (and anything wrapping them) are dynamically
imported inside functions, guarded by `checkIsNative()`. Never at module
scope in code that also runs on web/SSR. `useNativeFeatures()` encodes this;
copy the pattern, don't improvise a new one.

## 2. Firebase native auth must be synced manually — with persistence

**Incident:** we let the native Firebase SDK own the session
(`skipNativeAuth: false`). The native layer said signed-in; the web layer —
where all app logic lives — said signed-out. Silent drift, no errors.

**Rule:** take the idToken from the native sign-in and establish the Firebase
web session yourself via `signInWithCredential`, with
`indexedDBLocalPersistence` set **first**. Without the persistence call the
session evaporates on the next cold start — again with zero errors.
`capacitorAuthService.template.ts` is the whole pattern. See also: the
`FirebaseAuthentication: { skipNativeAuth: true }` block in the config.

## 3. App-bound domains need an explicit allowlist

**Incident:** `limitsNavigationsToAppBoundDomains: true` with no allowlist.
OAuth and API calls silently died inside the shell while working perfectly
in the browser. Nothing logged anything.

**Rule:** `APP_BOUND_DOMAINS` is first-class config (`.env.example`), and
`scripts/ios-env.sh` writes it into `Info.plist`'s `WKAppBoundDomains` on
every build. When you add an API host or an OAuth domain, add it to the env
var — not to a comment, not to memory.

## 4. iOS keyboard resize must be `'native'`

**Incident:** we tried `none` and `body`. Inputs hid behind the keyboard or
the page jumped on focus. Both are unwinnable fights with the iOS webview.

**Rule:** `Keyboard: { resize: 'native', style: 'dark' }` in the config.
Don't "try" the other modes. We did.

## 5. One source of truth for versions

**Incident:** the marketing version, the build number, and the store listing
disagreed, and we shipped a version-mismatch rejection to ourselves.

**Rule:** `package.json` `version` is the truth. `npm run version:sync`
propagates it to iOS `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` and
Android `versionName` / `versionCode`, auto-incrementing build numbers.
Run it before every release. Play requires a strictly increasing
`versionCode` per upload — the script handles that.

## 6. Xcode and `cap sync` fight over the build directory

**Incident:** `xcodebuild archive` failed with inscrutable errors after a
`cap sync`. Cause: stale extended attributes on `ios/App/build` from the
sync step.

**Rule:** `release-ios.sh` clears them (`xattr -cr ios/App/build`) before
archiving. If you archive by hand, do the same.

## 7. CocoaPods needs a UTF-8 locale

**Incident:** `pod install` crashed mid-archive on a healthy project because
the shell locale wasn't UTF-8. Ruby, not our code.

**Rule:** `release-ios.sh` pins `LANG=en_US.UTF-8` and `LC_ALL=en_US.UTF-8`.
If you run CocoaPods outside the script, export them first.

## 8. Android builds need JDK 21

**Incident:** Gradle/AGP misbehaved silently on the wrong JDK major —
builds that looked fine and produced broken artifacts.

**Rule:** `release-android.sh` pins JDK 21 and refuses to run without it.
Set `JAVA_HOME` (or `JAVA_21_HOME`) and don't argue with the script.

## 9. App Store review: the four recurring rejections

Full checklist in `docs/app-store-checklist.md`. The hits, briefly:
account deletion must be **discoverable** in-app; no login wall without
guest browsing; declare only the entitlements you use (a stray PassKit
entitlement once triggered a review question we couldn't answer fast);
IAP products must exist in App Store Connect **before** the binary goes in.

## 10. The `useNativeFeatures()` facade

**Incident:** native calls scattered across components, each with its own
ad-hoc `isNative` check — half of them wrong, one of them crashing SSR.

**Rule:** every plugin call goes through the facade: `checkIsNative()`
guard, graceful web no-op, dynamic import. One pattern, everywhere.

## 11. Dev/prod Firebase project swaps

**Incident:** a dev build pointed at the prod Firebase project (and once,
worse, the reverse in a TestFlight). Config files copied by hand, from
memory, under deadline.

**Rule:** per-env configs live in `config/firebase/{ios,android}/`
(see `config/README.md`); `ios-env.sh` / `android-env.sh` swap the right
one for `APP_ENV` on every build, and fail fast with exact instructions if
the file for that env doesn't exist. There is no manual step left to get
wrong.

## Bonus: live-reload on a real iPhone

The live-reload dev path serves your kita-web dev server over plain HTTP on
your LAN. iOS refuses cleartext HTTP by default (App Transport Security).
The config sets `cleartext: true` for the dev server entry, which covers the
simulator; on a **physical device**, make sure the phone is on the same LAN
and use `CAP_DEV_URL` with your machine's LAN IP if auto-detection picks the
wrong interface (VPNs especially). If the shell shows a blank white screen
on device but works in the simulator, this is the first thing to check.
