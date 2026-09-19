# App Store / Play pre-submission checklist

Four lessons from past reviews, as a checklist. Run through this before
every submission — reviewers don't grade on a curve.

## 1. Account deletion is discoverable

- [ ] The app has a way to delete the account **inside the app**, reachable
      without contacting support.
- [ ] It's discoverable: settings or profile screen, labeled plainly
      ("Delete account"), not buried three menus deep or hidden behind a
      support email link.
- [ ] Deleting the account actually deletes (or anonymizes) the user's data,
      including any server-side records — not just the local session.

**Incident:** a deletion flow that technically existed but wasn't
discoverable was treated as no deletion flow at all.

## 2. No login wall without guest browsing

- [ ] A reviewer can reach meaningful content without creating an account.
- [ ] If sign-in is required for the core value, provide a demo account and
      put the credentials in the App Store Connect review notes.
- [ ] OAuth flows complete inside the shell (check `APP_BOUND_DOMAINS`
      covers your OAuth domains — gotcha #3).

**Incident:** forced sign-in with no guest path and no demo credentials =
bounce. Reviewers don't create accounts for you.

## 3. Entitlements hygiene

- [ ] Every entitlement in the project is used by the app. Each one you can
      justify in one sentence.
- [ ] No stray capabilities (a phantom PassKit entitlement once triggered a
      review question we couldn't answer quickly).
- [ ] Push notification entitlement only if you actually send pushes.

**Incident:** an unused entitlement reads as either sloppiness or something
you're hiding. Neither passes review smoothly.

## 4. IAP products exist before the binary

- [ ] Every in-app purchase product id the app references exists in
      App Store Connect (and Play Console) **before** submission.
- [ ] Product ids match `IAP_ID_PREFIX` conventions; the app handles
      "product not found" gracefully instead of crashing.
- [ ] No purchase flow references a product that's still in draft.

**Incident:** submitting the binary first and creating the products after
is a rejection with extra steps. The store checks the catalog, not your
intentions.

---

Also worth a glance before you hit submit: `version:sync` run (gotcha #5),
`APP_ENV=prod` in the bundle (gotcha #11), and the export plist rendered
from the template — not hand-edited.
