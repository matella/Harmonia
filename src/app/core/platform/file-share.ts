import { Capacitor } from '@capacitor/core';
import { Directory, Filesystem } from '@capacitor/filesystem';
import { Share } from '@capacitor/share';

import { toBase64 } from '../sync/encoding';

/** True when a native share sheet or photo picker was dismissed by the user. */
export function isCancellation(error: unknown): boolean {
  const message = error instanceof Error ? error.message : String(error);
  return /cancel/i.test(message);
}

/** Triggers a browser file download from an in-memory Blob. */
export function downloadBlob(blob: Blob, fileName: string): void {
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = fileName;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export interface ShareFileOptions {
  /** Cache subfolder cleared before writing the new file (so the previous share is cleaned up). */
  cacheDir: string;
  fileName: string;
  blob: Blob;
  dialogTitle: string;
  /** When true, deletes the cached file immediately on cancel or error (e.g. unencrypted exports). */
  deleteOnAbort?: boolean;
  /** Wrapper to suppress app-lock while the OS share sheet is open. */
  runSheet: <T>(fn: () => Promise<T>) => Promise<T>;
}

/**
 * Shares a generated file via the OS share sheet on native, or downloads it in the browser.
 * Returns `false` if the user cancelled the native share sheet.
 */
export async function shareGeneratedFile(options: ShareFileOptions): Promise<boolean> {
  if (!Capacitor.isNativePlatform()) {
    downloadBlob(options.blob, options.fileName);
    return true;
  }
  await Filesystem.rmdir({ path: options.cacheDir, directory: Directory.Cache, recursive: true }).catch(
    () => undefined,
  );
  const bytes = new Uint8Array(await options.blob.arrayBuffer());
  const path = `${options.cacheDir}/${options.fileName}`;
  const written = await Filesystem.writeFile({
    path,
    data: toBase64(bytes),
    directory: Directory.Cache,
    recursive: true,
  });
  try {
    await options.runSheet(() =>
      Share.share({ title: options.dialogTitle, files: [written.uri], dialogTitle: options.dialogTitle }),
    );
    return true;
  } catch (error) {
    if (options.deleteOnAbort) {
      await Filesystem.deleteFile({ path, directory: Directory.Cache }).catch(() => undefined);
    }
    if (isCancellation(error)) return false;
    throw error;
  }
}

/** Shares plain text via the native share sheet, or optionally downloads a text file on web. */
export async function shareText(options: {
  title: string;
  text: string;
  webDownloadFileName?: string;
  runSheet: <T>(fn: () => Promise<T>) => Promise<T>;
}): Promise<void> {
  if (!Capacitor.isNativePlatform()) {
    if (options.webDownloadFileName) {
      downloadBlob(new Blob([options.text], { type: 'text/plain' }), options.webDownloadFileName);
    }
    return;
  }
  try {
    await options.runSheet(() =>
      Share.share({ title: options.title, text: options.text, dialogTitle: options.title }),
    );
  } catch {
    // Cancelled or share sheet unavailable: nothing to do.
  }
}
