import { ChangeDetectionStrategy, Component, computed, inject, input } from '@angular/core';

import { calendarDurationBetween } from '../../core/domain/relationship-duration';
import { daysBetween, toPlainDate } from '../../core/domain/local-date';
import type { WidgetSnapshot } from '../../core/domain/widget-snapshot';
import type { Temporal } from '../../core/domain/temporal';
import { formatShortCalendarDuration } from '../../core/i18n/duration-format';
import { I18nService } from '../../core/services/i18n.service';
import { EmblemComponent } from './emblem.component';

/**
 * In-app preview of what the native widgets render from the current snapshot, so the
 * privacy and counter choices can be judged before leaving the app. It mirrors the
 * native layouts; it is not itself a widget.
 */
@Component({
  selector: 'hm-widget-preview',
  imports: [EmblemComponent],
  template: `
    @let s = snapshot();
    <div class="previews" aria-hidden="true">
      <div class="widget widget--small">
        @if (s.state === 'ready') {
          @if (s.privacy !== 'minimal') {
            <hm-emblem [size]="22" />
          }
          <span class="big hm-num">{{ primary() }}</span>
          <span class="small">{{ secondary() }}</span>
        } @else {
          <hm-emblem [size]="28" />
          <span class="small">{{ t.t('widgets.placeholderTitle') }}</span>
        }
      </div>
      <div class="widget widget--medium">
        @if (s.state === 'ready') {
          <div class="col">
            @if (s.privacy !== 'minimal') {
              <span class="brand"><hm-emblem [size]="16" />{{
                s.displayName ? t.t('home.greeting', { name: s.displayName }) : t.t('app.name')
              }}</span>
            }
            <span class="big hm-num">{{ primary() }}</span>
            <span class="small">{{ secondary() }}</span>
          </div>
          @if (next(); as n) {
            <div class="col col--next">
              <span class="small">{{ n.title }}</span>
              <span class="mid">{{ t.formatDate(n.date, 'monthDay') }}</span>
              <span class="small">{{
                n.days === 0 ? t.t('occurrence.status.today') : t.plural('widgets.nextIn', n.days)
              }}</span>
            </div>
          }
        } @else {
          <div class="col"><hm-emblem [size]="28" /><span class="small">{{ t.t('widgets.placeholderTitle') }}</span></div>
        }
      </div>
    </div>
  `,
  styles: `
    .previews {
      display: flex;
      gap: var(--hm-space-4);
      align-items: stretch;
    }
    .widget {
      border-radius: 24px;
      background: var(--hm-surface);
      border: var(--hm-hairline);
      box-shadow: var(--hm-shadow);
      padding: var(--hm-space-4);
      display: flex;
      color: var(--hm-ink);
    }
    .widget--small {
      flex: none;
      /* 132 px at the default text size; grows with large text like the real widget. */
      width: 8.25rem;
      max-width: 100%;
      aspect-ratio: 1;
      flex-direction: column;
      justify-content: space-between;
    }
    .widget--medium {
      flex: 1;
      min-width: 0;
      gap: var(--hm-space-4);
    }
    .col {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      justify-content: center;
      gap: 2px;
    }
    .col--next {
      border-inline-start: var(--hm-hairline);
      padding-inline-start: var(--hm-space-3);
      align-items: flex-start;
    }
    /* Like the native widget: the mark beside the name, and nothing on the right without a next date. */
    .brand {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      font-family: var(--hm-font-display);
      font-size: var(--hm-text-sm);
      color: var(--hm-ink-muted);
    }
    .big {
      font-family: var(--hm-font-display);
      font-size: 1.9rem;
      line-height: 1.05;
      color: var(--hm-berry);
      white-space: nowrap;
    }
    .mid {
      font-family: var(--hm-font-display);
      font-size: var(--hm-text-lg);
    }
    .small {
      font-size: var(--hm-text-xs);
      color: var(--hm-ink-muted);
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
      max-width: 100%;
    }
    /* Side by side, the medium preview is too narrow for a four-digit count on 390–430 px phones. */
    @media (max-width: 440px) {
      .previews {
        flex-direction: column;
      }
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class WidgetPreviewComponent {
  protected readonly t = inject(I18nService).translator;

  readonly snapshot = input.required<WidgetSnapshot>();
  readonly today = input.required<Temporal.PlainDate>();

  private readonly totalDays = computed(() => {
    const s = this.snapshot();
    return s.startDate ? Math.max(0, daysBetween(toPlainDate(s.startDate), this.today())) : 0;
  });

  protected readonly primary = computed(() => {
    const s = this.snapshot();
    if (s.counterMode === 'calendar' && s.startDate) {
      const start = toPlainDate(s.startDate);
      const today = this.today();
      if (daysBetween(start, today) >= 0) {
        return formatShortCalendarDuration(this.t, calendarDurationBetween(start, today));
      }
    }
    return this.t.formatNumber(this.totalDays());
  });

  protected readonly secondary = computed(() => {
    const s = this.snapshot();
    return s.counterMode === 'calendar'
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
