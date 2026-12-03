# 战斗按钮、物品品级图与返回游历按钮改名记录

改名日期为 2026-12-02，核对日期为 2026-12-03。本表收录本次对话点名改过的 18 张 WebP，文件都在 `assets/`。每张图对应的 `.webp.import` 随图改名，另计 18 份。查找旧原稿可按左侧旧文件名搜索。

## 按钮（4 张）

| 旧文件名 | 最终文件名 | 游戏用途 |
| --- | --- | --- |
| `bt-button.webp` | `battle-bt-button.webp` | 战斗主按钮 |
| `bt-chetui.webp` | `battle-bt-chetui.webp` | 战斗撤退 |
| `bt-zhihuan.webp` | `battle-bt-zhihuan.webp` | 战斗置换 |
| `button-return.webp` | `UI-chuwudai-button-return.webp` | 返回游历，储物袋、任务和功法三页共用 |

当前按钮绑定见[战斗界面](../scripts/ui/main_ui.gd)、[储物袋](../scripts/map/map_inventory_screen.gd)、[任务页](../scripts/map/map_task_screen.gd)和[功法页](../scripts/map/map_technique_screen.gd)。

## 物品品级底图与角标（14 张）

| 品级 | 底图旧文件名 | 底图最终文件名 | 角标旧文件名 | 角标最终文件名 |
| --- | --- | --- | --- | --- |
| 下品 | `level-1.webp` | `item-level-level1.webp` | `levelbq-1.webp` | `item-level-levelbq1.webp` |
| 凡品 | `level-2.webp` | `item-level-level2.webp` | `levelbq-2.webp` | `item-level-levelbq2.webp` |
| 良品 | `level-3.webp` | `item-level-level3.webp` | `levelbq-3.webp` | `item-level-levelbq3.webp` |
| 上品 | `level-4.webp` | `item-level-level4.webp` | `levelbq-4.webp` | `item-level-levelbq4.webp` |
| 灵品 | `level-5.webp` | `item-level-level5.webp` | `levelbq-5.webp` | `item-level-levelbq5.webp` |
| **玄品（红底）** | **`level-7.webp`** | **`item-level-level6.webp`** | `levelbq-6.webp` | `item-level-levelbq6.webp` |
| **仙品（金底）** | **`level-6.webp`** | **`item-level-level7.webp`** | `levelbq-7.webp` | `item-level-levelbq7.webp` |

**6／7 的改名顺序。** 第一次统一前缀时，旧底图 6、7 分别改为 `item-level-level6.webp`、`item-level-level7.webp`。随后依更正要求互换这两张底图的文件名，最终为玄品 6、仙品 7。角标始终按下品到仙品顺排 1～7。[底图取图规则](../scripts/map/map_item_quality.gd) · [物品卡角标](../scripts/map/map_inventory_item_card.gd)

## 核对依据

旧版 `852f46c4` 的品级顺序已是玄品第六、仙品第七，底图另查 `BACKGROUND_LEVELS = [1, 2, 3, 4, 5, 7, 6]`。到 `09175bd9`，两张 WebP 按品级改名，同时删去这张对调表。现版按品级序号直接取底图，玄品对应红底原稿 `level-6.png`，仙品对应金底原稿 `level-7.png`。卡片角标也按品级序号取 6、7。[品级取图](../scripts/map/map_item_quality.gd) · [实际卡片](../scripts/map/map_inventory_item_card.gd)

旧路径取自 Git 提交 `852f46c4`，最终路径取自 `09175bd9`。18 对图片均由 Git 识别为内容完全相同的改名（`R100`）。另逐张核对当前工作区的图片字节、导入 UID、导入参数和源文件路径，并检查运行代码、场景、数据、测试及工具中的旧资源路径。
