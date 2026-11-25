# 剧情事件图画风与人物参考

更新：2026-11-19。用户明确本批剧情图以既有主线风格为准。以下记录制作要求；本批新图仍待视觉审阅，不把新稿自动定为标准。

## 权威参考

- [主线四·医馆惜别v02](../output/imagegen/人物与剧情图片/剧情图片/青石镇/医馆惜别/clinic-farewell-qinghe-v02.png)及[实际首版提示词](../output/imagegen/人物与剧情图片/剧情图片/青石镇/医馆惜别/prompt-v01.txt)。
- [主线四·药铺辞别v02](../output/imagegen/人物与剧情图片/剧情图片/青石镇/药铺辞别/qingshi-herbshop-farewell-v02.png)及[视角修订提示词](../output/imagegen/人物与剧情图片/剧情图片/青石镇/药铺辞别/prompt-v02.txt)。
- [主线三·海边的家v02](../output/imagegen/人物与剧情图片/剧情图片/白沙村/海边的家/baisha-homecoming-v02.png)及[人物表情修订提示词](../output/imagegen/人物与剧情图片/剧情图片/白沙村/海边的家/prompt-v02.txt)。

《医馆惜别》原提示词的画风核心为：

> match existing finely painted semi-realistic Chinese fantasy game story CG, natural warm skin, delicate but credible adult facial anatomy, tactile embroidered cloth, believable wood/ceramic/bamboo surfaces, refined brush detail, balanced warm sunlight and cool sage/ivory clothing. Moderate depth, clear face and gesture, no excessive photographic blur, no plastic 3D, no flat anime/chibi proportions, no artificial glamour lighting.

其中浅绿／米白衣色和刺绣属于清禾的角色设定，其他角色使用自己的已定衣装，不能机械照抄。

## 用户最新澄清

保留旧任务图对环境、衣装、器物及发丝细节的刻画。此次首张主要问题是人物太拟真，不表示要把整张图去纹理、压平或卡通化。使用精细半写实国风游戏插画，面部以柔和、经过提炼的体积与明暗塑造；避免古装真人摄影感，也避免平涂色块、卡通线条、动漫脸重造及简化环境。

人物必须直接参考已定头像：脸型、五官、年龄感、发型与衣装保持身份一致，姿势、头颈和表情服从当前剧情，不能凭印象另造一张脸。杜明川与陆行远无亲缘，不能混为同一面孔。头像的方形脸部占幅要求不套用横幅剧情镜头。

每张出图前分别指定：主线成图负责画风；认可头像负责人物身份；实景地图／现用地点插画负责布局材质；旧稿只保留仍正确的动作和构图。模型输入应明确这些角色，不能只在文字里提到参考名而省略身份参考。遭否定的卡通稿不能作为后续画风来源。

默认剧情图16:9、整张不透明；主角不出现，也不出现其手、肩、背影、倒影或影子。第一视角交谈时对象自然看向玩家；人物之间交谈、看器物时按动作安排视线。不得烘焙任务文字或UI。

[本批11张与全部实际调用记录](../output/imagegen/人物与剧情图片/剧情图片/三支线_20261119/README.md)保存了初稿问题、主线重新校准、最终候选与历史版本。后续依用户审阅继续更新，不覆盖既有原图。

## 正式命名与一次交付（2026-11-19）

用户要求以后出图一步到位包含命名。开画前查 assets 同用途现用文件及绑定配置，确定正式文件名；生成完成时一并做好正式命名、原图归档、已要求的下载副本与尺寸处理、交付清单和哈希核验，不留到用户再次催促改名。

- 支线剧情：`map-event-z{支线号}-{段号}.png`；同段多图沿用历史 `a/b` 后缀，如 `map-event-2-2a.webp`，本批为 `map-event-z8-3a.png`（海岸石矿旁N33）与 `map-event-z8-3b.png`（潮岸石隙旁N32）。
- 主线剧情：`map-event-{主线号}-{段号}.png`。
- 支线面板大图：`UI-task-right-zhi-{任务名拼音}.png`；小图：`UI-task-mid-zhi-{任务名拼音}.png`。历史已绑定的例外名称保持，不能机械重命名旧资产。
- 人物头像使用 `ui-portrait-{姓名拼音}.png`；只有主角母亲保留 `ui-portrait-mom-linwanqing.png`（2026-11-23修正）。游戏WebP采用同样名称；其他用途先查对应现用命名。

源图版本、中文任务名与审阅状态保存在目录和清单；若源图库已有中文命名校验，保留原档并提供正式命名副本。交付名与未来游戏资源名同主干，扩展名必须符合实际格式。保留原图；先复制再按已约定尺寸缩放副本；没有尺寸要求时不自行缩放。WebP转换／放assets沿用现有分工，接入须按用户指令。命名完成不代表画面获认可或已接入游戏。
