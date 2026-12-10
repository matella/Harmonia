import { Injectable, computed, inject, signal } from '@angular/core';

import { fixedClock } from '../domain/clock';
import { todayIn } from '../domain/local-date';
import { backupDue } from '../domain/backup-reminder';
import { recapSeason } from '../domain/year-recap';
import { memoriesOnThisDay } from '../domain/memory-anniversaries';
import { sortedPast, sortedUpcoming } from '../domain/milestone-occurrence';
import {
  DEFAULT_SETTINGS,
  type AppSettings,
  type Memory,
  type Milestone,
  type RelationshipProfile,
  type ReminderRule,
} from '../domain/models';
import { computeRelationshipCounter } from '../domain/relationship-duration';
import { togetherOptionsFrom, upcomingTogetherMarks, type TogetherMark } from '../domain/together-milestones';
import type { Temporal } from '../domain/temporal';
import { CLOCK } from '../services/tokens';
import type { NudgeState } from '../sync/sync-store';

export type AppStatus = 'loading' | 'ready' | 'error';

export interface StartupFailure {
  kind: 'migration' | 'too-new' | 'unknown';
  detail: string;
}

/**
 * Single source of UI state, held in signals and refreshed from the repositories after
 * every write. Derived values (counter, upcoming dates) are computed from persisted
 * data and the `now` signal — they are never stored.
 */
@Injectable({ providedIn: 'root' })
export class AppStore {
  private readonly clock = inject(CLOCK);

  readonly status = signal<AppStatus>('loading');
  readonly failure = signal<StartupFailure | null>(null);

  readonly profile = signal<RelationshipProfile | null>(null);
  /** Local person ID of this device's owner (used to identify partner-added dates, §6.7). */
  readonly selfPersonId = signal<string | null>(null);
  /** "Thinking of you" (docs/PARTNER_SYNC.md §22): what was sent and received. */
  readonly nudge = signal<NudgeState>({ lastSent: null, received: null, unseen: false });
  readonly milestones = signal<Milestone[]>([]);
  readonly rules = signal<ReminderRule[]>([]);
  readonly memories = signal<Memory[]>([]);
  readonly settings = signal<AppSettings>({ ...DEFAULT_SETTINGS, defaultReminderOffsets: [...DEFAULT_SETTINGS.defaultReminderOffsets] });

  /** Current instant, refreshed on resume and at minute boundaries while foregrounded. */
  readonly now = signal<Temporal.Instant>(this.clock.now());
  readonly deviceTimeZone = signal<string>(this.clock.timeZoneId());

  readonly hasProfile = computed(() => this.profile() !== null);

  /** "Today" in the profile's calendar zone (device zone before onboarding). */
  readonly today = computed(() => {
    const zone = this.profile()?.calendarTimeZoneId ?? this.deviceTimeZone();
    return todayIn(fixedClock(this.now().toString(), this.deviceTimeZone()), zone);
  });

  readonly counter = computed(() => {
    const profile = this.profile();
    if (!profile) return null;
    return computeRelationshipCounter(profile, fixedClock(this.now().toString(), this.deviceTimeZone()));
  });

  readonly upcoming = computed(() => sortedUpcoming(this.milestones(), this.today(), this.settings().leapDayPolicy));
  readonly past = computed(() => sortedPast(this.milestones(), this.today()));
  /** Home offers to export a copy now (docs/ARCHITECTURE.md › Export and restore). */
  readonly backupDue = computed(() => {
    const settings = this.settings();
    return backupDue({
      nowMs: this.now().epochMilliseconds,
      lastBackupAt: settings.lastBackupAt,
      dismissedAt: settings.backupPromptDismissedAt,
      milestones: this.milestones(),
      memories: this.memories(),
    });
  });
  /** The year Home points to "Your year together" for: December, and January for the year before. */
  readonly recapSeason = computed(() => recapSeason(this.today()));
  /** Memories from this day and month in earlier years, the oldest first. */
  readonly memoriesToday = computed(() => memoriesOnThisDay(this.memories(), this.today(), this.settings().leapDayPolicy));
  readonly nextUpcoming = computed(() => this.upcoming()[0] ?? null);

  /** Next "together" milestones (1, 3, 6 months…, 100 days…) derived from the start date. */
  readonly upcomingTogether = computed<TogetherMark[]>(() => {
    const profile = this.profile();
    if (!profile) return [];
    const options = togetherOptionsFrom(this.settings(), this.milestones(), profile.startDate);
    return upcomingTogetherMarks(profile.startDate, this.today(), options, 4);
  });
  readonly nextTogether = computed(() => this.upcomingTogether()[0] ?? null);

  readonly rulesByMilestone = computed(() => {
    const map = new Map<string, ReminderRule[]>();
    for (const rule of this.rules()) {
      const list = map.get(rule.milestoneId) ?? [];
      list.push(rule);
      map.set(rule.milestoneId, list);
    }
    return map;
  });

  readonly memoriesByMilestone = computed(() => {
    const map = new Map<string, Memory[]>();
    for (const memory of this.memories()) {
      if (!memory.milestoneId) continue;
      const list = map.get(memory.milestoneId) ?? [];
      list.push(memory);
      map.set(memory.milestoneId, list);
    }
    return map;
  });

  milestoneById(id: string): Milestone | null {
    return this.milestones().find((m) => m.id === id) ?? null;
  }

  memoryById(id: string): Memory | null {
    return this.memories().find((m) => m.id === id) ?? null;
  }

  /** True when a record was authored by the partner rather than this device's owner (§6.7). */
  isPartnerAuthored(authorPersonId: string | null | undefined): boolean {
    const self = this.selfPersonId();
    return !!authorPersonId && self !== null && authorPersonId !== self;
  }

  tick(): void {
    this.now.set(this.clock.now());
    const zone = this.clock.timeZoneId();
    if (zone !== this.deviceTimeZone()) this.deviceTimeZone.set(zone);
  }
}
