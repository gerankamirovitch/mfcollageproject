// Все обращения к API собраны здесь
async function request(url, method = 'GET', body) {
  const response = await fetch('/api' + url, {
    method,
    headers: body ? { 'Content-Type': 'application/json' } : {},
    body: body ? JSON.stringify(body) : undefined,
  })
  if (!response.ok) {
    const problem = await response.json().catch(() => null)
    const details = problem?.errors && Object.values(problem.errors).flat().join(', ')
    throw new Error(details || problem?.title || `Ошибка сервера (${response.status})`)
  }
  return response.status === 204 ? null : response.json()
}

export const api = {
  categories: () => request('/categories'),
  addCategory: (data) => request('/categories', 'POST', data),
  deleteCategory: (id) => request(`/categories/${id}`, 'DELETE'),
  transactions: (query) => request(`/transactions?${query}`),
  saveTransaction: (id, data) =>
    id ? request(`/transactions/${id}`, 'PUT', data) : request('/transactions', 'POST', data),
  deleteTransaction: (id) => request(`/transactions/${id}`, 'DELETE'),
  summary: (query) => request(`/summary?${query}`),
}
