/**
 * capacitorAuthService — bridge native Google/Apple sign-in into the
 * Firebase web session.
 *
 * The pattern (incident-driven):
 *   1. Native SDK signs the user in (Google / Sign in with Apple).
 *   2. We take the idToken from the native result — NOT the session.
 *   3. We establish the Firebase *web* session ourselves with
 *      signInWithCredential + indexedDBLocalPersistence.
 *
 * INCIDENT: capacitor.config sets skipNativeAuth:true because letting the
 * native SDK own the session caused silent auth drift — the native layer
 * thought you were signed in while the web layer (where all the app logic
 * lives) was not. One session, owned by Firebase JS, synced from native
 * credentials. That's the whole trick.
 *
 * INCIDENT: without indexedDBLocalPersistence the session silently died on
 * app restart — signInWithCredential succeeded, then the next cold start
 * had no user and no error. Persistence is not optional; this module throws
 * if it can't be set.
 *
 * Adoption: copy to your kita-web app as services/capacitorAuthService.ts,
 * replace {{APP_NAME}} in STORAGE_KEY, wire `getFirebaseAuth()` to your
 * kita-auth Firebase app instance, and call signInWithGoogle()/signInWithApple()
 * from your login UI when checkIsNative().
 */

import { checkIsNative } from '../composables/useNativeFeatures.template';

// Replace {{APP_NAME}} on adoption. Namespaced so the native-auth marker
// can't collide with another kita app's storage on the same device.
const STORAGE_KEY = '{{APP_NAME}}_native_auth';

export interface NativeAuthResult {
  uid: string;
  provider: 'google.com' | 'apple.com';
}

/**
 * Provide your initialized Firebase Auth instance here (from kita-auth).
 * Kept as a callback so this module stays dependency-free and testable.
 */
let authProvider: (() => unknown) | null = null;
export function setAuthProvider(fn: () => unknown): void {
  authProvider = fn;
}

async function getAuth(): Promise<{
  signInWithCredential: (auth: unknown, credential: unknown) => Promise<{ user: { uid: string } }>;
  GoogleAuthProvider: { credential: (idToken?: string | null) => unknown };
  OAuthProvider: new (providerId: string) => { credential: (opts: { idToken?: string | null }) => unknown };
  setPersistence: (auth: unknown, persistence: unknown) => Promise<void>;
  indexedDBLocalPersistence: unknown;
}> {
  if (!authProvider) {
    throw new Error(
      'capacitorAuthService: no Firebase Auth instance. Call setAuthProvider(() => yourAuth) at app startup.',
    );
  }
  // Dynamic import keeps firebase out of the module graph for SSR.
  const fb = await import('firebase/auth');
  return {
    signInWithCredential: fb.signInWithCredential as never,
    GoogleAuthProvider: fb.GoogleAuthProvider as never,
    OAuthProvider: fb.OAuthProvider as never,
    setPersistence: fb.setPersistence as never,
    indexedDBLocalPersistence: fb.indexedDBLocalPersistence,
  };
}

async function syncToWebSession(idToken: string | null | undefined, provider: 'google.com' | 'apple.com'): Promise<NativeAuthResult> {
  if (!idToken) {
    throw new Error(`capacitorAuthService: native ${provider} sign-in returned no idToken; cannot sync web session.`);
  }
  const fb = await getAuth();
  const auth = authProvider!();

  // Persistence FIRST. Without this the session evaporates on cold start
  // with zero errors — the incident that made this a hard requirement.
  await fb.setPersistence(auth, fb.indexedDBLocalPersistence);

  const credential =
    provider === 'google.com'
      ? fb.GoogleAuthProvider.credential(idToken)
      : new fb.OAuthProvider('apple.com').credential({ idToken });

  const { user } = await fb.signInWithCredential(auth, credential);

  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify({ uid: user.uid, provider, at: Date.now() }));
  } catch { /* storage is best-effort; the Firebase session is the truth */ }

  return { uid: user.uid, provider };
}

export async function signInWithGoogle(): Promise<NativeAuthResult> {
  if (!checkIsNative()) {
    throw new Error('signInWithGoogle (native) called on web — use your web OAuth flow instead.');
  }
  const { FirebaseAuthentication } = await import('@capacitor-firebase/authentication');
  const result = await FirebaseAuthentication.signInWithGoogle();
  return syncToWebSession(result.credential?.idToken, 'google.com');
}

export async function signInWithApple(): Promise<NativeAuthResult> {
  if (!checkIsNative()) {
    throw new Error('signInWithApple (native) called on web — use your web OAuth flow instead.');
  }
  const { FirebaseAuthentication } = await import('@capacitor-firebase/authentication');
  const result = await FirebaseAuthentication.signInWithApple();
  return syncToWebSession(result.credential?.idToken, 'apple.com');
}

export async function signOutNative(): Promise<void> {
  if (!checkIsNative()) return;
  const { FirebaseAuthentication } = await import('@capacitor-firebase/authentication');
  await FirebaseAuthentication.signOut().catch(() => {});
  try { localStorage.removeItem(STORAGE_KEY); } catch { /* best-effort */ }
  // NOTE: also sign out your Firebase web session in the caller —
  // this module doesn't own your auth instance, it only borrows it.
}
