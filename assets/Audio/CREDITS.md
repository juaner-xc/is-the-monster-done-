# 音频来源与授权说明（CREDITS）

整理时间：2026-12-20。依据：仓库内文件的 ID3 标签、`git log` 引入记录与代码引用扫描。
**本文件只记录“仓库里能查到的事实”，不是授权凭证。** 没有找到授权文件的条目一律标为「来源不明」，不得默认当作可商用素材。

> 结论先行：目前 `assets/Audio/` 里**没有任何一份随文件附带的授权书或作者许可记录**（仓库内其它 LICENSE 仅覆盖 `assets/town_props/piano/`、`tools/chapter3_authoring/kenney/` 与 `addons/`）。
> 三首 MP3 从 ID3 标签可识别为商业作品的原声/歌曲。**用户于 2026-12-20 确认：本项目为非商用项目，这三首在非商用范围内保留使用**；若日后转为商用或公开发行，仍需取得授权或替换。

## 一、音乐（MP3 / OGG）

| 文件 | 读取到的标签 / 时长 | 用途（代码引用） | 引入提交 | 授权状态 |
|---|---|---|---|---|
| `chapter2_central_square.mp3` | TALB《火山的女儿》原声集；TIT2 嘈杂的中央广场 | **第二章常驻配乐**，`scripts/chapter2/volcano_cave.gd::_start_chapter_bgm()`，走 BGM 总线，淡入到 -14dB | `e5ec61d` 2026-11-30（junnar-xc） | 商业作品原声，仓库无授权文件；用户 2026-12-20 确认**非商用使用**。若转商用/公开发行须取得授权或替换 |
| `chapter3_gufeng_yinyou.mp3` | TPE1 鸣潮先约电台/jkinss；TALB 幻昼狂想；TIT2 故风吟游之地 | 第三章终宴大厅配乐，`scenes/final_banquet_hall.tscn` | `2c390f4` 2026-12-07（Chunting Wang） | 商业作品相关曲目，无授权文件；用户 2026-12-20 确认**非商用使用**。若转商用/公开发行须取得授权或替换 |
| `chapter3_haru_no_haruka.mp3` | TPE1 sasakure.UK/DAZBEE；TIT2 はるのはるか (feat. ダズビー) | 第三章上菜音乐，`scripts/final_banquet_hall.gd::COURSE_MUSIC_FILES` | `e5ec61d` 2026-11-30（junnar-xc） | 商业发行歌曲，无授权文件；用户 2026-12-20 确认**非商用使用**。若转商用/公开发行须取得授权或替换 |
| `chapter1_snowstorm.mp3` | 无 ID3v2 标签 | 第一章（`scenes/main.tscn`） | `2c390f4` 2026-12-07（Chunting Wang） | ❓ 来源不明，待补来源或替换 |
| `music_loop.mp3` | 无 ID3v2 标签，7:08 | **当前无任何代码/场景引用**（方案 B 曾考虑作探索底乐，未采用） | `abe50de` 2026-11-04（初始导入） | ❓ 来源不明，建议删除或确认来源后再用 |
| `bard_dance.ogg` | 无 ID3 标签 | 海岸吟游诗人场景，`scenes/npcs/winds_of_the_coast.tscn` | `69465eb` 2026-11-24（junnar-xc） | ❓ 来源不明，待补 |

## 二、第二章音效（全部运行时合成，无外部素材）

第二章的 25 条音效全部由 `scripts/chapter2/ch02_audio.gd` 用 `AudioStreamWAV` 在运行时合成，**不读取 `assets/Audio/` 下的任何文件**，因此不涉及外部素材授权：

- 既有 19 条：`bell` `bell_cart` `clank` `lid_knock` `plate_clink` `pipe_suck` `valve_turn` `cart_roll` `slime_hit` `slime_die` `player_hurt` `step` `boss_roar` `amb_lava` `pot_bubble` `cook_fail` `ice_crack` `lift_motor` `paper_take`
- 本轮新增 1 条：`radio_hum`（生活区料理机械脚边收音机的电流底噪，循环配方，接在 `ch02_workshop_hub._build_machine_parts()`）
- 战斗料理 5 条：`dish_swing` `dish_sizzle` `dish_thud` `dish_shot` `dish_sip`

配方、时长、电平由 `tools/check_ch02_audio.gd` 自检（25 条无削顶、峰值 ≥3000、循环标签正确）；`tools/export_ch02_audio_preview.gd` 可导出到 `output/ch02_audio_preview/index.html` 供人耳试听。

> 注：`ch02_audio.gd` 早期文档里写“14 条 / 16 条 / 19 条”，是分批落地时的计数；当前以 `IDS` 常量的 25 条为准。

## 三、其它音效文件（WAV / OGG）

