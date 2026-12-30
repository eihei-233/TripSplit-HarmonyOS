import { fileIo as fs } from '@kit.CoreFileKit'
import { Ledger, sample, validLedger } from './Ledger'

export class Store {
  private path: string = ''

  async load(dir: string): Promise<Ledger> {
    this.path = dir + '/trips.json'
    try {
      if (!(await fs.access(this.path))) return sample()
      const data: Ledger = JSON.parse(await fs.readText(this.path)) as Ledger
      if (!validLedger(data)) throw new Error('Invalid ledger')
      return data
    } catch {
      throw new Error('Unable to read ledger')
    }
  }

  save(data: Ledger): boolean {
    if (!this.path || !validLedger(data)) return false
    try {
      const tmp = this.path + '.new'
      const json = JSON.stringify(data)
      const file = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC)
      try {
        fs.writeSync(file.fd, json)
        fs.fsyncSync(file.fd)
      } finally {
        fs.closeSync(file)
      }
      if (fs.readTextSync(tmp) !== json) return false
      fs.renameSync(tmp, this.path)
      return true
    } catch {
      return false
    }
  }
}
