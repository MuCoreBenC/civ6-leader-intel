# 领袖情报与坐城助手（Leader Intel & Settler Advisor）

《文明 6》UI 模组：随时查看**已相遇**领袖的特征与能力；选中开拓者后悬停地块，直接看到该格的坐城评估。

![预览](docs/images/workshop_preview.png)

支持 原版 / 迭起兴衰（XP1）/ 风云变幻（XP2）。

## 功能

### 1. 领袖情报面板
- 入口：顶部按钮条（科技树 / 市政树那一排）里的**书本图标**
- 顶部一排领袖头像，点击切换；自己排第一，已相遇的排前面
- 内容：**文明能力 / 领袖能力 / 独特单位 / 独特建筑·区域·改良 / 议程**
- 未相遇的文明只显示 **?** 头像，不泄露任何信息；在地图上遇到后自动变为可查看
- 能力文本来自游戏自身数据库（与百科"特征与能力"一致），动态数值照原样显示

### 2. 开拓者坐城评估
选中开拓者（或开启「开拓者」滤镜）后，鼠标悬停地块会在光标旁弹出一张**独立评估卡**：

| 内容 | 说明 |
| --- | --- |
| 建城判定 | 可以建城 / 水域 / 不可通行 / 他国领土 / 已有城市 |
| 建城后市中心 | 含保底的 2 粮食、1 生产力，并列出金币、科技、文化、信仰 |
| 水源 | 淡水（住房 +5）/ 海岸（+3）/ 无（+2） |
| 地块资源 | 名称 + 类型（战略 / 奢侈 / 加成） |
| 地貌 | 森林、雨林、泛滥平原、绿洲、自然奇观等 |
| 领土 | 无主 / 我国领土 / 某国领土 |
| 本格与周围 6 格资源 | 本格 + 紧邻一圈，共 7 格的资源统计 |
| 本格与周围 6 格产出合计 | 这 7 格的粮食 / 生产力 / 金币等产出总和 |
| 3 格内资源 | 更大的三环范围资源统计（战略 → 奢侈 → 加成排序） |
| 离最近城市 | 最近城市距离（判断最小间距用） |

> 说明：评估卡是本模组自己绘制的 HUD 面板（不替换游戏原生的地块提示），
> 所以能和任何修改地块提示的模组共存，也不会因为「重新开始」丢失。

## 安装

### 方式 A：DLC 方式（推荐，重启 / 重新开始都不会丢）
1. 下载本仓库（Code → Download ZIP，或 `git clone`）或 Releases 里的压缩包
2. 把 `LeaderIntel` 文件夹整个复制到**游戏安装目录**的 `DLC\` 下：
   `…\Sid Meier's Civilization VI\DLC\LeaderIntel\`
3. 直接启动游戏即可，不需要在附加内容里勾选

> 原理：项目里带了 `<EnabledByDefault>1</EnabledByDefault>`，游戏会把它当成和官方 DLC 同级的常驻内容，
> 不参与「模组列表」的选择流程，因此不会出现"重新开始一局后模组不再加载"的问题。
> 卸载：删掉 `DLC\LeaderIntel` 文件夹即可。

### 方式 B：普通模组方式
1. 把 `LeaderIntel` 文件夹复制到：
   `…\Documents\My Games\Sid Meier's Civilization VI\Mods\`
2. 启动游戏 → 附加内容 → 模组 → 勾选「**领袖情报与坐城助手**」 → 下一步

> 注意：Civ6 的「重新开始」会用游戏自己保存的模组记录重新组建加载列表，
> 本地模组如果在这期间被改过文件（比如更新版本），有可能被剔除掉，表现为整个模组消失。
> 遇到时**重启游戏**即可恢复；想彻底避免就用方式 A。

目录结构应为 `…\LeaderIntel\LeaderIntel.modinfo`。

## 兼容性

- 纯 UI 模组：只做 `UpdateText` + `AddUserInterfaces` + `ImportFiles`，**不替换任何游戏原生 UI 上下文**
- 与 Extended Diplomacy Ribbon（领袖悬挂条）、Sukritact's Simple UI Adjustments、Quick Deals 等可共存
- 坐城评估是独立悬浮卡，原生的地块提示照常显示，两者不会互相覆盖
- `AffectsSavedGames=0`，可随时启用 / 关闭

## 已知限制

- 隐藏议程（游戏随机分配的议程）不显示，与百科一致
- 面板在打开时刷新相遇状态；若在面板打开期间遇到新文明，重开面板即可

## 目录结构

```
LeaderIntel/
├─ LeaderIntel.modinfo
├─ Text/LeaderIntel_Text.xml                 # zh_Hans + en_US 文本
└─ UI/
   ├─ LeaderIntelPanel.xml / .lua            # 领袖情报弹窗
   ├─ LeaderIntelLaunchButton.xml / .lua     # 顶部入口按钮
   ├─ PlotTooltip_Settler.lua                # 原版 / XP1 的地块提示包装
   ├─ PlotTooltip_Settler_Expansion2.lua     # XP2 的地块提示包装
   └─ PlotTooltip_LeaderIntel_Common.lua     # 坐城评估逻辑
```

## License

MIT，见 [LICENSE](LICENSE)。
