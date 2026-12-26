import { ChangeDetectionStrategy, Component, ElementRef, inject, input, output } from '@angular/core';

export interface Choice<T extends string> {
  value: T;
  label: string;
  hint?: string;
}

/** Accessible single-choice list (radiogroup) with roving tabindex and arrow-key navigation. */
@Component({
  selector: 'hm-choice-list',
  template: `
    <div role="radiogroup" [attr.aria-label]="label()">
      @for (choice of choices(); track choice.value; let i = $index) {
        <button
          type="button"
          role="radio"
          class="hm-choice"
          [attr.aria-checked]="choice.value === value()"
          [attr.tabindex]="isFocusable(i, choice.value) ? 0 : -1"
          (click)="select(choice.value)"
          (keydown)="onKeydown($event, i)"
        >
          <span class="hm-choice__mark" aria-hidden="true"></span>
          <span class="hm-choice__text">
            {{ choice.label }}
            @if (choice.hint) {
              <span class="hm-choice__hint">{{ choice.hint }}</span>
            }
          </span>
        </button>
      }
    </div>
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class ChoiceListComponent<T extends string = string> {
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);

  readonly label = input.required<string>();
  readonly choices = input.required<Choice<T>[]>();
  readonly value = input.required<T>();
  readonly changed = output<T>();

  protected isFocusable(index: number, itemValue: T): boolean {
    if (itemValue === this.value()) return true;
    return index === 0 && !this.choices().some((c) => c.value === this.value());
  }

  protected select(next: T): void {
    if (next !== this.value()) this.changed.emit(next);
  }

  protected onKeydown(event: KeyboardEvent, index: number): void {
    const list = this.choices();
    if (list.length === 0) return;
    const delta =
      event.key === 'ArrowDown' || event.key === 'ArrowRight'
        ? 1
        : event.key === 'ArrowUp' || event.key === 'ArrowLeft'
          ? -1
          : 0;
    if (delta === 0) return;
    event.preventDefault();
    const nextIndex = (index + delta + list.length) % list.length;
    this.select(list[nextIndex].value);
    const buttons = this.host.nativeElement.querySelectorAll<HTMLButtonElement>('button[role="radio"]');
    buttons[nextIndex]?.focus();
  }
}
