extends RefCounted
## 战斗数值总表。
##
## 调平衡只改这里。设计目标（以「基本成型、无黑盐」的构筑为基准）：
##   杂兵  3~4 次挥锅 / 2~3 发调味弹   —— 足够看到受击反馈与冻结、翻炒这些机制
##   精英  8~10 次挥锅                  —— 需要绕后或闪避，不是站桩
##   Boss  需要打出过热/硬直窗口        —— 数值本身不该被硬啃穿
##
## 三条约束，改动时别破：
## 1. 玩家输出走「加法」不走「乘法」。倍率彼此相乘会指数膨胀（1.25 热锅 × 1.2 备餐
##    × 2.0 余温 × 黑盐），这是之前一刀秒怪的根本原因。
## 2. 倍率有上限（DAMAGE_MULT_CAP）。黑盐可以继续叠，但不该无限长。
## 3. 敌人血量只随「章节进度」抬，不随玩家等级抬——玩家变强要能被感觉到。

# ---------------------------------------------------------------- 玩家输出
const HERO_MOVE_SPEED := 6.9
const HERO_DODGE_REFERENCE_SPEED := 6.2

const MELEE_BASE := 15.0          # 平底锅基础伤害（原 18）
const MELEE_LEVEL_BONUS := 2.0    # 每级辣椒加成（原 3）
const SHOT_BASE := 26.0           # 调味弹基础伤害（原 30）
const SHOT_LEVEL_BONUS := 7.0     # 每级魔法水果加成（原 10）
const PICK_BONUS := 0.5           # 每捡一份食材的临时加成（原 1.0）

const SWING_INTERVAL := 0.50      # 挥锅间隔（原 0.48）
const SHOT_INTERVAL := 0.62       # 调味弹间隔
## 挥锅与弹道之间的互锁。原版两条输入各算各的，同时按住就是两份满额输出；
## 加了这道锁后是「交替出手」，单个动作的手感不变，总 DPS 掉一半。
const SHARED_LOCK := 0.26

const DAMAGE_MULT_CAP := 2.0      # 伤害倍率上限（黑盐最多叠到 +100%）
const EMBER_MULT := 1.7           # 余温强化弹（原 2.0）

# ---------------------------------------------------------------- 敌人血量
const TUTORIAL_TOAST_HP := 48.0   # 雪原开场教学：面包怪（原 28）
const TUTORIAL_LOADER_HP := 66.0  # 雪原开场教学：搬运机（原 42）

const STORY_HP := 64.0            # 路线遭遇战杂兵（原 52）
const STORY_KEY_HP := 84.0        # 开箱伏击的喷孢蘑菇（原 68）

const WILD_HP_BASE := 52.0        # 野外杂兵起始血量（原 40）
const WILD_HP_TIME_GAIN := 78.0   # 随时间增长的血量（原 62）
const ELITE_HP_MULT := 2.4        # 精英厨师倍率（原 3.4，与新版基础血量配合后 TTK 接近原值）

const FURNACE_HP := 680.0         # 暴食烤炉（原 720，玩家输出下降后回调一点，保持战斗长度）
const CH02_TRASH_HP := 78.0       # 火山杂兵（原 60）
const CH02_BOSS_HP := 380.0       # 千席宴炉（原 320）


## 野外杂兵血量：按本局时间推进从 BASE 长到 BASE + GAIN。
static func wilderness_hp(elapsed_ratio: float) -> float:
	return WILD_HP_BASE + clampf(elapsed_ratio, 0.0, 1.0) * WILD_HP_TIME_GAIN


## 一次挥锅的期望伤害（不含备餐、余温这类主动增益）。
static func melee_hit(modifier: float, heat_scale: float) -> float:
	return MELEE_BASE * clampf(modifier, 1.0, DAMAGE_MULT_CAP) * heat_scale


## 一发调味弹的期望伤害。
static func shot_hit(modifier: float, heat_scale: float) -> float:
	return SHOT_BASE * clampf(modifier, 1.0, DAMAGE_MULT_CAP) * heat_scale
