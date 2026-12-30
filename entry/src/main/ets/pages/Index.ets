import { Balance, Bill, Book, Ledger, Part, Result, Transfer, calculate, categories, cents, money,
  sample, shares, validateBook } from '../model/Ledger'
import { Store } from '../model/Store'

const ink = '#142F2A'
const green = '#066653'
const grey = '#5D766E'
const bg = '#F4F7F3'
const mint = '#E2F3EB'
const red = '#B34130'
const catImages: Resource[] = [$r('app.media.ic_0'), $r('app.media.ic_1'), $r('app.media.ic_2'),
  $r('app.media.ic_3'), $r('app.media.ic_4')]
const tints: string[] = ['#FFEAD4', '#E4EEFF', '#EDE6FF', '#D6F2E6', '#FCE4EB']
const colors: string[] = ['#B75516', '#295F9F', '#704CAF', '#147356', '#B1466A']

@Component
struct CategoryIcon {
  @Prop index: number
  @Prop diameter: number = 40
  build() {
    Image(catImages[this.index]).width(this.diameter).height(this.diameter).padding(this.diameter * 0.24)
      .backgroundColor(tints[this.index]).borderRadius(this.diameter * 0.34)
      .accessibilityText(categories[this.index])
  }
}

@Entry
@Component
struct Index {
  private paths: NavPathStack = new NavPathStack()
  private store: Store = new Store()
  @State data: Ledger = sample()
  @State result: Result = calculate(this.data.books[0])
  @State loading: boolean = true
  @State failed: boolean = false
  @State editIndex: number = -1
  @State price: string = ''
  @State purpose: string = ''
  @State category: number = 0
  @State payer: number = 0
  @State split: number[] = []
  @State renaming: boolean = false
  @State bookTitle: string = ''
  @State memberText: string = ''
  @State error: string = ''

  aboutToAppear(): void {
    this.loadLedger()
  }

