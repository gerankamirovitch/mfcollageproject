import { useCallback, useEffect, useState } from 'react'
import { api } from './api.js'

const money = (value) =>
  value.toLocaleString('ru-RU', { style: 'currency', currency: 'RUB', maximumFractionDigits: 2 })

// Сегодняшняя дата в формате ГГГГ-ММ-ДД по местному времени
const today = () => new Date().toLocaleDateString('sv-SE')

// Первый и последний день выбранного месяца
function period(month) {
  if (!month) return ''
  const [year, number] = month.split('-').map(Number)
  const lastDay = new Date(year, number, 0).getDate()
  return `from=${month}-01&to=${month}-${lastDay}`
}

const emptyForm = () => ({ categoryId: '', amount: '', date: today(), comment: '' })

export default function App() {
  const [month, setMonth] = useState(today().slice(0, 7))
  const [categories, setCategories] = useState([])
  const [transactions, setTransactions] = useState([])
  const [summary, setSummary] = useState({ income: 0, expense: 0, balance: 0, byCategory: [] })
  const [form, setForm] = useState(emptyForm)
  const [editId, setEditId] = useState(null)
  const [newCategory, setNewCategory] = useState({ name: '', type: 'expense' })
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    const query = period(month)
    const [c, t, s] = await Promise.all([api.categories(), api.transactions(query), api.summary(query)])
    setCategories(c)
    setTransactions(t)
    setSummary(s)
  }, [month])

  useEffect(() => {
    load().catch((e) => setError(e.message))
  }, [load])

  // Выполняет действие, обновляет данные и показывает ошибку, если она есть
  async function run(action) {
    try {
      setError('')
      await action()
      await load()
    } catch (e) {
      setError(e.message)
    }
  }

  function resetForm() {
    setForm(emptyForm())
    setEditId(null)
  }

  function submitTransaction(event) {
    event.preventDefault()
    run(async () => {
      await api.saveTransaction(editId, {
        ...form,
        categoryId: Number(form.categoryId),
        amount: Number(form.amount),
      })
      resetForm()
    })
  }

  function submitCategory(event) {
    event.preventDefault()
    run(async () => {
      await api.addCategory(newCategory)
      setNewCategory({ ...newCategory, name: '' })
    })
  }

  function edit(item) {
    setEditId(item.id)
    setForm({
      categoryId: String(item.categoryId),
      amount: String(item.amount),
      date: item.date,
      comment: item.comment,
    })
    window.scrollTo({ top: 0, behavior: 'smooth' })
  }

  const change = (field) => (e) => setForm({ ...form, [field]: e.target.value })
  const findCategory = (id) => categories.find((c) => c.id === id)
  const maxTotal = Math.max(1, ...summary.byCategory.map((c) => c.total))

  return (
    <main>
      <header>
        <h1>Доходы и расходы</h1>
        <label>
          Месяц
          <input type="month" value={month} onChange={(e) => setMonth(e.target.value)} />
        </label>
      </header>

      {error && <p className="error" role="alert">{error}</p>}

      <section className="cards">
        <div><span>Доходы</span><strong className="income">{money(summary.income)}</strong></div>
        <div><span>Расходы</span><strong className="expense">{money(summary.expense)}</strong></div>
        <div><span>Баланс</span><strong>{money(summary.balance)}</strong></div>
      </section>

      <section>
        <h2>{editId ? 'Изменить операцию' : 'Новая операция'}</h2>
        <form onSubmit={submitTransaction}>
          <select value={form.categoryId} onChange={change('categoryId')} required aria-label="Категория">
            <option value="">Категория…</option>
            {[['income', 'Доходы'], ['expense', 'Расходы']].map(([type, title]) => (
              <optgroup key={type} label={title}>
                {categories.filter((c) => c.type === type).map((c) => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </optgroup>
            ))}
          </select>
          <input type="number" min="0.01" step="0.01" placeholder="Сумма" value={form.amount}
            onChange={change('amount')} required />
          <input type="date" value={form.date} onChange={change('date')} required aria-label="Дата" />
          <input placeholder="Комментарий" value={form.comment} onChange={change('comment')} />
          <button>{editId ? 'Сохранить' : 'Добавить'}</button>
          {editId && <button type="button" className="secondary" onClick={resetForm}>Отмена</button>}
        </form>
      </section>

      <section>
        <h2>Операции</h2>
        {transactions.length === 0 ? (
          <p className="muted">За этот месяц операций нет.</p>
        ) : (
          <div className="scroll">
            <table>
              <thead>
                <tr><th>Дата</th><th>Категория</th><th>Комментарий</th><th className="right">Сумма</th><th></th></tr>
              </thead>
              <tbody>
                {transactions.map((item) => {
                  const category = findCategory(item.categoryId)
                  return (
                    <tr key={item.id}>
                      <td>{item.date.split('-').reverse().join('.')}</td>
                      <td>{category?.name}</td>
                      <td>{item.comment}</td>
                      <td className={`right ${category?.type}`}>
                        {category?.type === 'expense' ? '−' : '+'}{money(item.amount)}
                      </td>
                      <td className="actions">
                        <button className="secondary" onClick={() => edit(item)}>Изменить</button>
                        <button className="secondary" onClick={() => {
                          if (confirm('Удалить операцию?')) run(async () => {
                            await api.deleteTransaction(item.id)
                            if (item.id === editId) resetForm()
                          })
                        }}>Удалить</button>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {summary.byCategory.length > 0 && (
        <section>
          <h2>По категориям</h2>
          {summary.byCategory.map((c) => (
            <div className="bar" key={c.categoryId}>
              <span>{c.name}</span>
              <div><i className={c.type} style={{ width: `${(c.total / maxTotal) * 100}%` }} /></div>
              <span className="right">{money(c.total)}</span>
            </div>
          ))}
        </section>
      )}

      <section>
        <h2>Категории</h2>
        <form onSubmit={submitCategory}>
          <input placeholder="Название категории" value={newCategory.name} required
            onChange={(e) => setNewCategory({ ...newCategory, name: e.target.value })} />
          <select value={newCategory.type} aria-label="Тип категории"
            onChange={(e) => setNewCategory({ ...newCategory, type: e.target.value })}>
            <option value="expense">Расход</option>
            <option value="income">Доход</option>
          </select>
          <button>Добавить категорию</button>
        </form>
        <ul className="chips">
          {categories.map((c) => (
            <li key={c.id} className={c.type}>
              {c.name}
              <button aria-label={`Удалить категорию ${c.name}`}
                onClick={() => run(() => api.deleteCategory(c.id))}>×</button>
            </li>
          ))}
        </ul>
      </section>
    </main>
  )
}
