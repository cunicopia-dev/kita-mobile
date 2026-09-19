# config/

Per-environment secrets for the native shells. Everything here is
**gitignored** (see the `config/*` rule in `.gitignore`) — only this README
is tracked.

## Firebase configs

`scripts/ios-env.sh` and `scripts/android-env.sh` copy the right file for
`APP_ENV` into the generated native shell on every build. They fail fast
with exact instructions if the file for the requested env is missing.

Expected layout:

```
config/
  firebase/
    ios/
      GoogleService-Info.dev.plist    ← from the DEV Firebase project's iOS app
      GoogleService-Info.prod.plist   ← from the PROD Firebase project's iOS app
    android/
      google-services.dev.json        ← from the DEV Firebase project's Android app
      google-services.prod.json       ← from the PROD Firebase project's Android app
```

How to get each file: Firebase console → project settings → Your apps →
select the iOS/Android app → download the config file → save it at the path
above with the `.dev.` / `.prod.` infix matching the Firebase project it
came from.

**Never commit real Firebase configs.** They contain your project's identity
and (for Android) API keys that belong to your Google Cloud project, not to
a repo. The `.dev.` / `.prod.` infix keeps the two projects from ever being
mixed up by a tired human at midnight — that incident is documented in
`docs/gotchas.md` (#11).
