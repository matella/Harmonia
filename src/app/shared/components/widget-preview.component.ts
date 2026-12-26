import { ChangeDetectionStrategy, Component, computed, inject, input, output } from '@angular/core';
import { IonIcon } from '@ionic/angular';

import { calendarDurationBetween } from '../../core/domain/relationship-duration';
import { daysBetween, toPlainDate } from '../../core/domain/local-date';
import type { WidgetSnapshot } from '../../core/domain/widget-snapshot';
import type { Temporal } from '../../core/domain/temporal';
import { formatShortCalendarDuration } from '../../core/i18n/duration-format';
import type { WidgetKind } from '../../core/platform/widget-bridge';
import { I18nService } from '../../core/services/i18n.service';
import { EmblemComponent } from './emblem.component';

/**
 * In-app preview of what the native widgets render from the current snapshot, so the
 * privacy and counter choices can be judged before leaving the app. Mirrors the native
 * Small, Medium and Countdown layouts; optionally offers one-tap pinning on Android.
 */
@Component({
  selector: 'hm-widget-preview',
  imports: [EmblemComponent, IonIcon],
  template: `
    @let s = snapshot();
    <div class="previews">
      <div class="slot slot--medium">
        <div class="widget widget--medium" role="group" [attr.aria-label]="t.t('widgets.previewMedium')">
          @if (s.state === 'ready') {
            <div class="col col--main">
              @if (s.privacy !== 'minimal') {
                <span class="brand">
                  <hm-emblem [size]="16" />
                  <span class="brand__text">{{
                    s.displayName ? t.t('home.greeting', { name: s.displayName }) : t.t('app.name')
                  }}</span>
                </span>
              }
              <div class="lines">
                <span class="big hm-num" [class.big--calendar]="isCalendar()">{{ primary() }}</span>
                <span class="small">{{ secondary() }}</span>
              </div>
            </div>
            @if (next(); as n) {
              <div class="col col--next">
                <span class="small">{{ n.title }}</span>
                <span class="mid">{{ t.formatDate(n.date, 'monthDay') }}</span>
                <span class="pill">{{
                  n.days === 0 ? t.t('occurrence.status.today') : t.plural('widgets.nextIn', n.days)
                }}</span>
              </div>
            }
          } @else {
            <div class="col">
              <hm-emblem [size]="26" />
              <span class="small">{{ t.t('widgets.placeholderTitle') }}</span>
            </div>
          }
        </div>
        @if (canPin()) {
          <button type="button" class="pin-btn" (click)="pin.emit('medium')">
            <ion-icon name="add" aria-hidden="true" />{{ t.t('widgets.addToHome') }}
          </button>
        }
      </div>

      <div class="compact-row">
        <div class="slot slot--square">
          <div class="widget widget--square" role="group" [attr.aria-label]="t.t('widgets.previewSmall')">
            @if (s.state === 'ready') {
              <div class="square-head">
                @if (s.privacy !== 'minimal') {
                  <hm-emblem [size]="22" />
                }
              </div>
              <div class="lines">
                <span class="big hm-num" [class.big--calendar]="isCalendar()">{{ primary() }}</span>
                <span class="small">{{ secondary() }}</span>
              </div>
            } @else {
              <div class="square-head"><hm-emblem [size]="24" /></div>
              <span class="small">{{ t.t('widgets.placeholderTitle') }}</span>
            }
          </div>
          @if (canPin()) {
            <button type="button" class="pin-btn" (click)="pin.emit('small')">
              <ion-icon name="add" aria-hidden="true" />{{ t.t('widgets.addToHome') }}
            </button>
          }
        </div>

        <div class="slot slot--square">
          <div class="widget widget--square" role="group" [attr.aria-label]="t.t('widgets.previewCountdown')">
            @if (s.state === 'ready') {
              @if (next(); as n) {
                <div class="square-head">
                  <span class="brand">
                    <hm-emblem [size]="18" />
                    <span class="brand__text">{{ n.title }}</span>
                  </span>
                </div>
                <div class="lines">
                  @if (n.days === 0) {
                    <span class="big big--calendar">{{ t.t('occurrence.status.today') }}</span>
                    <span class="small">{{ t.formatDate(n.date, 'monthDay') }}</span>
                  } @else {
                    <span class="big hm-num">{{ t.formatNumber(n.days) }}</span>
                    <span class="small">{{ t.plural('widgets.daysLabel', n.days) }}</span>
                    <span class="pill">{{ t.formatDate(n.date, 'monthDay') }}</span>
                  }
                </div>
              } @else if (s.privacy === 'normal') {
                <div class="square-head">
                  <span class="brand">
                    <hm-emblem [size]="18" />
                    <span class="brand__text">{{ t.t('widgets.countdownTitle') }}</span>
                  </span>
                </div>
                <span class="small">{{ t.t('widgets.noUpcoming') }}</span>
              } @else {
                <div class="square-head">
                  @if (s.privacy !== 'minimal') {
                    <hm-emblem [size]="22" />
                  }
                </div>
                <div class="lines">
                  <span class="big hm-num">{{ t.formatNumber(totalDays()) }}</span>
                  <span class="small">{{ t.plural('widgets.daysLabel', totalDays()) }}</span>
                </div>
              }
            } @else {
              <div class="square-head"><hm-emblem [size]="24" /></div>
              <span class="small">{{ t.t('widgets.placeholderTitle') }}</span>
            }
          </div>
          @if (canPin()) {
            <button type="button" class="pin-btn" (click)="pin.emit('countdown')">
              <ion-icon name="add" aria-hidden="true" />{{ t.t('widgets.addToHome') }}
            </button>
          }
        </div>
      </div>
    </div>
  `,
  styles: `
    .previews {
      display: flex;
      flex-direction: column;
      gap: var(--hm-space-4);
    }
    .compact-row {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: var(--hm-space-4);
    }
    .slot {
      display: flex;
      flex-direction: column;
      gap: var(--hm-space-2);
      min-width: 0;
    }
    .widget {
      border-radius: var(--hm-radius-card);
      background: var(--hm-surface);
      border: var(--hm-hairline);
      box-shadow: var(--hm-shadow);
      padding: var(--hm-space-4);
      display: flex;
      color: var(--hm-ink);
      overflow: hidden;
    }
    .widget--medium {
      min-height: 8.5rem;
      gap: var(--hm-space-3);
      align-items: stretch;
    }
    .widget--square {
      min-height: 9rem;
      flex-direction: column;
      justify-content: space-between;
      gap: var(--hm-space-2);
    }
    .square-head {
      min-height: 22px;
      display: flex;
      align-items: center;
      min-width: 0;
    }
    .col {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      justify-content: center;
      gap: var(--hm-space-1);
    }
    .col--main {
      justify-content: space-between;
    }
    .col--next {
      background: var(--hm-surface-muted);
      border-radius: 16px;
      padding: var(--hm-space-3);
      align-items: flex-start;
      gap: var(--hm-space-1);
    }
    .lines {
      display: flex;
      flex-direction: column;
      align-items: flex-start;
      gap: 2px;
      min-width: 0;
      max-width: 100%;
    }
    .brand {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      font-family: var(--hm-font-display);
      font-size: var(--hm-text-sm);
      color: var(--hm-ink-muted);
      min-width: 0;
      max-width: 100%;
    }
    .brand__text {
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
      min-width: 0;
    }
    .big {
      font-family: var(--hm-font-display);
      font-size: var(--hm-text-2xl);
      line-height: 1.05;
      color: var(--hm-berry);
      max-width: 100%;
      overflow-wrap: anywhere;
    }
    .big--calendar {
      font-size: var(--hm-text-lg);
      line-height: 1.15;
    }
    .mid {
      font-family: var(--hm-font-display);
      font-size: var(--hm-text-md);
      color: var(--hm-ink);
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
      max-width: 100%;
    }
    .small {
      font-size: var(--hm-text-xs);
      color: var(--hm-ink-muted);
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
      max-width: 100%;
    }
    .pill {
      display: inline-block;
      margin-top: 2px;
      padding: 2px 8px;
      border-radius: var(--hm-radius-pill);
      background: rgba(var(--hm-berry-rgb), 0.12);
      color: var(--hm-berry);
      font-size: 0.75rem;
      font-weight: 600;
      max-width: 100%;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .pin-btn {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: var(--hm-space-1);
      min-height: var(--hm-tap);
      padding: 0 var(--hm-space-3);
      border-radius: var(--hm-radius-control);
      border: var(--hm-hairline);
      background: var(--hm-surface);
      color: var(--hm-berry);
      font: 500 var(--hm-text-sm) / 1 var(--hm-font-ui);
      cursor: pointer;
    }
    @media (max-width: 340px) {
      .compact-row {
        grid-template-columns: 1fr;
      }
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class WidgetPreviewComponent {
  protected readonly t = inject(I18nService).translator;

  readonly snapshot = input.required<WidgetSnapshot>();
  readonly today = input.required<Temporal.PlainDate>();
  readonly canPin = input(false);
  readonly pin = output<WidgetKind>();

  protected readonly totalDays = computed(() => {
    const s = this.snapshot();
    return s.startDate ? Math.max(0, daysBetween(toPlainDate(s.startDate), this.today())) : 0;
  });

  private readonly calendar = computed(() => {
    const s = this.snapshot();
    if (!s.startDate) return null;
    const start = toPlainDate(s.startDate);
    const today = this.today();
    if (daysBetween(start, today) < 0) return null;
    return calendarDurationBetween(start, today);
  });

  protected readonly isCalendar = computed(() => {
    const c = this.calendar();
    return this.snapshot().counterMode === 'calendar' && c !== null && (c.years > 0 || c.months > 0);
  });

  protected readonly primary = computed(() => {
    const c = this.calendar();
    if (this.isCalendar() && c) {
      return formatShortCalendarDuration(this.t, c);
    }
    return this.t.formatNumber(this.totalDays());
  });

  protected readonly secondary = computed(() => {
    return this.isCalendar()
      ? this.t.plural('counter.daysTogether', this.totalDays())
      : this.t.plural('widgets.daysLabel', this.totalDays());
  });

  protected readonly next = computed(() => {
    const upcoming = this.snapshot().upcoming.find((u) => u.date >= this.today().toString());
    if (!upcoming) return null;
    const date = toPlainDate(upcoming.date);
    return {
      title: upcoming.title ?? this.t.t('widgets.nextUntitled'),
      date,
      days: Math.max(0, daysBetween(this.today(), date)),
    };
  });
}
