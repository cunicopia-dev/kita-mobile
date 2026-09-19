/**
 * useNativeFeatures — the single facade for Capacitor plugin access.
 *
 * CONVENTION (incident-driven): every native call goes through here.
 * - checkIsNative() guard first; on web every method is a graceful no-op.
 * - Plugins are dynamically imported INSIDE the methods, never at module
 *   scope — a static import of @capacitor/* in code that also runs during
 *   SSR/SSG can break the web build (cordova-plugin-purchase famously
 *   touched `window` at module scope and killed prerendering; the pattern
 *   protects against the whole class of bug).
 * - No branding, no app-specific logic. Drop into any kita app's
 *   composables/ and use.
 *
 * Adoption: copy to your kita-web app as composables/useNativeFeatures.ts
 * (or wherever your composables live), remove the .template suffix, and
 * delete the methods you don't need.
 */

export function checkIsNative(): boolean {
  if (typeof window === 'undefined') return false;
  return (window as unknown as { Capacitor?: { isNativePlatform?: () => boolean } })
    .Capacitor?.isNativePlatform?.() === true;
}

export function useNativeFeatures() {
  /** Haptic feedback. No-op on web. */
  async function haptic(style: 'light' | 'medium' | 'heavy' = 'light'): Promise<void> {
    if (!checkIsNative()) return;
    const { Haptics } = await import('@capacitor/haptics');
    const map = {
      light: () => Haptics.impact({ style: 'Light' }),
      medium: () => Haptics.impact({ style: 'Medium' }),
      heavy: () => Haptics.impact({ style: 'Heavy' }),
    } as const;
    await map[style]();
  }

  async function notify(): Promise<void> {
    if (!checkIsNative()) return;
    const { Haptics } = await import('@capacitor/haptics');
    await Haptics.notification({ type: 'SUCCESS' });
  }

  /** Status bar styling. No-op on web. */
  async function setStatusBar(style: 'dark' | 'light', backgroundColor = '#000000'): Promise<void> {
    if (!checkIsNative()) return;
    const { StatusBar, Style } = await import('@capacitor/status-bar');
    await StatusBar.setStyle({ style: style === 'dark' ? Style.Dark : Style.Light });
    await StatusBar.setBackgroundColor({ color: backgroundColor });
  }

  /**
   * Keyboard helpers. The Capacitor config sets resize:'native' (see
   * capacitor.config.template.ts) — these are for the edge cases the config
   * doesn't cover, e.g. hiding the accessory bar or reacting to show/hide.
   */
  async function hideKeyboardAccessoryBar(hide = true): Promise<void> {
    if (!checkIsNative()) return;
    const { Keyboard } = await import('@capacitor/keyboard');
    await Keyboard.setAccessoryBarVisible({ isVisible: !hide });
  }

  async function onKeyboardShow(cb: (height: number) => void): Promise<() => void> {
    if (!checkIsNative()) return () => {};
    const { Keyboard } = await import('@capacitor/keyboard');
    const listener = await Keyboard.addListener('keyboardWillShow', (info) => cb(info.keyboardHeight));
    return () => listener.remove();
  }

  async function onKeyboardHide(cb: () => void): Promise<() => void> {
    if (!checkIsNative()) return () => {};
    const { Keyboard } = await import('@capacitor/keyboard');
    const listener = await Keyboard.addListener('keyboardWillHide', () => cb());
    return () => listener.remove();
  }

  /** App-state listeners (background/foreground, deep-link opens). */
  async function onAppStateChange(
    cb: (isActive: boolean) => void,
  ): Promise<() => void> {
    if (!checkIsNative()) return () => {};
    const { App } = await import('@capacitor/app');
    const listener = await App.addListener('appStateChange', ({ isActive }) => cb(isActive));
    return () => listener.remove();
  }

  async function onDeepLink(cb: (url: string) => void): Promise<() => void> {
    if (!checkIsNative()) return () => {};
    const { App } = await import('@capacitor/app');
    const listener = await App.addListener('appUrlOpen', ({ url }) => cb(url));
    return () => listener.remove();
  }

  /** Key-value storage that survives reinstalls better than localStorage. */
  async function prefGet(key: string): Promise<string | null> {
    if (!checkIsNative()) {
      try { return localStorage.getItem(key); } catch { return null; }
    }
    const { Preferences } = await import('@capacitor/preferences');
    const { value } = await Preferences.get({ key });
    return value;
  }

  async function prefSet(key: string, value: string): Promise<void> {
    if (!checkIsNative()) {
      try { localStorage.setItem(key, value); } catch { /* private mode */ }
      return;
    }
    const { Preferences } = await import('@capacitor/preferences');
    await Preferences.set({ key, value });
  }

  return {
    isNative: checkIsNative(),
    checkIsNative,
    haptic,
    notify,
    setStatusBar,
    hideKeyboardAccessoryBar,
    onKeyboardShow,
    onKeyboardHide,
    onAppStateChange,
    onDeepLink,
    prefGet,
    prefSet,
  };
}
