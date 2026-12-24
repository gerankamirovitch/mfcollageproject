import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { firstValueFrom } from 'rxjs';

export type CategoryType = 'income' | 'expense';

export interface Category { id: number; name: string; type: CategoryType; }
export interface Transaction { id: number; categoryId: number; amount: number; date: string; comment: string; }
export interface CategoryTotal { categoryId: number; name: string; type: CategoryType; total: number; }
export interface Summary { income: number; expense: number; balance: number; byCategory: CategoryTotal[]; }

// Все обращения к API собраны здесь
@Injectable({ providedIn: 'root' })
export class Api {
  private http = inject(HttpClient);

  categories() {
    return firstValueFrom(this.http.get<Category[]>('/api/categories'));
  }

  addCategory(name: string, type: CategoryType) {
    return firstValueFrom(this.http.post<Category>('/api/categories', { name, type }));
  }

  deleteCategory(id: number) {
    return firstValueFrom(this.http.delete(`/api/categories/${id}`));
  }

  transactions(query: string) {
    return firstValueFrom(this.http.get<Transaction[]>(`/api/transactions?${query}`));
  }

  saveTransaction(id: number | null, data: Omit<Transaction, 'id'>) {
    return firstValueFrom(
      id
        ? this.http.put<Transaction>(`/api/transactions/${id}`, data)
        : this.http.post<Transaction>('/api/transactions', data),
    );
  }

  deleteTransaction(id: number) {
    return firstValueFrom(this.http.delete(`/api/transactions/${id}`));
  }

  summary(query: string) {
    return firstValueFrom(this.http.get<Summary>(`/api/summary?${query}`));
  }
}
