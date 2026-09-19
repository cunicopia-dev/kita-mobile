# resources/

App icon and splash assets. This directory holds **source** artwork only —
the generated per-size icons are produced by `@capacitor/assets` and live
inside the generated native shells (gitignored).

## What goes here

```
resources/
  icon.png    ← 1024×1024, no transparency, no rounded corners
                (the OS masks it; don't pre-round)
  splash.png  ← 2732×2732, centered logo on the brand background color
```

No binaries are committed by this template — create these two files on
adoption. They're your app's branding, so they can't be templated.

## Generating

After `icon.png` (and optionally `splash.png`) exist:

```bash
npx @capacitor/assets generate --iconBackgroundColor '#000000' --splashBackgroundColor '#000000'
```

That writes the icon sets and splash screens into `ios/` and `android/`.
Re-run it whenever the artwork changes, then `npx cap sync`.

## Guidance

- Keep the icon simple at small sizes — if it doesn't read at 48px, it
  doesn't read on a home screen.
- Splash background color should match the app's launch background so the
  transition from splash to webview is invisible.
- Dark-mode variants: generate once, then hand-tune in Xcode / Android
  Studio if you need them — the tool covers the common case.