  private async loadLedger(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext()
      if (!context) throw new Error('Missing context')
      this.data = await this.store.load(context.filesDir)
      this.result = calculate(this.book())
    } catch {
      this.failed = true
    } finally {
      this.loading = false
    }
  }

  private book(): Book {
    return this.data.books[this.data.active]
  }

  private copy(): Ledger {
    return JSON.parse(JSON.stringify(this.data)) as Ledger
  }

  // 用一份完整的新对象更新界面。磁盘写入失败时保留旧值及未保存的表单。
  private commit(next: Ledger, message: string, home: boolean = false): void {
    if (!this.store.save(next)) {
      this.toast('无法保存，请检查存储空间后重试')
      return
    }
    this.data = next
    this.result = calculate(this.book())
    if (home) this.paths.clear()
    else this.paths.pop()
    this.toast(message)
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 1500 })
    } catch {
      console.warn('Toast unavailable')
    }
  }

  private allIds(): number[] {
    return this.book().names.map((n: string, i: number) => i)
  }

  private edit(i: number): void {
    this.editIndex = i
    const bill = this.book().items[i]
    this.price = i < 0 ? '' : money(bill.amount)
    this.purpose = i < 0 ? '' : bill.title
    this.category = i < 0 ? 0 : bill.cat
    this.payer = i < 0 ? 0 : bill.payer
    this.split = i < 0 ? this.allIds() : bill.split.slice()
    this.error = ''
    this.paths.pushPathByName('bill', undefined)
  }

  private preview(): string {
    const count = this.split.length
    const amount = cents(this.price)
    if (!count) return '请至少选择一位分摊成员'
    if (!amount) return '已选 ' + count + ' 人，输入金额查看分摊'
    if (amount % count === 0) return count + ' 人分摊，每人 ¥' + money(amount / count)
    return shares(amount, this.split).map((p: Part) =>
      this.book().names[p.id] + ' ¥' + money(p.value)).join('  ·  ')
  }

  private saveBill(): void {
    const amount = cents(this.price)
    if (!amount) this.error = '请输入 0.01 至 999999.99 元，最多两位小数'
    else if (!this.purpose.trim()) this.error = '请填写用途'
    else if (!this.split.length) this.error = '请至少选择一位分摊成员'
    else {
      const next = this.copy()
      const items = next.books[next.active].items
      const bill: Bill = { title: this.purpose.trim(), amount: amount, cat: this.category,
        payer: this.payer, split: this.split.slice() }
      if (this.editIndex < 0) items.unshift(bill)
      else items[this.editIndex] = bill
      this.commit(next, this.editIndex < 0 ? '支出已保存' : '支出已更新')
    }
  }

  private editBook(rename: boolean): void {
    this.renaming = rename
    this.bookTitle = rename ? this.book().title : ''
    this.memberText = rename ? this.book().names.join('，') : ''
    this.error = ''
    this.paths.pushPathByName('bookForm', undefined)
  }

  private saveBook(): void {
    const title = this.bookTitle.trim()
    const names = this.memberText.split(/[,，、]/).map((s: string) => s.trim())
    this.error = validateBook(this.data, title, names, this.renaming)
    if (this.error) return
    const next = this.copy()
    if (this.renaming) {
      next.books[next.active].title = title
      next.books[next.active].names = names
    } else {
      next.books.push({ title: title, names: names, items: [] })
      next.active = next.books.length - 1
    }
    this.commit(next, this.renaming ? '名称已更新' : '已创建账本', true)
  }

  private remove(isBook: boolean, i: number): void {
    if (isBook && this.data.books.length < 2) return
    const title = isBook ? this.data.books[i].title : this.book().items[i].title
    this.getUIContext().showAlertDialog({
      title: isBook ? '删除账本？' : '删除支出？',
      message: '将删除「' + title + '」' + (isBook ? '及其全部支出' : '') + '，此操作无法撤销。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '确认删除', fontColor: red, action: () => {
        const next = this.copy()
        if (isBook) {
          next.books.splice(i, 1)
          if (i < next.active) next.active--
          else if (i === next.active) next.active = 0
        } else {
          next.books[next.active].items.splice(i, 1)
        }
        this.commit(next, isBook ? '账本已删除' : '支出已删除', isBook)
      } }
    })
  }

  private rules(): void {
    this.getUIContext().showAlertDialog({
      title: '计算规则',
      message: '每笔费用由选中的成员均分。余分按账本成员顺序分配，每人至多多承担一分。付款人可以不参与分摊。\n\n已付减去分摊，正数为应收，负数为应付。双方按差额从大到小依次抵扣，得到转账建议。',
      confirm: { value: '知道了', action: () => {} }
    })
  }

  @Builder
  header(title: string, home: boolean = false, books: boolean = false) {
    Row({ space: 10 }) {
      if (home) {
        Image($r('app.media.app_icon')).width(33).height(33).borderRadius(11)
      } else {
        Image($r('app.media.ic_right')).rotate({ angle: 180 }).width(38).height(38).padding(9)
          .backgroundColor(Color.White).borderRadius(20).accessibilityText('返回')
          .onClick(() => { this.paths.pop() })
      }
      Text(title).fontSize(home ? 21 : 20).fontWeight(FontWeight.Bold).fontColor(ink).layoutWeight(1)
      if (books) {
        Image($r('app.media.ic_books')).width(39).height(39).padding(10).borderRadius(20)
          .backgroundColor(Color.White).accessibilityText('我的账本')
          .onClick(() => { this.paths.pushPathByName('books', undefined) })
      }
    }.height(66).width('100%').padding({ left: 18, right: 18 })
  }

  @Builder
  avatar(id: number) {
    Text(Array.from(this.book().names[id])[0]).width(29).height(29).borderRadius(15)
      .fontSize(12).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
      .fontColor(colors[(id + 3) % 5]).backgroundColor(tints[(id + 3) % 5])
      .border({ width: 1.5, color: Color.White })
  }

  @Builder
  bookLink() {
    Row({ space: 5 }) {
      Text(this.book().title).fontSize(16).fontColor(ink).fontWeight(FontWeight.Bold)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '78%' })
      Image($r('app.media.ic_down')).width(16).height(16)
    }.height(34).onClick(() => { this.paths.pushPathByName('books', undefined) })
  }

  @Builder
  hero() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($r('app.media.camp')).width('100%').height(184).objectFit(ImageFit.Fill)
      Column() {
        this.bookLink()
        Text('共同支出（元）').fontSize(13).fontColor('#315F54').margin({ top: 14 })
        Row({ space: 3 }) {
          Text('¥').fontSize(21).fontColor(green).fontWeight(FontWeight.Medium)
          Text(money(this.result.total)).fontColor('#073F34').fontWeight(FontWeight.Bold)
            .maxFontSize(36).minFontSize(16).maxLines(1).height(47).width('100%').layoutWeight(1)
        }.width('67%').height(47)
        Row({ space: 2 }) {
          ForEach(this.book().names.slice(0, 4), (n: string, i: number) => {
            this.avatar(i)
          }, (n: string, i: number) => i + n)
          Text(this.book().names.length + ' 人同行').fontSize(12).fontColor('#154F41')
            .fontWeight(FontWeight.Medium).margin({ left: 5 })
        }.margin({ top: 14 })
      }.width('100%').padding({ left: 18, top: 11 }).alignItems(HorizontalAlign.Start)
    }.width('100%').height(184).clip(true).borderRadius(23)
  }

  @Builder
  sectionTitle(title: string, help: boolean = false) {
    Row() {
      Text(title).fontSize(18).fontWeight(FontWeight.Bold).fontColor(ink).layoutWeight(1)
      if (help) {
        Row({ space: 5 }) {
          Text('计算规则').fontSize(13).fontColor(green)
          Image($r('app.media.ic_info')).width(15).height(15)
        }.height(38).onClick(() => this.rules())
      } else {
        Text(title === '支出明细' ? '共 ' + this.book().items.length + ' 笔' :
          this.result.transfers.length + ' 笔转账').fontSize(13).fontColor(grey)
      }
    }.width('100%').height(52).margin({ top: 4 })
  }

  @Builder
  billRow(b: Bill, i: number) {
    Row({ space: 11 }) {
      CategoryIcon({ index: b.cat })
      Column({ space: 6 }) {
        Text(b.title).fontColor(ink).fontWeight(FontWeight.Medium).fontSize(15)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.book().names[b.payer] + ' 付款 · ' +
          (b.split.length === this.book().names.length ? '全员' : b.split.length + ' 人') + '分摊')
          .fontSize(12).fontColor(grey).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Text('¥' + money(b.amount)).fontColor(ink).fontWeight(FontWeight.Bold).fontSize(17)
    }.width('100%').height(73).padding({ left: 14, right: 14 }).backgroundColor(Color.White)
      .borderRadius({ topLeft: i === 0 ? 18 : 0, topRight: i === 0 ? 18 : 0,
        bottomLeft: i === this.book().items.length - 1 ? 18 : 0,
        bottomRight: i === this.book().items.length - 1 ? 18 : 0 })
      .onClick(() => this.edit(i))
  }

  @Builder
  footer(settled: boolean) {
    Row() {
      Column({ space: 4 }) {
        Image(settled ? $r('app.media.ic_list_muted') : $r('app.media.ic_list')).width(20).height(20)
        Text('明细').fontColor(settled ? grey : green).fontSize(12)
      }.layoutWeight(1).justifyContent(FlexAlign.Center).height(54)
        .onClick(() => { if (settled) this.paths.pop() })
      Button() {
        Row({ space: 6 }) {
          Image($r('app.media.ic_plus')).width(20).height(20)
          Text('记一笔').fontColor(Color.White).fontWeight(FontWeight.Bold).fontSize(17)
        }
      }.width('39%').height(48).borderRadius(16).backgroundColor(green).onClick(() => this.edit(-1))
      Column({ space: 4 }) {
        Image(settled ? $r('app.media.ic_swap') : $r('app.media.ic_swap_muted')).width(20).height(20)
        Text('结算').fontColor(settled ? green : grey).fontSize(12)
      }.layoutWeight(1).justifyContent(FlexAlign.Center).height(54)
        .onClick(() => { if (!settled) this.paths.pushPathByName('settle', undefined) })
    }.height(69).width('100%').backgroundColor(Color.White)
  }

  @Builder
  home() {
    Column() {
      this.header('同行分账', true, true)
      List() {
        ListItem() { this.hero() }
        ListItem() { this.sectionTitle('支出明细') }
        if (this.book().items.length === 0) {
          ListItem() {
            Text('还没有支出，点击下方「记一笔」').fontColor(grey).fontSize(14)
              .width('100%').textAlign(TextAlign.Center).height(100).backgroundColor(Color.White).borderRadius(18)
          }
        } else {
          ForEach(this.book().items, (item: Bill, i: number) => {
            ListItem() {
              this.billRow(item, i)
            }
          }, (item: Bill, i: number) => i + '/' + this.data.active + '/' + this.book().items.length + '/' + this.book().names.join(',') + JSON.stringify(item))
          ListItem() {
            Row({ space: 4 }) {
              Text('合并收支后，建议转账 ' + this.result.transfers.length + ' 笔')
                .fontColor('#315F54').fontSize(13).layoutWeight(1)
              Text('看结算').fontSize(13).fontColor(green).fontWeight(FontWeight.Bold)
              Image($r('app.media.ic_right')).height(15).width(15)
            }.width('100%').height(48).padding({ left: 15, right: 12 }).borderRadius(15)
              .backgroundColor('#E4F0E9').margin({ top: 14 })
              .onClick(() => { this.paths.pushPathByName('settle', undefined) })
          }
        }
        ListItem() {
          Text('账本仅保存在本机').fontColor(grey).fontSize(12).width('100%').height(46).textAlign(TextAlign.Center)
        }
      }.layoutWeight(1).width('100%').padding({ left: 16, right: 16 }).scrollBar(BarState.Off)
      this.footer(false)
    }.backgroundColor(bg).height('100%').width('100%')
  }
  @Builder
  settlement() {
    Column() {
      this.header('结算', false, true)
      Scroll() {
        Column() {
          Row() {
            this.bookLink()
            Blank()
            Text('共 ¥' + money(this.result.total)).fontColor(green).fontSize(14)
          }.width('100%').padding({ left: 14, right: 14 }).height(53).borderRadius(16).backgroundColor(mint)
          this.sectionTitle('转账建议')
          Column() {
            if (this.result.transfers.length === 0) {
              Text('无需转账').fontSize(15).fontColor(grey).height(64)
            }
            ForEach(this.result.transfers, (t: Transfer) => {
              Row({ space: 8 }) {
                Text(this.book().names[t.from]).fontColor(ink).fontSize(15).fontWeight(FontWeight.Medium)
                  .constraintSize({ maxWidth: '26%' })
                Image($r('app.media.ic_arrow')).width(20).height(20)
                Text(this.book().names[t.to]).fontColor(ink).fontSize(15).fontWeight(FontWeight.Medium)
                  .constraintSize({ maxWidth: '26%' })
                Blank()
                Text('¥' + money(t.value)).maxFontSize(17).minFontSize(11).maxLines(1).constraintSize({ maxWidth: '35%' }).fontWeight(FontWeight.Bold).fontColor(ink)
              }.width('100%').constraintSize({ minHeight: 56 })
            }, (t: Transfer) => JSON.stringify(t))
          }.width('100%').padding({ left: 16, right: 16 }).backgroundColor(Color.White).borderRadius(18)
          this.sectionTitle('成员收支', true)
          Column() {
            ForEach(this.result.rows, (r: Balance) => {
              Column({ space: 5 }) {
                Row({ space: 8 }) {
                  this.avatar(r.id)
                  Text(r.name).fontColor(ink).fontSize(15).layoutWeight(1).fontWeight(FontWeight.Medium)
                  Text(r.net === 0 ? '已平衡' : (r.net > 0 ? '应收 ¥' : '应付 ¥') + money(r.net))
                    .fontColor(r.net === 0 ? grey : r.net > 0 ? green : red).fontSize(16).fontWeight(FontWeight.Bold)
                }.width('100%')
                Text('已付 ¥' + money(r.paid) + '　 分摊 ¥' + money(r.owed)).fontSize(13).fontColor(grey)
              }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 13, bottom: 13 })
              if (r.id < this.result.rows.length - 1) {
                Divider().color('#EDF2EE')
              }
            }, (r: Balance) => JSON.stringify(r))
          }.width('100%').padding({ left: 16, right: 16 }).backgroundColor(Color.White).borderRadius(18)
          Text('只提供分账建议，不会发起实际转账').fontSize(12).fontColor(grey).height(52)
        }.padding({ left: 16, right: 16 }).width('100%')
      }.layoutWeight(1).width('100%').align(Alignment.Top).scrollBar(BarState.Off)
      this.footer(true)
    }.width('100%').height('100%').backgroundColor(bg)
  }

  @Builder
  fieldLabel(title: string) {
    Text(title).fontSize(15).fontWeight(FontWeight.Medium).fontColor(ink).height(38)
  }

  @Builder
  choice(name: string, i: number, multi: boolean, selected: boolean) {
    Row({ space: 4 }) {
      if (selected) {
        Image($r('app.media.ic_ok')).width(15).height(15)
      }
      Text(name).fontColor(selected ? green : ink).fontSize(14)
        .fontWeight(selected ? FontWeight.Medium : FontWeight.Regular)
    }.height(38).constraintSize({ minWidth: 80 }).justifyContent(FlexAlign.Center).padding({ left: 12, right: 12 }).borderRadius(13)
      .backgroundColor(selected ? '#D9F2E7' : Color.White)
      .border({ color: selected ? '#21836B' : '#DDE7E1', width: 1 })
      .margin({ right: 8, bottom: 7 }).onClick(() => {
        this.error = ''
        if (multi) {
          this.split = this.split.includes(i) ? this.split.filter((k: number) => k !== i) : this.split.concat(i)
        } else {
          this.payer = i
        }
      })
  }

  @Builder
  memberOptions(multi: boolean) {
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(this.book().names, (name: string, i: number) => {
        this.choice(name, i, multi, multi ? this.split.includes(i) : this.payer === i)
      }, (n: string, i: number) => n + i + '/' + (multi ? this.split.includes(i) : this.payer === i))
    }.width('100%')
  }

  @Builder
  submit(label: string, isBill: boolean) {
    Column({ space: 7 }) {
      if (this.error !== '') {
        Text(this.error).fontColor(red).fontSize(13)
      }
      Button(label).fontColor(Color.White).fontSize(16).fontWeight(FontWeight.Bold)
        .backgroundColor(green).width('100%').height(48).borderRadius(16)
        .onClick(() => {
          if (isBill) this.saveBill()
          else this.saveBook()
        })
      if (isBill && this.editIndex >= 0) {
        Text('删除这笔支出').fontColor(red).fontSize(15).height(36)
          .onClick(() => this.remove(false, this.editIndex))
      }
    }.width('100%').padding({ left: 18, right: 18, top: 8, bottom: 12 })
  }

  @Builder
  billForm() {
    Column() {
      this.header(this.editIndex < 0 ? '记一笔' : '编辑支出')
      Scroll() {
        Column() {
          Column() {
            Text('支出金额（元）').fontSize(13).fontColor('#33675B')
            Row() {
              Text('¥').fontColor(green).fontSize(26).fontWeight(FontWeight.Bold)
              TextInput({ text: this.price, placeholder: '0.00' }).type(InputType.NUMBER_DECIMAL)
                .layoutWeight(1).maxLength(9).fontSize(34).fontWeight(FontWeight.Bold).height(55)
                .fontColor('#073F34').backgroundColor(Color.Transparent).placeholderColor('#80AA98')
                .padding({ left: 9 }).onChange((v: string) => { this.price = v; this.error = '' })
            }.width('100%')
          }.width('100%').backgroundColor('#DCF2E6').borderRadius(19)
            .alignItems(HorizontalAlign.Start).padding({ top: 13, bottom: 6, left: 16, right: 16 })
          this.fieldLabel('用途')
          TextInput({ text: this.purpose, placeholder: '这笔钱花在哪里？' }).maxLength(24).fontSize(16)
            .height(45).borderRadius(14).fontColor(ink).backgroundColor(Color.White)
            .onChange((s: string) => { this.purpose = s; this.error = '' })
          this.fieldLabel('分类')
          Row() {
            ForEach(categories, (cat: string, i: number) => {
              Column({ space: 5 }) {
                CategoryIcon({ index: i, diameter: 33 })
                Text(cat).fontSize(13).fontColor(this.category === i ? green : ink)
                  .fontWeight(this.category === i ? FontWeight.Bold : FontWeight.Regular)
              }.width('18.4%').justifyContent(FlexAlign.Center).height(70).backgroundColor(Color.White)
                .borderRadius(15).border({ width: this.category === i ? 1.5 : 0, color: green })
                .onClick(() => { this.category = i; this.error = '' })
            }, (cat: string) => cat)
          }.width('100%').justifyContent(FlexAlign.SpaceBetween)
          this.fieldLabel('谁付了钱')
          this.memberOptions(false)
          Row() {
            this.fieldLabel('谁来分摊')
            Blank()
            Text('全选').fontSize(14).fontColor(green).height(38)
              .onClick(() => { this.split = this.allIds(); this.error = '' })
          }.width('100%')
          this.memberOptions(true)
          Text(this.preview()).fontColor(green).fontSize(14).lineHeight(21).width('100%')
            .padding(12).textAlign(TextAlign.Center).backgroundColor(mint).borderRadius(14)
            .margin({ top: 6, bottom: 6 })
        }.width('100%').padding({ left: 18, right: 18 }).alignItems(HorizontalAlign.Start)
      }.width('100%').layoutWeight(1).align(Alignment.Top).scrollBar(BarState.Off)
      this.submit(this.editIndex < 0 ? '保存支出' : '保存修改', true)
    }.width('100%').height('100%').backgroundColor(bg)
  }

  @Builder
  bookList() {
    Column() {
      this.header('我的账本')
      List({ space: 11 }) {
        ForEach(this.data.books, (b: Book, i: number) => {
          ListItem() {
            Row({ space: 10 }) {
              Column({ space: 8 }) {
                Text(b.title).fontSize(17).fontColor(ink).fontWeight(FontWeight.Medium)
                Text(b.names.length + ' 人 · ' + b.items.length + ' 笔 · ¥' + money(calculate(b).total))
                  .fontSize(13).fontColor(grey)
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                .onClick(() => {
                  const next = this.copy()
                  next.active = i
                  this.commit(next, '已打开账本', true)
                })
              if (i === this.data.active) {
                Image($r('app.media.ic_ok')).height(20).width(20)
              }
              if (this.data.books.length > 1) {
                Text('删除').fontColor(red).fontSize(14).height(42).onClick(() => this.remove(true, i))
              }
            }.width('100%').padding(17).borderRadius(18)
              .backgroundColor(i === this.data.active ? mint : Color.White)
          }
        }, (b: Book, i: number) => i + '/' + b.title + '/' + this.data.active + '/' + b.items.length)
        ListItem() {
          Row() {
            Text('修改当前账本和成员名称').fontSize(14).fontColor(green).height(45)
              .onClick(() => this.editBook(true))
            Blank()
            Text('计算规则').fontSize(14).fontColor(green).height(45).onClick(() => this.rules())
          }.padding({ left: 3, right: 3 }).width('100%')
        }
      }.width('100%').padding({ left: 18, right: 18 }).layoutWeight(1)
      Button('新建账本').backgroundColor(green).height(48).width('90%').fontSize(16)
        .fontWeight(FontWeight.Bold).borderRadius(16).margin({ bottom: 13 }).onClick(() => this.editBook(false))
    }.width('100%').height('100%').backgroundColor(bg)
  }

  @Builder
  bookForm() {
    Column() {
      this.header(this.renaming ? '修改名称' : '新建账本')
      Scroll() {
        Column() {
          this.fieldLabel('账本名称')
          TextInput({ text: this.bookTitle, placeholder: '例如，毕业旅行' }).maxLength(16)
            .fontSize(16).backgroundColor(Color.White).borderRadius(14).fontColor(ink).height(49)
            .onChange((s: string) => { this.bookTitle = s; this.error = '' })
          this.fieldLabel('同行成员')
          TextInput({ text: this.memberText, placeholder: '小雨，阿南，小北' }).fontSize(16)
            .backgroundColor(Color.White).borderRadius(14).fontColor(ink).height(49)
            .onChange((s: string) => { this.memberText = s; this.error = '' })
          Text((this.renaming ? '按原顺序修改，保留原人数和历史账目。' : '填写 2 至 8 人，用逗号分隔。') +
            '每个名字最多 6 个字。').fontColor(grey).fontSize(14).lineHeight(23).margin({ top: 12 })
        }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 18, right: 18 })
      }.layoutWeight(1).align(Alignment.Top).width('100%')
      this.submit(this.renaming ? '保存修改' : '创建并打开', false)
    }.width('100%').height('100%').backgroundColor(bg)
  }

  @Builder
  destination(name: string) {
    NavDestination() {
      if (name === 'settle') {
        this.settlement()
      } else if (name === 'bill') {
        this.billForm()
      } else if (name === 'books') {
        this.bookList()
      } else if (name === 'bookForm') {
        this.bookForm()
      }
    }.hideTitleBar(true)
  }

  build() {
    Navigation(this.paths) {
      if (this.loading) {
        LoadingProgress().width(40).height(40).color(green)
      } else if (this.failed) {
        Text('无法打开本地账本。原文件已保留，请检查设备存储后重新启动。')
          .padding(28).fontSize(16).fontColor(red)
      } else {
        this.home()
      }
    }.mode(NavigationMode.Stack).navDestination(this.destination).hideTitleBar(true)
      .width('100%').height('100%').backgroundColor(bg)
  }
}
