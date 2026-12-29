// 金额均为整数分。成员下标是稳定标识，修改名字不改变历史支出。
export interface Bill {
  title: string
  cat: number
  amount: number
  payer: number
  split: number[]
}
export interface Book {
  title: string
  names: string[]
  items: Bill[]
}
export interface Ledger {
  active: number
  books: Book[]
}
export interface Balance {
  id: number
  name: string
  paid: number
  owed: number
  net: number
}
export interface Part {
  id: number
  value: number
}
export interface Transfer {
  from: number
  to: number
  value: number
}
export interface Result {
  rows: Balance[]
  transfers: Transfer[]
  total: number
}
export const categories: string[] = ['餐饮', '交通', '住宿', '门票', '其他']

export function sample(): Ledger {
  return { active: 0, books: [{ title: '周末露营', names: ['安安', '阿泽', '小满'], items: [
    { title: '营地晚餐', cat: 0, amount: 16800, payer: 0, split: [0, 1, 2] },
    { title: '往返打车', cat: 1, amount: 7200, payer: 1, split: [0, 1, 2] },
    { title: '咖啡和点心', cat: 0, amount: 3600, payer: 2, split: [0, 1, 2] }
  ] }] }
}

export function cents(text: string): number {
  const value = text.trim()
  if (!/^\d{1,6}(\.\d{1,2})?$/.test(value)) return 0
  const parts = value.split('.')
  return Number(parts[0]) * 100 + (parts.length > 1 ? Number(parts[1].padEnd(2, '0')) : 0)
}

export function money(value: number): string {
  return (Math.abs(value) / 100).toFixed(2)
}

export function shares(amount: number, split: number[]): Part[] {
  const ids = split.slice().sort((a: number, b: number) => a - b)
  return ids.map((id: number, index: number): Part => {
    return { id: id, value: Math.floor(amount / ids.length) + (index < amount % ids.length ? 1 : 0) }
  })
}

function side(rows: Balance[], sign: number): Part[] {
  return rows.filter((r: Balance) => r.net * sign > 0).map((r: Balance): Part => {
    return { id: r.id, value: Math.abs(r.net) }
  }).sort((a: Part, b: Part) => b.value - a.value || a.id - b.id)
}

export function calculate(book: Book): Result {
  const rows: Balance[] = book.names.map((name: string, id: number): Balance => {
    return { id: id, name: name, paid: 0, owed: 0, net: 0 }
  })
  let total = 0
  for (const b of book.items) {
    total += b.amount
    rows[b.payer].paid += b.amount
    for (const part of shares(b.amount, b.split)) {
      rows[part.id].owed += part.value
    }
  }
  for (const row of rows) row.net = row.paid - row.owed
  const pay = side(rows, -1)
  const receive = side(rows, 1)
  const transfers: Transfer[] = []
  let i = 0
  let j = 0
  while (i < pay.length && j < receive.length) {
    const a = pay[i]
    const b = receive[j]
    const amount = Math.min(a.value, b.value)
    transfers.push({ from: a.id, to: b.id, value: amount })
    a.value -= amount
    b.value -= amount
    if (a.value === 0) i++
    if (b.value === 0) j++
  }
  return { rows: rows, transfers: transfers, total: total }
}

function namesError(names: string[]): string {
  if (names.length < 2 || names.length > 8 || names.some((n: string) => !n || n.length > 6)) {
    return '请填写 2 至 8 个名字，每人最多 6 个字'
  }
  if (new Set<string>(names).size !== names.length) return '成员不能重名'
  return ''
}

export function validateBook(data: Ledger, title: string, names: string[], rename: boolean): string {
  if (!title || title.length > 16) return '请填写不超过 16 个字的账本名称'
  if (data.books.some((b: Book, i: number) => b.title === title && (!rename || i !== data.active))) {
    return '账本名称已存在'
  }
  if (rename && data.books[data.active].names.length !== names.length) return '修改名称时需保留原人数'
  return namesError(names)
}

function isIndex(i: number, length: number): boolean {
  return Number.isInteger(i) && i >= 0 && i < length
}

// 兼容 1.0 的 trips.json。读取异常时禁止写入，避免用示例数据覆盖原账本。
export function validLedger(data: Ledger): boolean {
  try {
    if (!Array.isArray(data.books) || !isIndex(data.active, data.books.length)) return false
    for (const book of data.books) {
      if (typeof book.title !== 'string' || !book.title.trim() || !Array.isArray(book.names) ||
        book.names.some((n: string) => typeof n !== 'string') || namesError(book.names) !== '' ||
        !Array.isArray(book.items)) return false
      const n = book.names.length
      for (const b of book.items) {
        if (typeof b.title !== 'string' || !b.title.trim() || !isIndex(b.cat, categories.length) ||
          !isIndex(b.payer, n) || !Number.isInteger(b.amount) || b.amount < 1 || b.amount > 99999999 ||
          !Array.isArray(b.split) || b.split.length === 0 || new Set<number>(b.split).size !== b.split.length ||
          b.split.some((i: number) => !isIndex(i, n))) return false
      }
    }
    return true
  } catch {
    return false
  }
}
