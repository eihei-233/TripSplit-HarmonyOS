# 同行分账 2.0

使用 ArkTS 和 ArkUI 原生组件记录 2 至 8 人共同出行的支出。离线可用，无需账号或云端密钥。只计算分账建议，不操作实际资金。

## 在鸿蒙模拟器上运行

使用 DevEco Studio 26.0.1 和配套的 HarmonyOS SDK。建议将工程放在纯英文路径下。

```shell
git clone https://github.com/eihei-233/TripSplit-HarmonyOS.git
cd TripSplit-HarmonyOS
```

1. 用 DevEco Studio 打开仓库根目录，确认能看到 `build-profile.json5`、`AppScope`、`entry` 和 `hvigor`。
2. 在 Tools → Device Manager 中启动 Phone 模拟器，推荐使用 HarmonyOS 7.0.0（26.0.1）镜像。工程同步完成后选中 `entry` 和模拟器，点击 Run。
3. 全新安装后打开「周末露营」，可见三笔支出共 276.00 元。覆盖安装时会保留本机账本。复验初始数据时建议使用新建的模拟器。

真机调试需在 File → Project Structure → Signing Configs 下配置签名后重新构建。

## 示例账本与操作步骤

- 点「记一笔」，金额填 48，用途填「森林公园门票」，分类选「门票」。付款人选阿泽，取消安安的分摊，保留阿泽、小满。两人各分摊 24 元，保存后应为 4 笔共 324 元。
- 强制停止应用后重开，检查门票仍在。点「结算」，小满应转给安安 76 元、阿泽 4 元。点「计算规则」查看计算依据。
- 返回明细并点击门票，点「全选」，三人各分 16 元。保存后，再点门票并确认删除，总额恢复为 276 元。
- 点右上角的账本图标，可新建、切换、删除账本或修改名称。用逗号分隔 2 至 8 个成员姓名，姓名不得重复。修改已有成员名时按原顺序填写，历史支出仍对应原成员。
- 输入 10 元由 3 人分摊，预览应为 3.34、3.33、3.33 元。可选金额为 0.01 至 999999.99 元，至少选择一名分摊人。付款人可以不参与分摊。

## 课程参考与工程结构

参考[华为 ICT 学院 HCCDA-HarmonyOS & Cloud Apps 在线课程](https://e.huawei.com/cn/talent/outPage/#/sxz-course/home?courseId=Nj1MmkH8dPRjoPkfPl7GqOpNxcU)第 3.4、3.5 节和第 4、5 章。源码在 entry/src/main/ets 下。

- entryability/EntryAbility.ets 使用 Stage 模型和 UIAbility 加载主页面。
- pages/Index.ets 使用 Navigation、NavPathStack 和 NavDestination 在首页、结算、支出编辑、账本列表及账本编辑之间导航。@State 保存页面状态，@Prop 向分类图标传参，List、ForEach 和 if 负责列表与空状态。
- model/Ledger.ets 负责整数分换算、分摊、收支合并与账本校验。
- model/Store.ets 使用 Core File Kit 在应用沙箱读写 trips.json，兼容 1.0 的本地账本。先写临时文件并回读校验，再替换旧文件。

## 复测与构建

可选的算法测试使用 Node.js 24 读取 Ledger.ets 并剥离类型声明，直接测试工程函数。无需安装 npm 包。在工程根目录执行以下命令。

```shell
node tests/ledger.test.cjs
```

测试覆盖金额校验、成员校验、余分、示例转账和 10000 组随机账本。运行应用本身无需执行测试。

本次使用华为 Command Line Tools 26.0.1.450、HarmonyOS SDK 26.0.1.130 Release 和 Hvigor 6.26.22。已配置命令行工具的 Windows 环境可在工程根目录执行以下命令。

```shell
hvigorw.bat --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
```

生成的 HAP 位于 entry/build/default/outputs/default/。
