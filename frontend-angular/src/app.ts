import { HttpErrorResponse } from '@angular/common/http';
import { Component, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Api, Category, CategoryType, Summary, Transaction } from './api';

// Сегодняшняя дата в формате ГГГГ-ММ-ДД по местному времени
const today = () => new Date().toLocaleDateString('sv-SE');

@Component({
  selector: 'app-root',
  imports: [FormsModule],
  templateUrl: './app.html',
})
export class App {
  private api = inject(Api);

  month = signal(today().slice(0, 7));
  categories = signal<Category[]>([]);
  transactions = signal<Transaction[]>([]);
  summary = signal<Summary>({ income: 0, expense: 0, balance: 0, byCategory: [] });
  error = signal('');

  // Поля формы операции
  editId = signal<number | null>(null);
  categoryId = signal<number | null>(null);
  amount = signal<number | null>(null);
  date = signal(today());
  comment = signal('');

  // Поля формы категории
  categoryName = signal('');
  categoryType = signal<CategoryType>('expense');

  groups: { type: CategoryType; title: string }[] = [
    { type: 'income', title: 'Доходы' },
    { type: 'expense', title: 'Расходы' },
  ];

  maxTotal = computed(() => Math.max(1, ...this.summary().byCategory.map((c) => c.total)));

  constructor() {
    this.run(async () => {});
  }

  money(value: number) {
    return value.toLocaleString('ru-RU', { style: 'currency', currency: 'RUB' });
  }

  formatDate(value: string) {
    return value.split('-').reverse().join('.');
  }

  ofType(type: CategoryType) {
    return this.categories().filter((c) => c.type === type);
  }

  findCategory(id: number) {
    return this.categories().find((c) => c.id === id);
  }

  changeMonth(value: string) {
    this.month.set(value);
    this.run(async () => {});
  }

  submitTransaction() {
    this.run(async () => {
      await this.api.saveTransaction(this.editId(), {
        categoryId: this.categoryId()!,
        amount: this.amount()!,
        date: this.date(),
        comment: this.comment(),
      });
      this.resetForm();
    });
  }

  edit(item: Transaction) {
    this.editId.set(item.id);
    this.categoryId.set(item.categoryId);
    this.amount.set(item.amount);
    this.date.set(item.date);
    this.comment.set(item.comment);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  resetForm() {
    this.editId.set(null);
    this.categoryId.set(null);
    this.amount.set(null);
    this.date.set(today());
    this.comment.set('');
  }

  remove(item: Transaction) {
    if (!confirm('Удалить операцию?')) return;
    this.run(async () => {
      await this.api.deleteTransaction(item.id);
      if (item.id === this.editId()) this.resetForm();
    });
  }

  submitCategory() {
    this.run(async () => {
      await this.api.addCategory(this.categoryName(), this.categoryType());
      this.categoryName.set('');
    });
  }

  removeCategory(id: number) {
    this.run(() => this.api.deleteCategory(id));
  }

  // Выполняет действие, обновляет данные и показывает ошибку, если она есть
  private async run(action: () => Promise<unknown>) {
    try {
      this.error.set('');
      await action();
      await this.load();
    } catch (e) {
      const problem = e instanceof HttpErrorResponse ? e.error : null;
      const details = problem?.errors && Object.values(problem.errors).flat().join(', ');
      this.error.set(details || problem?.title || 'Не удалось связаться с сервером');
    }
  }

  private async load() {
    let query = '';
    if (this.month()) {
      const [year, number] = this.month().split('-').map(Number);
      const lastDay = new Date(year, number, 0).getDate();
      query = `from=${this.month()}-01&to=${this.month()}-${lastDay}`;
    }
    const [categories, transactions, summary] = await Promise.all([
      this.api.categories(),
      this.api.transactions(query),
      this.api.summary(query),
    ]);
    this.categories.set(categories);
    this.transactions.set(transactions);
    this.summary.set(summary);
  }
}
