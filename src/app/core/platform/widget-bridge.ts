import { registerPlugin } from '@capacitor/core';

export type WidgetKind = 'small' | 'medium' | 'countdown';

/**
 * Native bridge implemented by the app (not a third-party plugin):
 *  - Android: `HarmoniaWidgetsPlugin.kt` writes SharedPreferences "harmonia_widget",
 *    updates every AppWidget, forwards the snapshot to Wear OS via the Data Layer,
 *    and supports one-tap widget pinning on supported launchers.
 *  - iOS: `HarmoniaWidgetsPlugin.swift` writes the App Group UserDefaults, calls
 *    WidgetCenter.reloadAllTimelines() and sends the snapshot to the watch with
 *    WatchConnectivity.
 * The payload is the versioned WidgetSnapshot JSON (docs/WIDGET_SNAPSHOT.md).
 */
export interface HarmoniaWidgetsPlugin {
  /** Persists the snapshot and asks the OS to refresh widgets/complications. */
  writeSnapshot(options: { json: string }): Promise<void>;
  /** Re-requests a refresh without changing data (e.g. after a day boundary). */
  reloadAll(): Promise<void>;
  /** Whether the launcher supports pinning widgets directly from the app (Android 8+). */
  canPinWidgets(): Promise<{ supported: boolean }>;
  /** Requests the launcher to pin the chosen widget kind on the home screen. */
  pinWidget(options: { kind: WidgetKind }): Promise<{ pinned: boolean }>;
  /** Native build flavour; used only to flag usage events from test builds. */
  buildInfo(): Promise<{ debuggable: boolean }>;
}

const noop: HarmoniaWidgetsPlugin = {
  writeSnapshot: async () => undefined,
  reloadAll: async () => undefined,
  canPinWidgets: async () => ({ supported: false }),
  pinWidget: async () => ({ pinned: false }),
  buildInfo: async () => ({ debuggable: true }),
};

export const HarmoniaWidgets = registerPlugin<HarmoniaWidgetsPlugin>('HarmoniaWidgets', {
  web: () => noop,
});
