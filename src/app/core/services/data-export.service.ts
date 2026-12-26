import { Injectable, inject } from '@angular/core';
import { strToU8, zipSync, type Zippable } from 'fflate';

import { archivePathFor, buildExportDocument, EXPORT_JSON_NAME, type ExportDocument } from '../domain/export-format';
import { shareGeneratedFile } from '../platform/file-share';
import { MediaStorageService } from '../platform/media-storage.service';
import { LATEST_SCHEMA_VERSION } from '../persistence/migrations';
import { AppStore } from '../state/app-store';
import { fromBase64 } from '../sync/encoding';
import { AppLockService } from './app-lock.service';
import { DatabaseService } from './database.service';
import { SettingsService } from './settings.service';
import { APP_VERSION, CLOCK } from './tokens';

export interface ExportResult {
  fileName: string;
  document: ExportDocument;
  /** False when the user dismissed the share sheet without saving. */
  shared: boolean;
}

/**
 * Builds a local ZIP archive (JSON + copies of app-private photos) and hands it to the
 * system share sheet / file saver. Nothing is uploaded by the app itself.
 */
@Injectable({ providedIn: 'root' })
export class DataExportService {
  private readonly db = inject(DatabaseService);
  private readonly store = inject(AppStore);
  private readonly media = inject(MediaStorageService);
  private readonly clock = inject(CLOCK);
  private readonly settings = inject(SettingsService);
  private readonly lock = inject(AppLockService);

  async buildArchive(): Promise<{ bytes: Uint8Array; document: ExportDocument; fileName: string }> {
    const { profile, milestones, memories, settings } = this.db.repos;
    const [p, m, rules, mem, s] = await Promise.all([
      profile.get(),
      milestones.list(),
      milestones.listRules(),
      memories.list(),
      settings.load(),
    ]);

    const files: Zippable = {};
    const included = new Set<string>();
    const wanted = [
      ...(p?.photoPath ? [p.photoPath] : []),
      ...m.flatMap((milestone) => (milestone.photoPath ? [milestone.photoPath] : [])),
      ...mem.flatMap((memory) => memory.media.map((media) => media.filePath)),
    ];
    for (const path of wanted) {
      const base64 = await this.media.readBase64(path);
      if (base64 === null) continue;
      // JPEGs are already compressed; store them without deflate.
      files[archivePathFor(path)] = [fromBase64(base64), { level: 0 }];
      included.add(path);
    }

    const now = this.clock.now();
    const document = buildExportDocument(
      { profile: p, settings: s, milestones: m, reminderRules: rules, memories: mem },
      { exportedAt: now.toString(), appVersion: APP_VERSION, databaseSchemaVersion: LATEST_SCHEMA_VERSION },
      included,
    );
    files[EXPORT_JSON_NAME] = strToU8(JSON.stringify(document, null, 2));
    const date = now.toZonedDateTimeISO(this.store.deviceTimeZone()).toPlainDate().toString();
    return { bytes: zipSync(files), document, fileName: `harmonia-export-${date}.zip` };
  }

  /** The export went to a share target or a download: remember when (best effort). */
  private async markBackedUp(): Promise<void> {
    await this.settings.update({ lastBackupAt: this.clock.now().toString() }).catch(() => undefined);
  }

  async exportAndShare(dialogTitle: string): Promise<ExportResult> {
    const { bytes, document, fileName } = await this.buildArchive();
    const shared = await shareGeneratedFile({
      cacheDir: 'exports',
      fileName,
      blob: new Blob([bytes as BlobPart], { type: 'application/zip' }),
      dialogTitle,
      deleteOnAbort: true,
      runSheet: (fn) => this.lock.runIgnoringPause(fn),
    });
    if (shared) await this.markBackedUp();
    return { fileName, document, shared };
  }
}