| 文件 | 用途（代码引用） | 引入提交 | 授权状态 |
|---|---|---|---|
| `sfx-door-open.wav` | `scripts/ui_sfx.gd::DOOR_OPEN` | `a5815ef` 2026-11-30 | ❓ 来源不明 |
| `sfx-enemy-hit.wav` | `scripts/ui_sfx.gd::ENEMY_HIT` | `a5815ef` | ❓ 来源不明 |
| `sfx-footstep.wav` | `scripts/ui_sfx.gd::FOOTSTEP` | `a5815ef` | ❓ 来源不明 |
| `sfx-levelup.wav` | `scripts/ui_sfx.gd::LEVEL_UP` | `a5815ef` | ❓ 来源不明 |
| `sfx-pickup.wav` | `scripts/ui_sfx.gd::PICKUP` | `a5815ef` | ❓ 来源不明 |
| `sfx-pot-hover.wav` | `scripts/ui_sfx.gd::POT_HOVER` | `a5815ef` | ❓ 来源不明 |
| `sfx-scroll.ogg` | `scripts/ui_sfx.gd::SCROLL` | `a5815ef` | ❓ 来源不明 |
| `sfx-switch.ogg` | `scripts/ui_sfx.gd::SWITCH` | `a5815ef` | ❓ 来源不明 |
| `sfx_fire_hit.wav` | `scripts/combat_sfx.gd::FIRE_HIT` | `a5815ef` | ❓ 来源不明 |
| `sfx-ice-impact.wav` | `scripts/combat_sfx.gd::ICE_SHATTER` | `a5815ef` | ❓ 来源不明 |
| `sfxbrew-page-turn.wav` | `scripts/ui_sfx.gd::PAGE_TURN` | `a5815ef` | ❓ 来源不明 |
| `sfxbrew-typing.wav` | `scripts/ui_sfx.gd::TYPING` | `a5815ef` | ❓ 来源不明 |
| `sfxbrew-whoosh.wav` | `scripts/ui_sfx.gd::PAN_SWING` | `a5815ef` | ❓ 来源不明 |
| `sfxbrew-stream.wav` | `scripts/lake_ambience.gd::STREAM` | `a5815ef` | ❓ 来源不明 |
| `ui_click.wav` | `scripts/front_end.gd::CLICK_SOUND` | `a5815ef` | ❓ 来源不明 |
| `town_piano_g4.wav` | `scripts/town_piano.gd::PIANO_SAMPLE` | `69465eb` 2026-11-24 | ❓ 来源不明（`assets/town_props/piano/LICENSE.txt` 是模型/道具许可，不等于该录音的许可） |
| `town_applause.wav` | `scripts/town_stage_audience.gd::APPLAUSE` | `e5ec61d` 2026-11-30 | ❓ 来源不明 |
| `bookroom_theme.wav` | `scenes/front_end.tscn` 标题主题 | `e5ec61d` 2026-11-30 | ❓ 来源不明 |
| `furnace_please_stay.wav` | `scripts/furnace_rage_form.gd` 烤炉台词 | `abe50de` 2026-11-04 | ❓ 来源不明（若为语音合成，请注明工具与商用条款） |

### 未被任何代码/场景引用的文件（可删除或确认后再用）

| 文件 | 说明 | 引入提交 |
|---|---|---|
| `music_loop.mp3` | 7:08，无 ID3，无引用 | `abe50de` |
| `sfx-ice-impact.ogg` | 与 `sfx-ice-impact.wav` 同名不同容器，代码只用 `.wav` | `a5815ef` |
| `sfx_ice_shatter.wav` | 无引用（战斗冰碎用的是 `sfx-ice-impact.wav`） | `a5815ef` |

## 四、待人工处理

1. **授权补齐**：给上表每个「❓ 来源不明」条目补充 作者 / 来源 URL / 许可类型 / 是否需署名；拿不到来源的按「不可发行」处理。
2. ~~**三首商业曲目**~~ → 用户 2026-12-20 确认本项目不商用，三首保留使用；仅当转为商用/公开发行时再购买授权或替换为 CC0 / 已授权曲目（替换后同步改 `.import` 与引用路径）。
3. **未引用文件清理**：确认 `music_loop.mp3`、`sfx-ice-impact.ogg`、`sfx_ice_shatter.wav` 是否删除。
4. **第二章配乐兜底**：当前代码直接加载该 mp3，未做开关；若未来需要无音乐版本，可在 `_start_chapter_bgm()` 加开关或替换为合成底噪。

## 五、维护约定

- 新增任何 `assets/Audio/` 文件时，同时在第一节/第三节加一行并写明来源与许可。
- 只要来源字段是「❓」，就视为尚未清账，不能对外声称已获得授权。
