extends Node3D

const VisualFX = preload("res://scripts/final_boss_magic_fx.gd")
const Book = preload("res://scripts/book_ui.gd")
const DetailModels = preload("res://scripts/banquet_detail_models.gd")
const Story = preload("res://scripts/arcane_story_ui.gd")
const BANQUET_SERIF = preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
const BANQUET_HANDWRITING = preload("res://assets/ui/fonts/LXGWWenKaiScreen.ttf")
const MapView = preload("res://scripts/final_hall_map.gd")
const Wardrobe = preload("res://scripts/hero_wardrobe.gd")
const FrontEnd := "res://scenes/front_end.tscn"
const ANCESTOR_PHOTO = preload("res://assets/portraits/snow_hall_ancestor_photo.png")
const DEFENSE_VALVE := "anchor_west"
const NewStory = preload("res://scripts/final_banquet_story.gd")
const HallState = preload("res://scripts/hall_state_controller.gd")
var new_story = NewStory.new()
var hall_state := HallState.new()
var hall_environment: Environment
var resumed_after_battle := false
var detail_models = DetailModels.new()
var final_from_shutdown := false
var host_waiting_at_core := false
var life_supply_on := true
var core_stable := false
var extraction_on := true
var life_line: Node3D
var extraction_line: Node3D
var repair_left := 0.0
var repair_steps := 0
var evidence_step := 0
var cinematic_active := false
var birth_cg_layer: CanvasLayer
var birth_cg_root: ColorRect
var birth_cg_video: VideoStreamPlayer
var birth_cg_done: Callable
var birth_cg_finishing := false
var birth_cg_playing := false
var birth_cg_saved_music := -18.0
var cinematic_camera: Camera3D
var cinematic_tween: Tween
var cinematic_label: Label
var cinematic_done: Callable
var cinematic_saved_mode := Node.PROCESS_MODE_INHERIT
var opening_seen := false
var story_stage := 0
var story_supports: Array = []
var story_support_clock := 0.0
var story_subtitle: Label
var subtitle_time := 0.0
var story_memory_box: Node3D
var reality_rift: Node3D
var story_energy: Node3D
var story_page: MeshInstance3D
var story_fade: ColorRect
var reserved_chair: Node3D
var intro_motion: Tween
var intro_animation_mode := Node.PROCESS_MODE_INHERIT
var intro_walking := false
const INTRO_STOP := Vector3(4.35,0.14,-8.5)
const BOSS_TALK_RADIUS := 6.1
var story_flash: TextureRect
var flash_left := 0.0
var story_final_line := false
var final_resolved := false
var menu_delivered := false
var ending_presentation: CanvasLayer
const RESELECT_CHECKPOINT := "ch03.reselect_checkpoint"
var ending_player_mode := Node.PROCESS_MODE_INHERIT
var pending_ending := "upright"
var battle_served := 0
const CouncilArena = preload("res://scripts/final_hall_arena.gd")
const FOYER_VALVE := Vector3(-8.2, 0, -20.0)
const DEFENSE_MAGIC_REQUIRED := 5
const REPAIR_MAGIC_REQUIRED := 4
const MOXI_SHIELD := preload("res://addons/nojoule-energy-shield/shield_sphere.tscn")
const BOSS_FLOORS := [225.0, 100.0, 30.0]
## 白纸反转里要「认」的第二章事实：顺序即优先级，最多取 REVERSAL_MAX 条。
## 哪个事实算数由 Ch02State.reversal() 决定，这里只管顺序和文案。
const REVERSAL_NOTES := [
	["ch02.fuel_delivered", "你答应陶陶把应急燃料接上，接上了。"],
	["ch02.helped_after", "主炉停下之后，你选择了留下。"],
	["ch02.valve_shift", "千席宴炉的热，是你亲手切的。"],
	["ch02.side_warehouse_record", "旧仓那份退货底单，也是你翻出来的。"],
	["ch02.return_line_verified", "你还让那辆车，沿着旧线又走了一趟。"],
	["player_has_golden_fragment", "那张黄金食谱残页，是你一路寻来的。"],
	["ch02.side_warehouse_gold_page", "旧仓货架上那页金边配方，也是。"],
]
const REVERSAL_MAX := 3
## 背包空着时，从后厨常备里随手拿的两样东西。
const PANTRY := {"bread": "焦面包边", "water": "雪水"}
const SEAT_X := 2.65
const GUEST_SEAT := Vector3(SEAT_X, 0, -9)
const SEAT_TOP := 0.57
const TABLE_TOP := 1.10
const COURSES := [
	["窗外那碗豆汤", "上桌已凉。", "十四岁", "ab653a", """娘在考场外等了我三个时辰。

豆汤热了三次，第三次端进去时，考官摸了摸碗沿，便让我退下。

出来以后，娘问我，他们觉得好不好喝？

我说，还不错，就是剩了半碗。

她接过汤，掀开盖子。碗里的豆子一颗都没少。

她什么也没说。

回家后，她往汤里添了一把豆子，又盛出两碗。

娘说，正好，她也饿了。"""],
	["灶底米粥", "有焦味。", "十五岁", "c99151", """娘病得厉害的那晚，家里的煤烧完了。

我去公炉借火，守炉的阿姨认得我，却不敢开门。她说，炉簿上少一块煤，她家五口人就要少领一冬的煤。

后来有人给了我几块炭。

等我端着粥回到床边，娘已经不用喝了。

粥煮得有些糊。我从中间舀了一勺，那里最稠。

娘从前总把这一勺留给我。

那天，我第一次希望自己能够成为一名真正的魔法师。

至少下一次，不必再向别人借火。"""],
	["芝士就是力量！", "色泽不匀。", "十六岁", "e7c773", """师傅搬面粉时闪了腰，还想替我把第二袋也搬上案。

我做了一块芝士面包，揉面时注入魔力，心里只想着一件事：

愿我吃下它，就能替师傅搬起那袋面粉。

吃完以后，我竟真的搬起来了。

我高兴地跑去搬另一袋，却怎么也挪不动。

师傅笑着问我：

「你刚才想搬的，不就是这一袋吗？」

那一夜，我重新翻阅了所有学过的魔法书。

书上教我如何控制火焰、如何储存魔力，却没有一本告诉我，愿望本身也可以成为魔法的一部分。

我把这个发现写在了手记的第一页。"""],
	["大人不记小蛋糕", "蛋糕开裂。", "十七岁", "c47944", """昨夜，值夜人在我考砸的蛋糕上插了一根蜡烛。

他记得我的生辰，说娘从前总在这天给他送粥。

第二天，我做了两块一模一样的蛋糕。

第一块没有加入任何愿望。

第二块，我希望吃下它的人，能够重新点亮昨天的蜡烛。

他吃完第二块，桌上的蜡烛忽然亮了。

老人以为我记错了日子。

我说，没有。

今天是您的生日。

他坐了很久，直到蜡烛烧完。

后来我才知道，他已经二十多年没有过生日了。"""],
	["一面脆，一面软", "火候不一。", "十八岁", "e6caa3", """姨母问我喜欢吃脆一些的饼，还是软一些的。

我说都喜欢。

她便把饼做成了一面脆、一面软。

那晚，我尝试复现同样的料理，却始终无法让魔法同时满足两个愿望。

直到姨母告诉我，她还喜欢吃软的。

原来那张饼，并不需要两面都合我的口味。

我们一人掰了一半。

后来，我在手记里补了一句话：

一道料理不必满足所有人的愿望。能够让两个人各自得到一点，或许已经足够。"""],
	["灶灰里的紫薯", "余温失常。", "十九岁", "b94a35", """娘从前喜欢把紫薯埋进灶灰。

夜里我回来得晚，只要伸手摸到温热的紫薯，就知道她那天还惦记着我。

今天，有个学徒替别人顶夜班。

我给他留了一颗紫薯，在里面注入魔力。

愿它等他回来，依然温热。

学徒第二天才回来。灶灰已经凉透，紫薯却还冒着热气。

他吃了一半，又将另一半放了回去。

「留给下一班吧。」

我没有阻止他。

直到第三天，我才发现，剩下的半颗紫薯竟然还在发热。

我第一次意识到：

魔法能够实现愿望，却未必知道愿望什么时候已经结束。"""],
	["半只烤苹果", "份量不足。", "二十岁", "ac773e", """我教那个送菜的小姑娘做了一块魔法面包。

她想替父亲搬一袋面粉，就像四年前的我一样。

她成功了。

我们坐在工坊后门，一人吃半只烤苹果。

巡炉官来的时候，她嘴里还有一口苹果没咽下去。

他们停掉了她父亲一整个冬天的煤。

我问，不过是一袋面粉，为什么要罚这么重？

他们说：

「罚的不是她搬了面粉。」

「罚的是她以为自己也有资格学习魔法。」

我回去翻出了母亲去世那年的借火记录。

上面写着四个字：

手续不全。

我把那张纸看了很久。

原来那天娘没有等到的，不是一块煤。

是一个人的许可。"""],
	["无盐清汤", "过咸。", "二十一岁", "e5aa55", """我做了一锅没有放盐的汤。

考官依然写下了两个字：过咸。

我站在原地，问他要不要再尝一口。

他说，下一个。

我又问了一遍。

他终于抬起头。

「一个见习厨师，有什么资格质疑评语？」

走出考场时，那个送菜的小姑娘正在门外等我。

她的父亲没能熬过冬天。

她告诉我这件事的时候，手里还攥着去年做面包的配方。

她问，自己是不是不该学魔法。

我不知道该怎么回答。

她不过是想替父亲搬一袋面粉。

那天晚上，我第一次没有修改自己的食谱。

我知道，做错的并不是我们。"""],
	["金页酥", "食谱来历不明。", "二十二岁", "643a30", """考官给了我一张金色的纸。

他说，我很有天赋，只是站错了地方。

只要写下那些私自学习魔法的人，来年便可以成为真正的皇家厨师。

我甚至已经想好了，等有了自己的炉子，就再也不用向人借火。

但那天夜里，我梦见了娘。

她坐在一堆湿冷的灶灰旁，问我：

「别人家的火，也能点起来了吗？」

我醒来以后，坐在床边发了很久的呆。

第二天，我交上了那张纸。

上面只有一个名字。

我的名字。

考官将纸揉成一团。

他说，我这辈子都别想成为一个受人尊敬的魔法师。

我说，好。"""],
	["裂口碗里的豆汤", "连碗销毁。", "二十三岁", "9f5882", """这些年来，我始终有一个疑问。

如果一道料理被丢弃，其中的愿望又会去哪里？

我找出了十四岁时带回家的旧碗，重新做了一碗豆汤，并在碗底留下了一道能够追踪的魔法印记。

我循着它，来到王都的废弃物堆放处。

那里的残余魔力异常浓厚。

无数被丢弃的愿望聚集在一起，竟在空间之中撕开了一道裂隙。

我走了进去。

裂隙另一端，有雪山，有废弃的炉灶，还有用破旧餐盘搭成的屋子。

一台送餐机械在空荡荡的街道上摇铃。

一个孩子捧着我的豆汤，问我：

「这也是你们不要的东西吗？」

我点了点头。

她低头喝了一口。

「可是还很好喝啊。」

第二次来到这里时，我带了一袋豆种。"""],
	["雪地烤根菜", "切块大小不一。", "二十四岁", "b67b45", """我开始教雪原的居民使用魔法。

他们没有考场，没有榜单，也没有所谓的皇家资格。

一个十四岁的孩子嫌我的施法步骤太复杂，擅自省去了其中一步。

我正要纠正她，炉火却亮了。

她问我，是不是做错了？

我把手记递给她，请她替我划掉那一步。

那天晚上，大家围着新点燃的炉火，分吃大小不一的烤根菜。

春天的时候，墙根长出了豆苗。

我问他们还剩多少种子。

他们说，已经分给其他村庄了。

北边的每户人家，都有两粒。

我想，或许我应该早点来到这里。"""],
	["留灯蒜饼", "气味太重。", "二十五岁", "c98b49", """在异界，十四岁的孩子已经能够独自点燃一座炉子。

而在王都，一个四十岁的工匠还要为了领取一张用火许可，在议事厅外等上半个月。

我把手稿带回王都。

没有设置门槛，也没有收取费用。

他们封了我的工坊，没收书册，并宣布未经许可传授魔法的人将永远失去考核资格。

公告贴出来的时候，我站在人群里。

有人哭了。

有人求我不要再教了，说家里还有孩子要养。

我理解他们。

我也曾经站在一扇紧闭的炉门前，盼望里面的人能够通融一次。

可是为什么，我们连活下去都需要别人的通融？

那天夜里，曾经不敢借火给我的守炉阿姨给我送来一张蒜饼。

她说：

「我这把年纪，恐怕是学不会什么魔法了。」

「但我还认得自己的钥匙。」

她将公炉的钥匙放在桌上。

我忽然觉得，这个冬天也许不会像从前一样冷了。"""],
	["不拜炉火", "焦黑，不可食用。", "二十六岁", "a38c62", """我原本以为，只要成为一名足够优秀的魔法师，就能让他们听见我的声音。

后来我才明白。

他们从来没有怀疑过我的能力。

他们害怕的是，每一个人都可以拥有这样的能力。

我想起娘没有喝上的那碗粥，想起小姑娘父亲的煤票，想起考场外等了一年又一年的人。

十四岁那年，我以为世界亏欠我一个机会。

二十六岁这一年，我才知道，世界亏欠了太多人。

那天，各街的居民在我的屋子里坐了一整夜。

有人问，倘若旧议会倒下，谁来掌管新的炉火？

有人看向我。

我将手中的钥匙放在桌上。

「如果到最后，大家还是要向我借火，那我们做的这些，又有什么意义？」

窗外渐渐亮了。

我们终于决定，不再向那张榜乞求一个名字。

也不再等待谁批准我们成为自己想成为的人。"""],
	["无名之宴", "异端，封存。", "二十八岁", "e9b65e", """这道料理没有留下配方。

没有人知道它用了什么食材，也没有人能够说清它最后的形状。

那一天，他将十四年来积攒的魔力缓缓汇入盘中。

里面有母亲没有喝完的粥，有姨母冬天的煤票，有师傅肩上的面粉，有异界春天长出的第一株豆苗。

也有他这些年来始终没有说出口的愤怒。

他曾经那么想得到一声认可。

后来，他只希望这世上再没有人，需要像他一样等待十四年。

魔力在餐盘上缓缓凝结。

它没有形成寻常料理的模样，而是一团微弱的、不断跳动的金色光芒。

他试着伸出手。

那团光靠了过来。

它第一次回应了他。

他意识到，自己创造的已经不再是一道寻常的料理。

他脱下外套，将它轻轻围在那团光的旁边。

在料理手记的最后一页，他写下一个愿望：

愿你一直温暖。愿你不因任何人的评判，而失去存在的意义。

他给这团魔力取了一个名字。

末席。

这是他参加过的最后一场考核，也是他为自己准备的最后一道菜。

考官看见末席时，连连后退。

他们判定这是一种不应存在的魔法。

封存令被宣读，餐盘与外套被一同带走。

临别前，他只来得及在盘底留下一张纸。

「末席，等我回来。」"""],
]
enum Phase { ARRIVAL, INVESTIGATE, OFFER, DEFENSE, SHUTDOWN, REBUILD, AFTERMATH, REVEAL, FINALE, FAREWELL, ENDED }

var council_arena: Node3D
var player: CharacterBody3D
var camera: Camera3D
var overview: Camera3D
var boss: CharacterBody3D
var ui: Control
var panel: ColorRect
var panel_center: CenterContainer
var panel_card: PanelContainer
var panel_rule: HSeparator
var panel_content: VBoxContainer
var modal_skin: StyleBox
var speech_skin: StyleBox
var speech_anchor: Node3D
var speech_height := 0.0
var panel_title: Label
var panel_body: Label
var panel_scroll: ScrollContainer
var panel_photo: TextureRect
var panel_reading := false
var banquet_title_font: FontVariation
var actions: VBoxContainer
var heat_slider: HSlider
var status: Label
var objective_hud: Control
var player_status_frame: PanelContainer
var player_status_stack: VBoxContainer
var player_health_bar: ProgressBar
var player_health_label: Label
var journal: PanelContainer
var combat_hud: PanelContainer
var boss_health_bar: ProgressBar
var core_pressure_bar: ProgressBar
var defense_cue: Label
var magic_guide: Node3D
var guide_target: Node3D
var guide_time := 0.0
var chair_invited := false
var host_revealed := false
var archive_cart: Node3D
var rail_pointer: MeshInstance3D
var book_glow: OmniLight3D
var book_glow_time := 0.0
var hint: Label
var notice: Label
var minimap: Control
var large_map: Control
var points: Dictionary = {}
var nearest: Node3D
var core_light: OmniLight3D
var saved_player_mode := Node.PROCESS_MODE_PAUSABLE
var travel_menu = preload("res://scripts/travel_kitchen.gd").new()
var clock := 0.0
var notice_time := 0.0
var map_open := false
var design_view := false
var phase := Phase.ARRIVAL
var selected_ending := ""
var pressure := 0.0
var pressure_stage := 0
var attack_timer := 0.0
var interruption := 0.0
var vent_ready := false
var final_gambit := false
var steam: MeshInstance3D
var steam_burst: GPUParticles3D
var steam_side := 1
var bowl: MeshInstance3D
var dish_covers: Array[MeshInstance3D] = []
var course_settings: Array[Node3D] = []
var banquet_chairs: Array[Node3D] = []
var guest_chair: Node3D
var occupied_chair := -1
var chair_scrape: AudioStreamPlayer3D
var plate_clink: AudioStreamPlayer3D
@onready var hall_music: AudioStreamPlayer = $HallMusic
var hall_music_tween: Tween
# 末席战斗专属 BGM（Evan Call - Dragon Smasher）：进入战斗时接管大厅音乐，结束/倒下后让位回去
const BOSS_MUSIC_FILES := ["res://assets/Audio/chapter3_boss_dragon_smasher.mp3", "res://assets/Audio/chapter3_boss_dragon_smasher.ogg"]
const BOSS_MUSIC_DB := -6.0
var boss_music: AudioStreamPlayer
var boss_music_tween: Tween
var boss_music_active := false
var archive_lamp: OmniLight3D
var challenge_dish: MeshInstance3D
var chair_motion: Tween
var seated := false
var seat_visual_height := 0.85
var standing_camera_distance := 7.5
var seat_anim_mode := Node.PROCESS_MODE_INHERIT
var course_index := 0
var course_reveal_active := false
var course_lighting_count := 0
var tasted_courses: Dictionary = {}
var favorite_course := -1
var rejected_courses := 0
var shutdown_turns := 0
var rebuild_step := 0
var midfight_refusals := 0
const LaterActs = preload("res://scripts/final_banquet_acts23.gd")
var later_acts: Node3D
var boss_challenge := false
const Act1Cuisine = preload("res://scripts/final_act1_cuisine.gd")
var act1: Node3D
var act1_impact := 0.0
var copied_buff := ""
var copied_dishes: Array[String] = []
## 终宴战斗期间消耗的料理只从「战场备菜」里扣：每次开战/重新挑战都从永久背包重新铺满，
## 战斗中的开火、铺糖浆等不再写回 RunState.cooking_inventory，避免重试后料理被吃空。
var battle_dishes: Dictionary = {}
var overwhelmed_by_moxi := false
var battle_magic := 0
var moxi_shield: Node3D
var temptation_left := 0.0
var proof_matched := false
var gift_item: Node3D
var stove_glow: OmniLight3D
var hall_lights: Array[Light3D] = []
var light_levels: Array[float] = []
var seat_lights: Array[Label3D] = []
var seat_flames: Array[MeshInstance3D] = []
var press_handle: MeshInstance3D
var lamp_blackout := false
var lighting_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if CinematicFlow.hold.visible:
		CinematicFlow.dissolve_hold(CinematicFlow.hold_dissolve)
	_ensure_inputs()
	boss = get_node_or_null("FinalBoss")
	if boss == null:
		boss = preload("res://scenes/final_boss.tscn").instantiate()
		boss.name = "FinalBoss"
		boss.position = Vector3(0, 0.1, -20)
		add_child(boss)
	boss.defense_hit.connect(_on_boss_hit)
	for ring in boss.floor_rings:
		ring.hide()
	for node in get_tree().get_nodes_in_group("final_hall_points"):
		if is_ancestor_of(node):
			points[node.get_meta("interaction_id")] = node
	_extend_council_hall()
	_build_lighting()
	for node in points.values():
		node.hide()
	_add_point("door", "归途之门", Vector3(0, 0, -38) + CouncilArena.CORE_SHIFT)
	_add_point("cart", "旧传菜车", Vector3(-6.0, 0, 13))
	_add_point("rail", "传菜轨分岔杆", Vector3(-6, 0, -4))
	_add_point("last_seat", "坐下，与末席同席", GUEST_SEAT + Vector3(0.5, 0, 0))
	_add_point("guest_seat", "坐下", GUEST_SEAT + Vector3(0.5, 0, 0))
	_add_point("challenge_plate", "给末席上菜", CouncilArena.SERVING)
	_add_point("truth_lamp", "在保温灯下照白纸", Vector3(-4.5, 0, -13.0))
	points.records.position = Vector3(-8.2, 0, 13)
	points.anchor_west.position = FOYER_VALVE
	points.anchor_east.position = Vector3(15,0,-42)
	points.anchor_north.position = Vector3(0,0,-49)
	var titles := {
		"final_boss": "长桌主人", "pages": "拓印台",
		"records": "卸货台 · 货运底单", "book": "灯下的后半页", "core": "关闭主核心 · 换取后半页",
		"anchor_west": "西侧泄压阀", "anchor_east": "东侧回流阀", "anchor_north": "北端主阀锁扣"
	}
	for id in titles:
		points[id].set_meta("title", titles[id])
	_build_props()
	new_story.setup(self)
	_build_cinematic_props()
	for lamp in find_children("*", "Light3D", true, false):
		if lamp != core_light and lamp != archive_lamp and lamp != stove_glow and not reality_rift.is_ancestor_of(lamp):
			hall_lights.append(lamp)
			light_levels.append(lamp.light_energy)
	hall_state.name = "HallStateController"
	add_child(hall_state)
	hall_state.setup(self, hall_environment)
	player = CharacterBody3D.new()
	player.name = "HallPlayer"
	player.set_script(preload("res://scripts/final_hall_player.gd"))
	add_child(player)
	player.set_meta("final_hall", self)
	player.position = Vector3(0, 0.1, 39)
	camera = preload("res://scripts/third_person_camera.gd").new()
	add_child(camera)
	camera.current = true
	camera.distance = 7.5
	camera.pitch = -0.27
	player.camera = camera
	player.died.connect(_respawn)
	DeathRespawn.bind(self, player, player.global_position, "终宴大厅入口")
	overview = Camera3D.new()
	overview.projection = Camera3D.PROJECTION_ORTHOGONAL
	overview.size = 134
	add_child(overview)
	overview.position = Vector3(0, 95, 0)
	overview.rotation_degrees = Vector3(-90, 0, 0)
	_build_ui()
	var magic_hud = preload("res://scripts/magic_journey_hud.gd").new()
	magic_hud.setup(self, Vector2(26, 24), Color("cba77b"), _can_show_magic_choice,
			func() -> bool: return _show_player_status(), 3)
	_build_player_status(magic_hud.meter)
	magic_hud._refresh()
	add_child(travel_menu)
	travel_menu.setup(self, 3)
	objective_hud = preload("res://scripts/ch03_objective_hud.gd").new()
	objective_hud.hall = self
	ui.add_child(objective_hud)
	player_status_frame.resized.connect(_layout_player_objective)
	_layout_player_objective.call_deferred()
	var sample := preload("res://scripts/syrup_sample.gd").new()
	sample.name = "BanquetSyrupJar"
	sample.position = Vector3(3.5, 0.08, 37.0)
	add_child(sample)
	sample.setup(player, "_banquet_syrup_sample", "门边的备用糖罐里还留着三份机关糖浆。", show_notice,
		func() -> bool: return not seated and not panel.visible and not map_open and not design_view and travel_menu.page.is_empty())
	_set_phase(Phase.ARRIVAL)
	if AudioServer.get_bus_index("BGM") >= 0:
		hall_music.bus = "BGM"
	elif AudioServer.get_bus_index("Music") >= 0:
		hall_music.bus = "Music"
	var hall_track := hall_music.stream as AudioStreamOggVorbis
	if hall_track != null:
		hall_track.loop = false
	hall_music.play()
	_fade_hall_music(-18.0, 1.8)
	if Ch02State.has("ch03.resume_after_battle"):
		Ch02State.set_flag("ch03.resume_after_battle", false)
		resumed_after_battle = true
		final_from_shutdown = Ch02State.has("ch03.accepted_transaction")
		life_supply_on = bool(Ch02State.get_flag("ch03.life_supply_on",true))
		core_stable = bool(Ch02State.get_flag("ch03.core_stable",true))
		extraction_on = false
		_restore_aftermath()
		player.position = Vector3(-6.4, 0.15, 13)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not resumed_after_battle:
		var checkpoint: Variant = Ch02State.get_flag(RESELECT_CHECKPOINT, {})
		if checkpoint is Dictionary and not checkpoint.is_empty():
			_resume_final_choice.call_deferred(checkpoint)
		else:
			_opening_cinematic.call_deferred()

func _extend_council_hall() -> void:
	var architecture := $Architecture
	var imported := architecture.get_node("BlenderArchitecture")
	for group in ["Floor_Core", "Walls_Core", "Core_Machinery"]:
		var section := imported.find_child(group, true, false) as Node3D
		section.position += CouncilArena.CORE_SHIFT
	for shape in architecture.get_node("MapCollision").get_children():
		if shape is CollisionShape3D and shape.position.z < CouncilArena.SOUTH - 0.65:
			shape.position += CouncilArena.CORE_SHIFT
	for node in [architecture.get_node("MainCore"), architecture.get_node("MainRift"), points.core]:
		node.position += CouncilArena.CORE_SHIFT
	council_arena = CouncilArena.new()
	architecture.add_child(council_arena)


func _add_point(id: String, title_: String, where: Vector3, marker := true) -> void:
	var point := Node3D.new()
	point.position = where
	point.set_meta("interaction_id", id)
	point.set_meta("title", title_)
	add_child(point)
	points[id] = point
	if not marker:
		point.set_meta("banquet_point", true)
		return
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.49
	mesh.outer_radius = 0.54
	ring.name = "InteractionRing"
	ring.mesh = mesh
	ring.position.y = 0.09
	point.add_child(ring)
	var label := Label3D.new()
	label.name = "Caption"
	label.text = title_
	label.position.y = 1.3
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 34
	label.modulate = Color("ffe2a3")
	point.add_child(label)

func _set_phase(next: Phase) -> void:
	if next != Phase.DEFENSE:
		_stop_later_acts()
	if next != Phase.DEFENSE or pressure_stage != 0 or vent_ready:
		_stop_act1()
	var combat_changed := (phase == Phase.DEFENSE) != (next == Phase.DEFENSE)
	if phase != next:
		guide_target = null
		guide_time = 0.0
		notice_time = 0.0
		notice.hide()
	phase = next
	_sync_hall_stage()
	if combat_changed:
		_dim_lights(rejected_courses)
	if phase == Phase.ENDED:
		_fade_hall_music(-60.0, 2.0)
	var defending := phase == Phase.DEFENSE
	if combat_changed and not defending:
		stop_boss_music(1.6 if next == Phase.REVEAL else 0.6)
	if is_instance_valid(moxi_shield):
		moxi_shield.visible = defending and overwhelmed_by_moxi
	council_arena.set_battle_locked(defending)
	points.anchor_west.position = CouncilArena.VALVE if defending else FOYER_VALVE
	archive_lamp.visible = phase == Phase.AFTERMATH and evidence_step == 2
	for id in points:
		points[id].visible = false
	var available: Array = []
	match phase:
		Phase.ARRIVAL: available = ["final_boss"]
		Phase.INVESTIGATE: available = new_story.available()
		Phase.OFFER:
			available = ["core"]
			points.core.set_meta("title", "主核心 · 最后的交易")
			if not host_waiting_at_core:
				_move_host_to_core()
		Phase.DEFENSE:
			if not overwhelmed_by_moxi:
				if boss_challenge and not is_instance_valid(later_acts):
					available = ["challenge_plate"]
				elif pressure_stage == 0 and vent_ready:
					available = [DEFENSE_VALVE]
				elif pressure_stage == 1 and battle_served == 2:
					available = ["anchor_east"]
				elif pressure_stage == 2 and vent_ready:
					available = ["anchor_north"]
		Phase.SHUTDOWN, Phase.REBUILD: available = ["core"]
		Phase.AFTERMATH:
			available = ["door", ["memory_box", "rail", "truth_lamp"][mini(evidence_step, 2)]]
		Phase.REVEAL: available = ["final_boss"]
		Phase.FINALE: available = ["last_seat"]
		Phase.FAREWELL: available = []
	for id in available:
		if points.has(id):
			points[id].show()
	_show_chair_markers(phase == Phase.FINALE)
	_set_point_material("final_boss", Color("e0ad68"))
	if phase == Phase.OFFER:
		points.anchor_west.set_meta("title", "保住供热 · 扳动分流阀")
		_set_point_material("anchor_west", Color("78bbaa"))
	_refresh_valve_markers()
	_update_status()
	_sync_guidance(0.0)


func _sync_hall_stage() -> void:
	if story_stage >= 3:
		hall_state.set_stage(HallState.HallStage.FINAL_BANQUET, false)
	elif story_stage >= 1 or phase in [Phase.OFFER, Phase.SHUTDOWN, Phase.REBUILD]:
		hall_state.set_stage(HallState.HallStage.MAGIC_RESTORED, false)
	elif new_story.stage >= 2:
		hall_state.set_stage(HallState.HallStage.HISTORY_REVEALED, false)
	elif new_story.stage >= 1:
		hall_state.set_stage(HallState.HallStage.MEMORY_AWAKENED, false)

func _process(delta: float) -> void:
	if is_instance_valid(player_status_frame):
		player_status_frame.visible = _show_player_status()
		_refresh_player_health(player.health, player.max_health)
	if get_tree().paused:
		return
	clock += delta
	if phase == Phase.INVESTIGATE: new_story.tick()
	if phase == Phase.REBUILD and repair_left > 0.0:
		repair_left = maxf(0.0, repair_left - delta)
		if repair_left <= 0.0: _ending("opening")
		else: _update_status()
	if phase == Phase.ARRIVAL and (opening_seen or cinematic_active):
		boss.face_speaker(player, minf(1.0,delta*6.0))
	if subtitle_time > 0.0:
		subtitle_time -= delta
		if is_instance_valid(story_subtitle):
			story_subtitle.visible = subtitle_time > 0.0
	if cinematic_active:
		if flash_left > 0.0:
			flash_left -= delta
			_update_story_flash()
		if phase == Phase.DEFENSE and is_instance_valid(later_acts):
			later_acts.cinematic_visuals(delta)
		return
	var crystal = $Architecture/MainCore/Crystal
	crystal.rotation.y += delta * (0.25 + pressure * 0.012)
	crystal.position.y = 5.5 + sin(clock * 1.2) * 0.18
	if phase in [Phase.INVESTIGATE, Phase.OFFER]:
		core_light.light_energy = move_toward(core_light.light_energy, lerpf(0.34, 0.07, float(course_lighting_count) / 4.0), delta * 0.8)
	else:
		core_light.light_energy = 0.05 if lamp_blackout else 1.7 + pressure * 0.018
		if hall_state.current_stage == HallState.HallStage.ARRIVAL:
			core_light.light_energy *= 0.20
	if not map_open and not design_view:
		_follow_dialogue_speaker(delta)
		act1_impact = maxf(0.0, act1_impact - delta)
		var impact_offset := Vector3(sin(clock * 72.0), cos(clock * 59.0), 0.0) * act1_impact * 0.4
		camera.follow(player, delta * (0.25 if act1_impact > 0.12 else 1.0), impact_offset)
		if panel.visible and not panel_reading and (is_instance_valid(speech_anchor) or phase == Phase.DEFENSE):
			_position_speech()
	if notice_time > 0:
		notice_time -= delta
		notice.visible = notice_time > 0 and not panel.visible and not map_open and not design_view
	_sync_guidance(delta)
	if course_reveal_active:
		hint.hide()
		return
	if panel.visible or map_open or design_view:
		hint.hide()
		return
	if phase == Phase.DEFENSE:
		_tick_defense(delta)
	if seated:
		nearest = null
		var seated_action := "继续终宴" if phase == Phase.FINALE and occupied_chair == 0 else "查看餐盘"
		hint.text = "F  %s    Esc / 移动键  起身" % seated_action
		hint.show()
		return
	_refresh_nearest()
	hint.text = _nearby_prompt()
	hint.visible = not hint.text.is_empty()


func _refresh_nearest() -> void:
	nearest = null
	if phase in [Phase.ARRIVAL, Phase.INVESTIGATE, Phase.OFFER, Phase.REVEAL] and points.final_boss.visible:
		var to_host: Vector3 = player.global_position-boss.global_position
		if Vector2(to_host.x,to_host.z).length() <= BOSS_TALK_RADIUS:
			nearest = points.final_boss
			return
	var distance := 3.15
	for point in points.values():
		if not point.visible or point == points.final_boss:
			continue
		var offset: Vector3 = player.global_position - point.global_position
		var d := Vector2(offset.x, offset.z).length()
		if d < distance and (not point.has_meta("banquet_point") or d <= 1.15):
			distance = d
			nearest = point

func _physics_process(delta: float) -> void:
	if phase == Phase.DEFENSE and not cinematic_active and not get_tree().paused and not panel.visible and not map_open and not design_view and travel_menu.page == "":
		if not boss_challenge:
			boss.tick_valve_defense(delta)
		if is_instance_valid(later_acts) and pressure_stage >= 1:
			later_acts.tick(delta)
		if is_instance_valid(act1) and pressure_stage == 0 and not vent_ready:
			act1.tick(delta)


func _input(event: InputEvent) -> void:
	if is_instance_valid(birth_cg_layer):
		if event is InputEventKey:
			if event.pressed and not event.echo and event.physical_keycode == KEY_F and birth_cg_playing:
				_finish_last_seat_birth()
			get_viewport().set_input_as_handled()
		return
	if course_reveal_active:
		get_viewport().set_input_as_handled()
		return
	if DeathRespawn.active or is_instance_valid(ending_presentation): return
	if cinematic_active:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_F, KEY_ESCAPE]:
			_finish_cinematic()
			get_viewport().set_input_as_handled()
		return
	if travel_menu.page != "" or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key == KEY_ESCAPE and panel.visible and speech_anchor == course_settings[course_index].get_node("MenuTag"):
		_get_up_or_close()
	elif seated and not panel.visible and (key == KEY_ESCAPE or key in [KEY_W, KEY_A, KEY_S, KEY_D]):
		_leave_chair()
	elif key == KEY_F6 and not seated and not panel.visible and phase not in [Phase.DEFENSE, Phase.ENDED]:
		_toggle_design_view()
	elif key == KEY_ESCAPE and design_view:
		_toggle_design_view()
	elif panel.visible:
		if _adjust_heat_key(key):
			get_viewport().set_input_as_handled()
			return
		var buttons := actions.get_children().filter(func(child): return child is Button and not child is OptionButton)
		var shortcuts := buttons.filter(func(entry): return entry.text.begins_with("F  ") and not entry.disabled)
		var accept := shortcuts if not shortcuts.is_empty() else buttons
		if key == KEY_J and panel_title.text == "旅途手记":
			close_panel()
		elif key == KEY_F and accept.size() == 1 and not accept[0].disabled and not (get_viewport().gui_get_focus_owner() is LineEdit):
			accept[0].pressed.emit()
		else:
			return
	elif key == KEY_G and not seated and not map_open and not design_view:
		_request_guide()
	elif key == KEY_J and not map_open and not design_view and phase not in [Phase.ARRIVAL, Phase.DEFENSE, Phase.ENDED]:
		_show_journey_notes()
	elif key == KEY_M and not seated and phase != Phase.DEFENSE:
		toggle_map()
	elif key == KEY_F and not map_open and not design_view:
		if phase == Phase.DEFENSE and is_instance_valid(later_acts) and later_acts.try_bridge():
			get_viewport().set_input_as_handled()
			return
		var sample := get_node_or_null("BanquetSyrupJar")
		if sample != null and sample.try_collect():
			get_viewport().set_input_as_handled()
			return
		if seated:
			if phase == Phase.FINALE and occupied_chair == 0:
				_serve_or_taste()
			else:
				_view_course()
		else:
			_refresh_nearest()
			if nearest != null:
				interact(String(nearest.get_meta("interaction_id")))
	else:
		return
	get_viewport().set_input_as_handled()

func interact(id: String) -> void:
	if not points.has(id) or not points[id].visible: return
	var point: Node3D = points[id]
	if phase == Phase.INVESTIGATE:
		if point.has_meta("plate_index"):
			course_index = int(point.get_meta("plate_index"))
			_view_course()
		else: new_story.inspect(id)
		return
	if phase == Phase.AFTERMATH:
		if id == "door": _return_home()
		else: _inspect_final_evidence(id)
		return
	match id:
		"final_boss":
			if phase == Phase.REVEAL: _show_truth()
			else: _introduction()
		"core":
			match phase:
				Phase.OFFER: _offer()
				Phase.SHUTDOWN: _offer_shutdown()
				Phase.REBUILD: _rebuild_core()
		"challenge_plate": _serve_in_battle()
		"anchor_west", "anchor_east", "anchor_north": _use_defense_valve(id)
		"last_seat": _sit_down(_serve_or_taste)
		"door": _return_home()

func _dialogue(lines: Array, done: Callable, index := 0, fixed_view := false) -> void:
	var speaker: Node3D = boss
	var title_: String = lines[index][0]
	match title_:
		"奶蛙", "尝一口", "一页白纸":
			speaker = player
		"肯德齐 · 通话管":
			speaker = points.core
		"末席":
			if phase == Phase.FINALE and bowl.visible:
				speaker = bowl
	if fixed_view:
		# Preserve the player's camera while reading remote dialogue.
		show_panel(title_, lines[index][1])
	else:
		_show_speech(title_, lines[index][1], speaker)
	if index + 1 == lines.size():
		button("F  继续", done, true)
	else:
		button("F  继续", func(): _dialogue(lines, done, index + 1, fixed_view), true)

func _introduction() -> void:
	if not opening_seen or cinematic_active: return
	boss.face_speaker(player)
	host_revealed = true
	_dialogue([
		["末席","找了这么久，现在就要走了吗？"],
		["奶蛙","您知道黄金食谱在哪里吗？"],
		["末席","知道。不过，在谈论那个之前……让我看看你的脸。"],
		["末席","原来如此。这张脸，我不会认错的。"],
		["奶蛙","您认识我？"],
		["末席","初代魔法师。他也是你的祖先。"],
		["奶蛙","……我的祖先？"],
		["末席","看来，你还不知道。坐吧。既然他的后人来到了这里，有些事情，也该让你知道了。"]
	], func():
		_pull_guest_chair()
		close_panel()
		_set_phase(Phase.INVESTIGATE)
		_dim_lights(0))

func _pull_guest_chair() -> void:
	if chair_motion != null:
		chair_motion.kill()
	if absf(guest_chair.position.x - GUEST_SEAT.x - 0.36) > 0.06:
		chair_scrape.play()
	chair_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	chair_motion.tween_property(guest_chair, "position:x", GUEST_SEAT.x + 0.36, 0.48)


func _sit_down(next: Callable, index := 0) -> void:
	if not seated:
		var chair := banquet_chairs[index]
		var side := signf(chair.position.x)
		if index == 0:
			if chair_motion != null:
				chair_motion.kill()
			guest_chair.position.x = GUEST_SEAT.x
		occupied_chair = index
		seated = true
		chair.get_node("SeatCollision/Shape").set_deferred("disabled", true)
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		player.rotation.y = PI * 0.5 * side
		player.global_position = chair.global_position + Vector3(0, 0.05, 0)
		player.reset_physics_interpolation()
		seat_visual_height = player.visual_root.position.y
		var motion = player.hero_motion
		if motion != null:
			seat_anim_mode = motion.player.process_mode
			motion.player.process_mode = Node.PROCESS_MODE_ALWAYS
			motion.action = &""
			player.play_hero_action(&"BenchRest")
			motion.player.advance(0.08)
			motion.skeleton.force_update_all_bone_transforms()
			var hip: int = motion.skeleton.find_bone("Thigh.L")
			var hip_world: Vector3 = motion.skeleton.to_global(motion.skeleton.get_bone_global_pose(hip).origin)
			player.visual_root.position.y += clampf(SEAT_TOP + 0.10 - hip_world.y, -0.32, 0.32)
		standing_camera_distance = camera.distance
		camera.yaw = 0.49 if side > 0.0 else PI + 0.49
		camera.pitch = -0.37
		camera.distance = 5.5
		minimap.hide()
		player.pan_heat.set_display_visible(false)
		_show_chair_markers(false)
	next.call()


func _leave_chair() -> void:
	if not seated:
		return
	seated = false
	var motion = player.hero_motion
	if motion != null:
		motion.action = &""
		motion.update(0, player.move_speed, 0, false)
		motion.player.process_mode = seat_anim_mode
	player.visual_root.position.y = seat_visual_height
	var chair := banquet_chairs[occupied_chair]
	player.global_position = chair.global_position + Vector3(signf(chair.position.x) * 1.15, 0.05, 0)
	chair.get_node("SeatCollision/Shape").set_deferred("disabled", false)
	var was_guest := occupied_chair == 0
	occupied_chair = -1
	player.reset_physics_interpolation()
	player.set_physics_process(true)
	minimap.show()
	player.pan_heat.set_display_visible(true)
	camera.distance = standing_camera_distance
	_show_chair_markers(phase in [Phase.INVESTIGATE, Phase.FINALE])
	if was_guest:
		_pull_guest_chair()
	if panel.visible:
		close_panel()


func _show_chair_markers(visible_: bool) -> void:
	for id in ["guest_seat", "last_seat"]:
		points[id].get_node("InteractionRing").visible = visible_
		points[id].get_node("Caption").visible = visible_


func _lift_cover(index: int) -> void:
	var cover := dish_covers[index]
	if cover.has_meta("opened"):
		return
	cover.set_meta("opened", true)
	course_settings[index].get_node("MenuTag").show()
	points["banquet_plate_%d" % index].set_meta("title", "查看「%s」" % COURSES[index][0])
	plate_clink.global_position = cover.global_position
	plate_clink.play()
	var side := signf(cover.position.x)
	var motion := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(cover, "position:y", cover.position.y + 0.39, 0.20)
	motion.tween_property(cover, "position", cover.position + Vector3(-side * 0.50, 0.22, 0.50), 0.26)
	motion.parallel().tween_property(cover, "rotation_degrees:x", -58.0, 0.26)


func _open_course() -> void:
	if course_reveal_active or dish_covers[course_index].has_meta("opened"):
		return
	if phase == Phase.INVESTIGATE and course_index != new_story.next_unread_course():
		return
	course_reveal_active = true
	# A brief close-up also shows the actual lid when paging from a distant chair.
	var cover := dish_covers[course_index]
	var focus := cover.global_position
	var reveal_camera := Camera3D.new()
	reveal_camera.fov = 56.0
	add_child(reveal_camera)
	reveal_camera.global_position = focus + Vector3(signf(focus.x) * 2.75, 1.5, 1.55)
	reveal_camera.look_at(focus + Vector3(0, 0.12, 0), Vector3.UP)
	reveal_camera.make_current()
	_lift_cover(course_index)
	for item in actions.get_children():
		if item is Button:
			item.disabled = true
	panel.hide()
	if phase == Phase.INVESTIGATE:
		_dim_lights(0)
	# Keep the player locked while the lid rises and the lights fade, then show the memory.
	var reveal := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	reveal.tween_interval(1.2 if course_index == COURSES.size() - 1 else 0.85)
	reveal.tween_callback(func():
		camera.make_current()
		reveal_camera.queue_free()
		course_reveal_active = false
		# The panel was only hidden for the reveal; preserve its original player mode.
		panel.show()
		_view_course())


func _fade_hall_music(volume: float, duration: float) -> void:
	if hall_music_tween != null:
		hall_music_tween.kill()
	hall_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	hall_music_tween.tween_property(hall_music, "volume_db", volume, duration)


func _start_boss_music() -> void:
	if not is_instance_valid(boss_music):
		for path in BOSS_MUSIC_FILES:
			if not ResourceLoader.exists(path, "AudioStream"):
				continue
			var track := ResourceLoader.load(path) as AudioStream
			if track == null:
				continue
			if track is AudioStreamMP3:
				(track as AudioStreamMP3).loop = true
			elif track is AudioStreamOggVorbis:
				(track as AudioStreamOggVorbis).loop = true
			boss_music = AudioStreamPlayer.new()
			boss_music.name = "LastSeatBattleMusic"
			boss_music.stream = track
			boss_music.process_mode = Node.PROCESS_MODE_ALWAYS
			if AudioServer.get_bus_index("BGM") >= 0:
				boss_music.bus = "BGM"
			add_child(boss_music)
			break
	if not is_instance_valid(boss_music):
		return
	boss_music_active = true
	# 大厅音乐压低让位；战斗 BGM 每次从头循环播放
	_fade_hall_music(-60.0, 0.8)
	if boss_music_tween != null:
		boss_music_tween.kill()
	boss_music.stop()
	boss_music.volume_db = -40.0
	boss_music.play()
	boss_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	boss_music_tween.tween_property(boss_music, "volume_db", BOSS_MUSIC_DB, 0.9)


func stop_boss_music(fade := 1.2, restore_hall := false) -> void:
	if boss_music_active:
		boss_music_active = false
		if is_instance_valid(boss_music):
			if boss_music_tween != null:
				boss_music_tween.kill()
			boss_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			boss_music_tween.tween_property(boss_music, "volume_db", -60.0, maxf(0.05, fade))
			boss_music_tween.tween_callback(boss_music.stop)
	if restore_hall:
		_resume_hall_music()


func _resume_hall_music() -> void:
	if not is_instance_valid(hall_music):
		return
	# The 22-second hall cue is intentionally one-shot; never restart it after completion.
	if not hall_music.playing:
		return
	_fade_hall_music(-18.0, 1.6)


func _view_course() -> void:
	if phase != Phase.INVESTIGATE or course_index not in new_story.MEMORY_SEATS: return
	var dish: Array = COURSES[course_index]
	var opened := dish_covers[course_index].has_meta("opened")
	var photo: Texture2D
	var body := "银盖下透出一丝微光。"
	if opened:
		new_story.read_course(course_index)
		photo = load("res://assets/chapter3/course_photos/%02d.webp" % (course_index+1)) as Texture2D
		# 展开时直接呈现完整初代手记（年龄 · 退货签 + 全文），不再只给一句提要。
		body = "%s · 退货签：%s\n\n%s" % [dish[2], dish[1], dish[4]]
	_show_speech(dish[0] if opened else "第 %d 席" % (course_index+1),
		body, course_settings[course_index].get_node("MenuTag"), opened, photo)
	if opened: button("F  继续", new_story.finish_course, true)
	else: button("F  揭开银盖", _open_course, true)

func _offer() -> void:
	story_energy.show()
	boss.face_speaker(player)
	_refresh_core_lines()
	_set_reality_rift(Vector3(0,4.7,-62),0.8)
	_dialogue([
		["末席","这个世界已经维持不了多久了。"],
		["奶蛙","是你让主核心变成这样的？"],
		["末席","只要有足够的魔力，我就能再次打开通往现实的裂隙。"],
		["末席","把主核心的能源交给我。我就把黄金食谱最后一页交给你。"]
	], _offer_choices)

func _show_journey_notes() -> void:
	var entries := PackedStringArray()
	var experiments: int = new_story.resolved_experiments()
	entries.append("魔力容量 %d · 旅途互助 %d · 紫薯实验 %d/1" % [
		RunState.final_banquet_magic(experiments), RunState.final_banquet_magic(), experiments
	])
	entries.append("十四席 · 关键料理 %d/4 · 记忆 %d/4" % [
		new_story.read_seats.size(), new_story.restored_memories.size()
	])
	entries.append("货运记录：%s · 初代手稿：%s" % ["已读" if new_story.freight_read else "未读", "已读" if new_story.manuscript_read else "未读"])
	show_panel("旅途手记", "\n\n".join(entries))
	var groups := ["初识愿望", "愿望与评判", "异界与炉火", "革命与末席"]
	var first_seats := [0, 4, 8, 11, 14]
	for group in groups.size():
		var notes := PackedStringArray()
		for index in range(first_seats[group], first_seats[group + 1]):
			if new_story.read_seats.has(index):
				var dish: Array = COURSES[index]
				notes.append("%s · %s\n退货签：%s\n\n%s" % [dish[0], dish[2], dish[1], dish[4]])
		if not notes.is_empty():
			button(groups[group], _show_memory.bind(groups[group], "\n\n".join(notes)))
	button("合上手记", close_panel, true)


func _show_memory(title_: String, body_: String) -> void:
	show_panel(title_, body_)
	button("返回旅途手记", _show_journey_notes, true)


func _offer_choices() -> void:
	show_panel("最后的交易", "生活供能线路：维持异界居民生活。\n魔力循环线路：为末席供能，抽取追寻者的魔力。\n\n主核心已经超负荷。")
	button("接受交易 · 我要", _choose_shutdown)
	button("拒绝交易 · 我不要", _refuse_transaction, true)

func _get_up_or_close() -> void:
	if seated:
		_leave_chair()
	else:
		close_panel()


func _choose_shutdown() -> void:
	final_from_shutdown = true
	life_supply_on = true
	core_stable = false
	_dialogue([["奶蛙","……我要。"],["末席","很好。"]], func():
		close_panel()
		_set_phase(Phase.SHUTDOWN)
		points.core.set_meta("title","关闭生活供能线路"))

func _offer_shutdown() -> void:
	if phase != Phase.SHUTDOWN: return
	life_supply_on = false
	_refresh_core_lines()
	shutdown_turns = 3
	lamp_blackout = true
	_dim_lights(3,true)
	story_page.position = points.core.position + Vector3(0,1.35,0.4)
	story_page.material_override = StandardMaterial3D.new()
	story_page.material_override.albedo_color = Color("fff9e8")
	story_page.show()
	_dialogue([["奶蛙","这是……空白的？"],["末席","你看看。你为了这么一张东西，都做了些什么？"],["末席","果然。连他的后人，也不过如此。"],["末席","残页的配方是真的。所谓万能食谱从来不存在。追寻者的魔力都被汇入主核心，维持我的存在，扩张裂隙。"]], _begin_greed_ending)

## 接受交易后不再进入限时抢修：白纸对话结束直接进入“贪婪的奴隶”结局。
func _begin_greed_ending() -> void:
	repair_steps = 0
	repair_left = 0.0
	story_page.hide()
	_ending("opening")

func _start_defense() -> void:
	# 每次开战（包括「重新挑战末席」「重试守卫主核心」）都恢复一份完整备菜，原背包分文不动。
	battle_dishes = RunState.cooking_inventory.dishes.duplicate(true)
	story_stage = 1
	_stop_later_acts()
	_stop_act1()
	boss.restore_human_body()
	battle_magic = RunState.final_banquet_magic(new_story.resolved_experiments())
	overwhelmed_by_moxi = false  # Refusal route is always playable.
	battle_served = 0
	challenge_dish.hide()
	boss_challenge = false
	midfight_refusals = 0
	_copy_dish_buffs()
	boss.health = 340.0
	pressure = 19.0 + rejected_courses * 9.0
	story_final_line = false
	story_supports.clear()
	story_page.hide()
	_set_reality_rift(Vector3(0,4.7,-62), 0.9)
	_start_boss_music()
	pressure_stage = 0
	attack_timer = 3.2
	interruption = 0
	vent_ready = false
	final_gambit = false
	steam_side = 1
	temptation_left = 8.0
	player.heal(player.max_health)
	player.velocity = Vector3.ZERO
	player.global_position = CouncilArena.PLAYER_START
	player.rotation.y = 0.0
	player.reset_physics_interpolation()
	camera.yaw = 0.0
	camera.initialized = false
	boss.start_valve_defense(player, CouncilArena.BOSS_START)
	if overwhelmed_by_moxi:
		_build_moxi_shield()
	_set_phase(Phase.DEFENSE)
	if not overwhelmed_by_moxi:
		act1 = Act1Cuisine.new()
		add_child(act1)
		act1.setup(self, copied_dishes)
	show_notice("末席的魔力正在涌向核心。" if overwhelmed_by_moxi else "无餍之主 · 末席  |  第一阶段：审判")
	battle_subtitle("末席","不合格。火候不足。毫无天赋。")


func _build_moxi_shield() -> void:
	if is_instance_valid(moxi_shield):
		return
	moxi_shield = MOXI_SHIELD.instantiate()
	moxi_shield.set("handle_input_events", false)
	moxi_shield.position.y = 1.9
	moxi_shield.scale = Vector3.ONE * 4.6
	boss.add_child(moxi_shield)
	moxi_shield.call("update_material", "_color_shield", Color("bcb1fb"))
	moxi_shield.call("update_material", "_color_brightness_shield", 5.0)


func is_defense_active() -> bool:
	return phase == Phase.DEFENSE


func battle_dish_count(id: String) -> int:
	return int(battle_dishes.get(id, 0))


func spend_battle_dish(id: String) -> bool:
	if phase != Phase.DEFENSE:
		return false
	var left := battle_dish_count(id)
	if left <= 0:
		return false
	if left > 1:
		battle_dishes[id] = left - 1
	else:
		battle_dishes.erase(id)
	return true


func _copy_dish_buffs() -> void:
	copied_dishes.clear()
	var names := PackedStringArray()
	for i in Act1Cuisine.DISHES.size():
		var id: String = Act1Cuisine.DISHES[i]
		if not FoodData.RETIRED_DESSERT_DISHES.has(id) and battle_dish_count(id) > 0:
			copied_dishes.append(id)
			names.append(Act1Cuisine.NAMES[i])
	copied_buff = "、".join(names)
	boss.defense_damage_scale = 1.0
	boss.defense_speed_scale = 1.0


func _stop_act1() -> void:
	if is_instance_valid(act1):
		act1.stop()
		act1.queue_free()
		act1 = null
	act1_impact = 0.0


func _clear_copied_buffs() -> void:
	copied_dishes.clear()
	copied_buff = ""
	boss.defense_damage_scale = 1.0
	boss.defense_speed_scale = 1.0


func _on_boss_hit(amount: float) -> void:
	if phase != Phase.DEFENSE or panel.visible or cinematic_active: return
	if pressure_stage >= 1 and is_instance_valid(later_acts):
		later_acts.on_boss_hit(amount)
		_update_status()
		return
	if pressure_stage != 0 or vent_ready: return
	var magic_strength := 1.0 + clampf(0.05 * (battle_magic - DEFENSE_MAGIC_REQUIRED), 0.0, 0.30)
	boss.health = maxf(BOSS_FLOORS[0], boss.health - amount * magic_strength)
	if boss.health <= BOSS_FLOORS[0]:
		vent_ready = true
		boss.hold_defense()
		pressure_stage = 1
		pressure = 19.0
		_start_later_act.call_deferred(1)
	_update_status()


func _battle_temptation() -> void:
	_stop_later_acts()
	boss.hold_defense()
	_update_status()
	if pressure_stage == 1:
		_start_later_act(1)
		boss.hold_defense()
		_cinematic([
			[Vector3(13,6,-40), Vector3(0,3,-53), 3.5],
			[Vector3(5,3.5,-56), Vector3(0,2.2,-61), 3.5]
		], "被遗弃的盛宴", func():
			_dialogue([
				["末席", "一百年前，他让所有人都能学习魔法。"],
				["末席", "他以为，再也不会有东西因为不合格而被丢弃。"],
				["末席", "可它们还是源源不断地来到这里！"]
			], func():
				_prepare_supports()
				close_panel()))
	else:
		_start_later_act(2)
		boss.hold_defense()
		_cinematic([
			[Vector3(9,5,-49), Vector3(0,4,-62), 3.5],
			[Vector3(3,2.8,-46), Vector3(0,2,-54), 3.5]
		], "百年长夜", func():
			_dialogue([
				["末席", "他把一切都给了你们。"],
				["末席", "可你们连他的愿望都没有记住。"]
			], func():
				boss.resume_valve_defense()
				close_panel()))


func _start_later_act(stage: int) -> void:
	_stop_later_acts()
	boss_challenge = false
	boss.set_defense_challenge(boss_challenge)
	if stage == 1:
		boss.reveal_magic_body()
		boss.magic_material.emission = Color("ad64ff")
		boss.spectral_material.set_shader_parameter("tint", Color("ba70ff"))
	if stage == 2:
		_clear_copied_buffs()
	battle_served = 0
	vent_ready = false
	final_gambit = false
	later_acts = LaterActs.new()
	add_child(later_acts)
	later_acts.setup(self, stage)
	_set_reality_rift(Vector3(0,4.7,-62), 1.35 if stage == 2 else 1.0)
	_set_phase(Phase.DEFENSE)
	close_panel()


func _stop_later_acts() -> void:
	if is_instance_valid(later_acts):
		later_acts.stop()
		later_acts.queue_free()
		later_acts = null


func _serve_in_battle() -> void:
	show_panel("不可能的试宴", "各自满足两个席位的愿望。已完成 %d/2" % battle_served)
	var need := "热料理" if battle_served == 0 else "冷料理"
	button("上菜 · 热料理",_finish_battle_serving.bind("hot"))
	button("上菜 · 冷料理",_finish_battle_serving.bind("cold"))
	button("查看席位 · " + need,func(): panel_body.text = "当前席位需要：" + need)
	button("等一等",close_panel)


func _finish_battle_serving(id: String) -> void:
	if (battle_served == 0 and id != "hot") or (battle_served == 1 and id != "cold"):
		panel_body.text = "这道料理不能满足该席位的愿望。"
		return
	battle_served += 1
	challenge_dish.show()
	plate_clink.global_position = challenge_dish.global_position
	plate_clink.play()
	if battle_served < 2:
		_serve_in_battle()
		return
	boss_challenge = false
	boss.set_defense_challenge(false)
	_clear_steam()
	boss.hold_defense()
	_set_phase(Phase.DEFENSE)
	close_panel()


func _tick_defense(delta: float) -> void:
	# No repeated valve runs or mid-battle transactions. Death still uses the checkpoint.
	pressure = clampf(pressure + delta * 0.10, 0.0, 95.0)
	_update_status()


func _tick_question_steam(delta: float) -> void:
	attack_timer -= delta
	if attack_timer > 0.95:
		return
	if not is_instance_valid(steam):
		var mesh := BoxMesh.new()
		mesh.size = Vector3(CouncilArena.STEAM_WIDTH, 0.04, CouncilArena.STEAM_LENGTH)
		steam = MeshInstance3D.new()
		steam.mesh = mesh
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1.0, 0.53, 0.15, 0.46)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		steam.material_override = material
		add_child(steam)
		steam.position = Vector3(CouncilArena.STEAM_OFFSET * steam_side, 0.10, CouncilArena.CENTER)
	var marker_material := steam.material_override as StandardMaterial3D
	var marker_color := marker_material.albedo_color
	marker_color.a = lerpf(0.20, 0.66, 1.0 - clampf(attack_timer / 0.95, 0.0, 1.0))
	marker_material.albedo_color = marker_color
	if attack_timer > 0.0:
		return
	var hit_center := steam.position
	steam_burst.position = hit_center + Vector3.UP * 0.14
	steam_burst.restart()
	steam_burst.emitting = true
	if absf(player.position.x - hit_center.x) <= CouncilArena.STEAM_WIDTH * 0.5 and absf(player.position.z - hit_center.z) <= CouncilArena.STEAM_LENGTH * 0.5 and player.position.y < 1.20:
		player.take_damage(16.0)
		if phase != Phase.DEFENSE:
			return
		pressure = minf(99.9, pressure + 4.0)
	_clear_steam()
	steam_side *= -1
	attack_timer = 2.3


func _build_steam_burst() -> void:
	steam_burst = GPUParticles3D.new()
	steam_burst.amount = 48
	steam_burst.lifetime = 0.76
	steam_burst.one_shot = true
	steam_burst.explosiveness = 0.92
	steam_burst.emitting = false
	steam_burst.visibility_aabb = AABB(Vector3(-7, -1, -13), Vector3(14, 7, 26))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(CouncilArena.STEAM_WIDTH * 0.47, 0.02, CouncilArena.STEAM_LENGTH * 0.48)
	motion.direction = Vector3.UP
	motion.spread = 21.0
	motion.gravity = Vector3(0, 0.7, 0)
	motion.initial_velocity_min = 2.8
	motion.initial_velocity_max = 4.7
	motion.scale_min = 0.58
	motion.scale_max = 1.65
	var opacity := Gradient.new()
	opacity.offsets = PackedFloat32Array([0.0, 0.28, 1.0])
	opacity.colors = PackedColorArray([Color(1.0, 0.82, 0.55, 0.23), Color(0.99, 0.93, 0.84, 0.70), Color(0.99, 0.93, 0.84, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = opacity
	motion.color_ramp = ramp
	steam_burst.process_material = motion
	var plume := QuadMesh.new()
	plume.size = Vector2(0.84, 1.78)
	var plume_material := StandardMaterial3D.new()
	plume_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	plume_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plume_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plume_material.vertex_color_use_as_albedo = true
	var cloud := Gradient.new()
	cloud.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var cloud_texture := GradientTexture2D.new()
	cloud_texture.gradient = cloud
	cloud_texture.fill = GradientTexture2D.FILL_RADIAL
	cloud_texture.fill_from = Vector2(0.5, 0.5)
	cloud_texture.fill_to = Vector2(1.0, 0.5)
	plume_material.albedo_texture = cloud_texture
	plume.material = plume_material
	steam_burst.draw_pass_1 = plume
	add_child(steam_burst)


func _clear_steam() -> void:
	if is_instance_valid(steam):
		steam.hide()
		steam.queue_free()
	steam = null
	for flame in seat_flames:
		(flame.material_override as StandardMaterial3D).emission_energy_multiplier = 1.0

func _use_defense_valve(id: String) -> void:
	if pressure_stage == 0 and id == DEFENSE_VALVE and vent_ready and interruption > 0.0:
		pressure = maxf(8.0, pressure - 27.0)
		pressure_stage = 1
		vent_ready = false
		interruption = 0.0
		_battle_temptation()
	elif pressure_stage == 1 and id == "anchor_east" and battle_served == 2:
		pressure = maxf(10.0, pressure - 18.0)
		pressure_stage = 2
		boss.health = BOSS_FLOORS[1]
		_battle_temptation()
	elif pressure_stage == 2 and id == "anchor_north" and vent_ready:
		vent_ready = false
		_finish_defense_story()


func _defense_failed() -> void:
	if phase != Phase.DEFENSE:
		return
	boss.end_valve_defense()
	_clear_steam()
	_set_phase(Phase.OFFER)
	if overwhelmed_by_moxi:
		_dialogue([
			["旁白", "奶蛙握紧锅柄，但一路攒下的魔力已经见底。末席的屏障仍然亮着。"],
			["旁白", "高压冲断了主核心的应急回路。大厅里只剩主阀还在转动。"],
			["末席", "你听见了吗？再不关，连这扇门也会塌下来。"]
		], func():
			show_panel("主核心失控", "奶蛙还够得着主阀。")
			button("去关主核心", _choose_shutdown, true))
		return
	var title := "奶蛙倒下了" if player.health <= 0 else "核心压力冲过红线"
	show_panel(title, "热汽掀翻了桌边的碗。重新从末席扳动主阀前开始。")
	button("重试守卫主核心", func():
		close_panel()
		_start_defense(), true)

func _can_show_magic_choice() -> bool:
	return not (cinematic_active or panel.visible or map_open or design_view or player.cooking
			or phase in [Phase.FINALE, Phase.FAREWELL, Phase.ENDED]) and player.health > 0.0


func _finish_defense_story() -> void:
	AchievementBook.unlock("hall_defense")
	Ch02State.flags.erase(RESELECT_CHECKPOINT)
	Ch02State.set_flag("ch03.accepted_transaction",final_from_shutdown)
	Ch02State.set_flag("ch03.life_supply_on",life_supply_on)
	Ch02State.set_flag("ch03.core_stable",core_stable)
	Ch02State.set_flag("ch03.extraction_on",extraction_on)
	Ch02State.set_flag("ch03.after_battle_unlocked",true)
	boss.end_valve_defense()
	_clear_steam()
	hall_music.stop()
	$Architecture/MainRift.hide()
	story_energy.hide()
	story_page.hide()
	plate_clink.global_position = boss.global_position
	plate_clink.play()
	# Both choices lead to the same battle and post-battle conversation.
	_restore_aftermath()
	if final_from_shutdown:
		show_notice("供热恢复 · 调查 W-C073 手稿匣")


## 旧限时抢修流程：接受交易分支已改为直接进入结局（见 _begin_greed_ending），此处仅保留给既有阶段测试。
func _start_rebuild() -> void:
	repair_steps = 0
	repair_left = 25.0
	_set_phase(Phase.REBUILD)
	points.core.set_meta("title","抢修生活供能")
	close_panel()
	show_notice("主核心失控！在 25 秒内完成三步抢修。")

func _has_power_to_rebuild() -> bool:
	return not overwhelmed_by_moxi and _has_repair_supply() and (
		RunState.final_banquet_magic(new_story.resolved_experiments()) >= REPAIR_MAGIC_REQUIRED
	)


func _has_repair_supply() -> bool:
	return RunState.snow_core_use == "hearth" or Ch02State.has("ch02.valve_shift") \
		or Ch02State.has("ch02.fuel_delivered") or Ch02State.get_flag("ch02.energy_branch", "") == "stove"


func _rebuild_core() -> void:
	if phase != Phase.REBUILD or repair_left <= 0: return
	repair_steps += 1
	if repair_steps < 3:
		show_notice(["","关闭抽取阀","切换备用生活线路"][repair_steps])
		_update_status()
		return
	repair_left = 0
	life_supply_on = true
	extraction_on = false
	_refresh_core_lines()
	core_stable = true
	lamp_blackout = false
	story_page.hide()
	show_notice("生活供能已恢复")
	_begin_story_battle()

func _restore_aftermath() -> void:
	story_stage = 3
	# 战后调查与终宴剧情里末席恢复完整外观（头部与餐罩帽都在）；
	# 无头部的“魔力本体”只属于第二、三幕战斗演出，不能留到这一幕。
	boss.restore_human_body()
	boss.end_valve_defense()
	boss.global_position = Vector3(0,0.1,-12.3)
	boss.reset_physics_interpolation()
	_clear_steam()
	pressure = 0.0
	story_energy.hide()
	$Architecture/MainRift.hide()
	story_memory_box.show()
	if is_instance_valid(life_line): life_line.hide()
	if is_instance_valid(extraction_line): extraction_line.hide()
	lamp_blackout = false
	evidence_step = 0
	_set_phase(Phase.AFTERMATH)
	player.global_position = Vector3(4.5,0.15,-10.2)
	player.reset_physics_interpolation()
	camera.initialized = false
	show_notice("调查 W-C073 手稿匣，或直接从归途之门离开。")

func _inspect_final_evidence(id: String) -> void:
	if evidence_step == 0 and id == "memory_box":
		show_panel("W-C073 · 销毁令", "初代亲笔撤销末席的销毁命令。")
		button("F  继续", func():
			_dialogue([["奶蛙","他没有同意销毁你。"]], func():
				evidence_step = 1; close_panel(); _set_phase(Phase.AFTERMATH)), true)
	elif evidence_step == 1 and id == "rail":
		show_panel("返程记录", "旧运输线路仍能修复。")
		button("F  修复运输线路", func():
			rail_pointer.rotation.y = 0.0
			create_tween().tween_property(archive_cart, "position", points.rail.position, 1.0)
			show_panel("初代的地图", "雪原与火山工坊都留下了初代寻找末席的记录。")
			button("F  继续", func():
				_dialogue([["奶蛙","他一直在找你。"]], func():
					evidence_step = 2; close_panel(); _set_phase(Phase.AFTERMATH)), true), true)
	elif evidence_step == 2 and id == "truth_lamp":
		show_panel("最后手稿", "拖动滑条（或按 A / D）把锅气温度调到 45–60，再按 F 显现文字。\n锅气温度：20 / 85")
		var heat := HSlider.new()
		heat.min_value = 0
		heat.max_value = 85
		heat.step = 1
		heat.value = 20
		heat.custom_minimum_size = Vector2(0, 30)
		heat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heat.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_heat_slider(heat)
		actions.add_child(heat)
		heat_slider = heat
		heat.value_changed.connect(func(value): panel_body.text = "拖动滑条（或按 A / D）把锅气温度调到 45–60，再按 F 显现文字。\n锅气温度：%d / 85" % roundi(value))
		button("F  显现手稿", func():
			if heat.value < 45 or heat.value > 60:
				panel_body.text = "温度不合适，请调整至 45–60。当前：%d" % roundi(heat.value)
				return
			proof_matched = true
			evidence_step = 3
			show_panel("最后手稿", "今日又走错了路。\n山下的人留我吃饭。他们说天气转凉，不如就在这里住下。\n我答应他们，明日再出发。\n只是这一趟，实在已经耽搁得太久。\n我怕它以为，我不回来了。")
			button("F  交给末席", func():
				close_panel()
				_set_phase(Phase.REVEAL), true), true)
		button("稍后修复", close_panel)


func _adjust_heat_key(key: Key) -> bool:
	# Keyboard fallback so the lamp puzzle is not mouse-only.
	if not is_instance_valid(heat_slider) or not heat_slider.is_visible_in_tree():
		return false
	var direction := 0.0
	if key in [KEY_A, KEY_LEFT]:
		direction = -5.0
	elif key in [KEY_D, KEY_RIGHT]:
		direction = 5.0
	if direction == 0.0:
		return false
	heat_slider.value = clampf(heat_slider.value + direction, heat_slider.min_value, heat_slider.max_value)
	return true


func _style_heat_slider(heat: HSlider) -> void:
	heat.add_theme_stylebox_override("slider", _heat_bar_style(Color("2a1c13"), Color(Book.GOLD, 0.45)))
	heat.add_theme_stylebox_override("grabber_area", _heat_bar_style(Color("a9753a"), Color("e6bb74")))
	heat.add_theme_stylebox_override("grabber_area_highlight", _heat_bar_style(Color("d29b4e"), Color("ffe2a8")))
	heat.add_theme_icon_override("grabber", _heat_grabber_icon(22, Color("f6e3bb"), Color("8a5a2b")))
	heat.add_theme_icon_override("grabber_highlight", _heat_grabber_icon(24, Color("fff3d2"), Color("c2903f")))
	heat.add_theme_icon_override("grabber_disabled", _heat_grabber_icon(22, Color("8a8375"), Color("4a443a")))


func _heat_bar_style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	return box


func _heat_grabber_icon(diameter: int, fill: Color, rim: Color) -> ImageTexture:
	var image := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var radius := diameter * 0.5
	for y in diameter:
		for x in diameter:
			var distance := Vector2(x + 0.5 - radius, y + 0.5 - radius).length()
			var color := fill.lerp(rim, clampf((distance - radius + 3.5) / 3.0, 0.0, 1.0))
			color.a = clampf(radius - 0.5 - distance, 0.0, 1.0)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)

func _show_truth() -> void:
	_dialogue([["末席","他……一直在找我？"],["奶蛙","嗯。"],["末席","可是，我已经等不到他了。"]], func(): close_panel(); _set_phase(Phase.FINALE))

func _begin_farewell(id: String) -> void:
	pending_ending = id
	final_resolved = true
	story_stage = 3
	close_panel()
	_set_phase(Phase.FAREWELL)
	# Show the restored hall before the shared epilogue; no cooking or extra errands.
	_cinematic([
		[Vector3(5.0, 2.8, -8.0), Vector3(0, 2.0, -12.3), 3.0],
		[Vector3(6.8, 4.5, 10.0), Vector3(0, 1.0, -10.0), 4.0]
	], "", _return_home)


func _serve_or_taste() -> void:
	var gift := _take_random_gift()
	_show_gift(gift)
	RunState.save_progress()
	_dialogue([
		["奶蛙","给。包里翻出来的「%s」。" % String(gift.name)],
		["末席","……给我的？"],
		["奶蛙","嗯。先吃点东西吧。"],
		["末席","我还能等他吗？"],
		["奶蛙","当然可以。"],
		["奶蛙","只是，你不用一直等了。"]
	], _offer_taste)


## 从奶蛙的背包里随机拿一样吃的（食材或料理），并从背包里扣掉这一份。
## 背包空着时，退回后厨常备的焦面包边 / 雪水。
func _take_random_gift() -> Dictionary:
	var inv := RunState.cooking_inventory
	var pool: Array[Dictionary] = []
	for id in inv.ingredient_ids():
		pool.append({"kind":"ingredient", "id":id, "name":FoodData.ingredient_name(id)})
	for id in inv.dish_ids():
		pool.append({"kind":"dish", "id":id, "name":FoodData.dish_name(id)})
	if not pool.is_empty():
		var picked: Dictionary = pool[randi() % pool.size()]
		if picked.kind == "dish":
			inv.take_dish(picked.id)
		else:
			inv.take_ingredient(picked.id)
		return picked
	var fallback: Array = PANTRY.keys()
	var fallback_id := String(fallback[randi() % fallback.size()])
	return {"kind":"ingredient", "id":fallback_id, "name":String(PANTRY[fallback_id])}


## 把随手拿出来的东西托到手里，再摆到末席面前。
func _show_gift(gift: Dictionary) -> void:
	if is_instance_valid(gift_item):
		gift_item.queue_free()
	gift_item = Node3D.new()
	add_child(gift_item)
	_build_gift_item(gift)
	var hand_at := player.global_position + Vector3(-0.34, 1.02, 0.0)
	var table_at := Vector3(1.24, TABLE_TOP + 0.01, GUEST_SEAT.z - 0.68)
	gift_item.global_position = hand_at
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(gift_item, "global_position", table_at, 0.8)


func _build_gift_item(gift: Dictionary) -> void:
	if gift.kind == "dish":
		var dish_color := FoodData.dish_color(gift.id)
		if dish_color == Color(1, 1, 1):
			var recipe: Dictionary = FoodData.BattleRecipes.RECIPE_DETAILS.get(gift.id, {})
			dish_color = Color(String(recipe.get("color", "e8b455")))
		var food := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.075
		sphere.height = 0.12
		food.mesh = sphere
		food.position.y = 0.085
		food.material_override = _gift_material(dish_color)
		gift_item.add_child(food)
		return
	var id := String(gift.id)
	var path := String(IngredientPickup.MODEL_PATHS.get(id, FoodData.ingredient_model(id)))
	if not path.is_empty() and ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var holder := Node3D.new()
			gift_item.add_child(holder)
			var model := scene.instantiate() as Node3D
			if model != null:
				holder.add_child(model)
				if _fit_gift_model(holder):
					return
			gift_item.remove_child(holder)
			holder.queue_free()
	var color := FoodData.ingredient_color(id)
	if color == Color(1, 1, 1):
		color = Color("bfe0ee") if id == "water" else Color("d8a45c")
	var part := MeshInstance3D.new()
	var lump := SphereMesh.new()
	lump.radius = 0.07
	lump.height = 0.12
	part.mesh = lump
	part.position.y = 0.06
	part.material_override = _gift_material(color)
	gift_item.add_child(part)


func _gift_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.52
	return material


## 食材模型按最长边缩到掌心大小，底面落在原点，好摆在桌上。
func _fit_gift_model(holder: Node3D) -> bool:
	var bounds := AABB()
	var first := true
	var to_root := gift_item.global_transform.affine_inverse()
	for node in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var box: AABB = to_root * mesh_node.global_transform * mesh_node.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if first:
		return false
	var factor := 0.18 / maxf(0.001, bounds.size[bounds.size.max_axis_index()])
	holder.scale = Vector3.ONE * factor
	holder.position = Vector3(-bounds.get_center().x * factor, -bounds.position.y * factor, -bounds.get_center().z * factor)
	return true


func _offer_taste() -> void:
	close_panel()
	_taste()


func _taste() -> void:
	final_resolved = true
	# 拒绝交易路线只有「正直善良」一个结局（调查与否都并入此结局）。
	pending_ending = "upright"
	_play_tasting()
	close_panel()
	_release_bowl()
	_leave_chair()
	_begin_farewell(pending_ending)

func _fade_to_story_ending() -> void:
	_return_home()


func _play_tasting() -> void:
	if not seated or player.hero_motion == null:
		return
	var spoon := BoneAttachment3D.new()
	spoon.bone_name = "Hand.R"
	player.hero_motion.skeleton.add_child(spoon)
	_box(spoon, Vector3(0.013, 0.115, 0.009), Vector3(0, 0.051, 0.021), Color("b28d61"))
	_box(spoon, Vector3(0.038, 0.048, 0.01), Vector3(0, 0.124, 0.021), Color("c5a67d"))
	player.play_hero_action(&"BenchTaste")
	create_tween().tween_callback(func():
		spoon.queue_free()
		if seated:
			player.play_hero_action(&"BenchRest")).set_delay(1.4)


func _release_bowl() -> void:
	VisualFX.burst(self,boss.global_position+Vector3.UP*1.1,Color("ffe3a0"),1.3)
	boss.final_bowl_pose = true
	boss.release_magic_body(reserved_chair.global_position + Vector3.UP * 0.7)
	if proof_matched and core_stable:
		VisualFX.burst(self,player.global_position + Vector3.UP,Color("ffe3a0"),1.1)
	Ch02State.set_flag("ch03.magic_left_in_core",not final_from_shutdown)
	Ch02State.set_flag("ch03.magic_lost",final_from_shutdown)

func _return_home() -> void:
	_ending(pending_ending if final_resolved else "upright")


func _ending(id: String) -> void:
	if not selected_ending.is_empty():
		return
	selected_ending = id if id in ["opening","upright"] else "upright"
	if panel.visible:
		close_panel()
	_set_phase(Phase.ENDED)
	Ch02State.flags.erase(RESELECT_CHECKPOINT)
	Ch02State.set_flag("journey.ending", selected_ending)
	Ch02State.set_flag("ch03.life_supply_on",life_supply_on)
	Ch02State.set_flag("ch03.core_stable",core_stable)
	Ch02State.set_flag("ch03.extraction_on",extraction_on)
	if not RunState.completed_chapters.has("third"):
		RunState.completed_chapters.append("third")
	RunState.save_progress()
	player.velocity = Vector3.ZERO
	ending_player_mode = player.process_mode
	player.process_mode = Node.PROCESS_MODE_DISABLED
	camera.cinematic_locked = true
	hint.hide()
	status.hide()
	minimap.hide()
	combat_hud.hide()
	if is_instance_valid(objective_hud): objective_hud.hide()
	_play_final_credits()

func _play_final_credits() -> void:
	_resume_hall_music()
	ending_presentation = preload("res://scripts/ch03_ending.gd").new()
	add_child(ending_presentation)
	if selected_ending == "opening":
		ending_presentation.play(selected_ending, _return_to_menu, _restart_journey, _reselect_final_choice)
	else:
		ending_presentation.play(selected_ending, _return_to_menu)


## Retry the transaction, not the chapter. No earlier inventory or story progress is reset.
func _reselect_final_choice() -> void:
	if selected_ending != "opening" or not is_instance_valid(ending_presentation):
		return
	var previous_flags := Ch02State.flags.duplicate(true)
	var previous_completed := RunState.completed_chapters.duplicate()
	var previous_chapter := RunState.chapter_id
	var checkpoint := {
		"read_seats": new_story.read_seats.duplicate(true),
		"restored_memories": new_story.restored_memories.duplicate(true),
		"freight_read": new_story.freight_read,
		"manuscript_read": new_story.manuscript_read,
		"position": player.global_position,
		"rotation": player.rotation,
		"yaw": camera.yaw,
	}
	for key in ["journey.ending", "ch03.accepted_transaction", "ch03.life_supply_on",
			"ch03.core_stable", "ch03.extraction_on", "ch03.after_battle_unlocked",
			"ch03.resume_after_battle", "ch03.magic_left_in_core", "ch03.magic_lost"]:
		Ch02State.flags.erase(key)
	Ch02State.flags[RESELECT_CHECKPOINT] = checkpoint
	RunState.completed_chapters.erase("third")
	RunState.chapter_id = "third"
	if RunState.save_progress() != OK:
		Ch02State.flags = previous_flags
		RunState.saved_ch02_flags = previous_flags.duplicate(true)
		RunState.completed_chapters.assign(previous_completed)
		RunState.chapter_id = previous_chapter
		ending_presentation.show_choice_error("存档未能更新，请重试。")
		return
	var old_layer := ending_presentation
	ending_presentation = null
	old_layer.hide()
	old_layer.queue_free()
	player.process_mode = ending_player_mode
	_resume_final_choice(checkpoint)


func _resume_final_choice(checkpoint: Dictionary) -> void:
	# Also supports re-opening Chapter 3 after saving a re-selection.
	selected_ending = ""
	pending_ending = "upright"
	final_resolved = false
	final_from_shutdown = false
	life_supply_on = true
	core_stable = false
	extraction_on = true
	lamp_blackout = false
	repair_left = 0.0
	repair_steps = 0
	shutdown_turns = 0
	story_stage = 0
	proof_matched = false
	evidence_step = 0
	menu_delivered = false
	opening_seen = true
	host_revealed = true
	new_story.stage = 4
	new_story.read_seats = checkpoint.get("read_seats", {}).duplicate(true)
	new_story.restored_memories = checkpoint.get("restored_memories", {}).duplicate(true)
	new_story.freight_read = bool(checkpoint.get("freight_read", false))
	new_story.manuscript_read = bool(checkpoint.get("manuscript_read", false))
	for index in new_story.read_seats:
		if int(index) >= 0 and int(index) < dish_covers.size() and not dish_covers[int(index)].has_meta("opened"):
			_lift_cover(int(index))
	player.global_position = checkpoint.get("position", player.global_position)
	player.rotation = checkpoint.get("rotation", player.rotation)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	camera.yaw = float(checkpoint.get("yaw", camera.yaw))
	camera.current = true
	camera.initialized = false
	camera.cinematic_locked = false
	story_page.hide()
	story_energy.show()
	_refresh_core_lines()
	_set_reality_rift(Vector3(0,4.7,-62),0.8)
	get_tree().paused = false
	_set_phase(Phase.OFFER)
	boss.face_speaker(player)
	_dim_lights(rejected_courses)
	_resume_hall_music()
	status.show()
	minimap.show()
	_offer_choices()


func _restart_journey() -> void:
	if selected_ending != "opening":
		return
	# Existing new-adventure initializer preserves the chosen name and clears the run.
	RunState.begin_new_adventure(RunState.player_name if RunState.has_profile() else "奶蛙")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/entry_prologue.tscn")


func _return_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(FrontEnd)

var _checkpoint_boss_retry := false

func _respawn() -> void:
	DeathRespawn.fail(player)

func prepare_checkpoint_respawn() -> void:
	_checkpoint_boss_retry = phase == Phase.DEFENSE
	if _checkpoint_boss_retry:
		boss.end_valve_defense()
		_stop_later_acts()
		_stop_act1()
		_clear_steam()
		_clear_copied_buffs()
		_set_phase(Phase.DEFENSE)
		_resume_hall_music()

func after_checkpoint_respawn() -> void:
	if _checkpoint_boss_retry:
		_checkpoint_boss_retry = false
		show_panel("再次赴宴", "末席仍在等你。重新挑战将从第一幕开始。")
		button("重新挑战末席", func():
			close_panel()
			_start_defense(), true)

func _update_status() -> void:
	if status == null:
		return
	combat_hud.visible = phase == Phase.DEFENSE
	if combat_hud.visible:
		boss_health_bar.value = boss.health
		core_pressure_bar.value = pressure
		defense_cue.text = _defense_prompt()
	match phase:
		Phase.ARRIVAL: status.text = "靠近末席 · 按 F 对话"
		Phase.INVESTIGATE: status.text = new_story.objective() + "\nJ · 旅途手记"
		Phase.OFFER: status.text = "最后的交易 · 前往主核心"
		Phase.DEFENSE:
			status.text = _defense_prompt()
			if not copied_buff.is_empty():
				status.text += "\n复刻 · " + copied_buff
		Phase.SHUTDOWN: status.text = "关闭生活供能线路"
		Phase.REBUILD: status.text = "抢修 %d/3 · 剩余 %d 秒" % [repair_steps,ceili(repair_left)]
		Phase.AFTERMATH: status.text = "战后证据 %d/3" % evidence_step
		Phase.REVEAL: status.text = "回到末席身旁"
		Phase.FINALE: status.text = "在末席身旁坐下，递上背包里的东西"
		Phase.FAREWELL: status.text = "踏上归途"
		Phase.ENDED: status.text = "终宴之后"
	if is_instance_valid(objective_hud): objective_hud.refresh()


func _defense_prompt() -> String:
	if is_instance_valid(later_acts) and pressure_stage >= 1: return later_acts.cue
	if is_instance_valid(act1) and not act1.cue.is_empty(): return act1.cue
	return "第一阶段 · 不合格 | 闪避攻击，料理反制"


func _nearby_prompt() -> String:
	if nearest == null:
		return ""
	var id: String = nearest.get_meta("interaction_id")
	if phase == Phase.DEFENSE and id == DEFENSE_VALVE:
		return "F  扳阀" if vent_ready else ""
	return "F  " + String(nearest.get_meta("title"))


func _guide_point_id() -> String:
	match phase:
		Phase.ARRIVAL, Phase.REVEAL: return "final_boss"
		Phase.OFFER: return "core"
		Phase.INVESTIGATE: return new_story.guide()
		Phase.SHUTDOWN, Phase.REBUILD: return "core"
		Phase.AFTERMATH: return ["memory_box","rail","truth_lamp"][mini(evidence_step,2)]
		Phase.FINALE: return "last_seat"
		Phase.DEFENSE:
			if not overwhelmed_by_moxi and not is_instance_valid(later_acts):
				if boss_challenge: return "challenge_plate"
				if vent_ready: return DEFENSE_VALVE
	return ""

func _request_guide() -> void:
	var target_id := _guide_point_id()
	if target_id.is_empty() or not points.has(target_id) or not points[target_id].visible:
		if phase == Phase.DEFENSE:
			show_notice(_defense_prompt())
		return
	guide_target = points[target_id]
	guide_time = 8.0
	magic_guide.set_target(guide_target)
	magic_guide.restart()
	_sync_guidance(0.0)

func _sync_guidance(delta: float) -> void:
	guide_time = maxf(0.0, guide_time - delta)
	var guiding: bool = guide_time > 0.0 and not course_reveal_active and not panel.visible and not seated and not map_open and not design_view and not cinematic_active and travel_menu.page.is_empty()
	if guiding:
		var target_id := _guide_point_id()
		guide_target = points.get(target_id)
		guiding = is_instance_valid(guide_target) and guide_target.visible
	if is_instance_valid(magic_guide):
		magic_guide.set_target(guide_target if guiding else null)
	journal.visible = not seated and map_open
	for id in points:
		var point: Node3D = points[id]
		if not point.visible or point.has_meta("banquet_point"):
			continue
		var valve_ready: bool = phase == Phase.DEFENSE and not boss_challenge and ((vent_ready and id == DEFENSE_VALVE and pressure_stage == 0) or (pressure_stage == 1 and battle_served == 2 and id == "anchor_east") or (pressure_stage == 2 and vent_ready and id == "anchor_north"))
		var guide_ring: bool = guiding and point == guide_target and phase != Phase.DEFENSE
		var host_ready: bool = id == "final_boss" and phase in [Phase.ARRIVAL, Phase.INVESTIGATE, Phase.REVEAL] and opening_seen and not panel.visible
		point.get_node("InteractionRing").visible = valve_ready or guide_ring or host_ready
		var label := point.get_node_or_null("Caption") as Label3D
		if label != null:
			label.visible = host_ready
	book_glow_time = maxf(0.0, book_glow_time - delta)
	book_glow.light_energy = 1.45 * smoothstep(0.0, 0.9, book_glow_time)


func _pulse_book() -> void:
	book_glow_time = 3.2
	book_glow.light_energy = 1.45


func _hide_notice() -> void:
	notice_time = 0.0
	notice.hide()


func _refresh_valve_markers() -> void:
	if phase == Phase.DEFENSE and pressure_stage == 0:
		_set_point_material(DEFENSE_VALVE, Color("ffd477"))


func _dim_lights(rows: int, shutdown := false) -> void:
	if lighting_tween != null:
		lighting_tween.kill()
	if not shutdown and phase in [Phase.INVESTIGATE, Phase.OFFER]:
		var count := 0
		for cover in dish_covers:
			if cover.has_meta("opened"):
				count += 1
		course_lighting_count = count
		lighting_tween = hall_state.apply_reveal_lighting(count, 4)
	else:
		lighting_tween = hall_state.apply_lighting(rows, shutdown)

func _build_props() -> void:
	var cart := Node3D.new()
	archive_cart = cart
	add_child(cart)
	cart.position = points.cart.position
	detail_models.cart(cart)
	_rail_segment(points.cart.position, points.rail.position)
	_rail_segment(points.rail.position, Vector3(-5.2, 0, -13.0))
	_rail_segment(points.rail.position, Vector3(-10, 0, -9))
	rail_pointer = _box(self, Vector3(0.12, 0.10, 1.4), points.rail.position + Vector3(0, 0.16, 0), Color("ccab64"))
	rail_pointer.rotation.y = -0.85
	_box(self, Vector3(0.3, 0.55, 1.55), Vector3(-10, 0.28, -9), Color("453833"))
	var ledger := Node3D.new()
	add_child(ledger)
	ledger.position = points.records.position + Vector3(-0.7,0,0)
	detail_models.records(ledger)
	var press_model := Node3D.new()
	add_child(press_model)
	press_model.position = points.pages.position + Vector3(-0.9, 0, 0.55)
	detail_models.press(press_model)
	press_handle = _box(press_model, Vector3(0.62, 0.14, 0.60), Vector3(0, 1.24, 0), Color("927045"))
	var press_mat := press_handle.material_override as StandardMaterial3D
	press_mat.metallic = 0.68
	press_mat.roughness = 0.37
	bowl = MeshInstance3D.new()
	var bowl_mesh := TorusMesh.new()
	bowl_mesh.inner_radius = 0.21
	bowl_mesh.outer_radius = 0.34
	bowl.mesh = bowl_mesh
	var bowl_material := StandardMaterial3D.new()
	bowl_material.albedo_color = Color("d5a451")
	bowl.material_override = bowl_material
	add_child(bowl)
	_box(bowl, Vector3(0.34, 0.045, 0.34), Vector3(0, -0.025, 0), Color("89523a"))
	bowl.position = Vector3(1.24, TABLE_TOP + 0.1, GUEST_SEAT.z + 0.74)
	bowl.hide()
	challenge_dish = bowl.duplicate() as MeshInstance3D
	challenge_dish.position = CouncilArena.SERVING + Vector3(0, 0.88, 1.35)
	add_child(challenge_dish)
	challenge_dish.hide()
	_build_story_kitchen_props()
	_build_steam_burst()
	for i in 5:
		var sign_ := Label3D.new()
		sign_.text = ["肯德齐", "陶陶", "豆奶", "卖火柴的小姑娘", "奶蛙"][i]
		sign_.font_size = 32
		sign_.modulate = Color("f6c16d")
		sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_.position = Vector3(-SEAT_X if i % 2 else SEAT_X, 1.49, -3 - i * 2.3)
		add_child(sign_)
		sign_.hide()
		seat_lights.append(sign_)

func _build_story_kitchen_props() -> void:
	_build_banquet_furniture()

	var lamp_position: Vector3 = points.truth_lamp.position + Vector3(0.0, 1.45, 0.0)
	var warming_table := Node3D.new()
	add_child(warming_table)
	warming_table.position = points.truth_lamp.position
	detail_models.lamp(warming_table)
	archive_lamp = OmniLight3D.new()
	archive_lamp.light_color = Color("ffc181")
	archive_lamp.light_energy = 0.75
	archive_lamp.omni_range = 2.6
	archive_lamp.position = lamp_position + Vector3(0, 0.12, 0)
	add_child(archive_lamp)

	stove_glow = OmniLight3D.new()
	stove_glow.light_color = Color("fc9160")
	stove_glow.light_energy = 0.13
	stove_glow.omni_range = 4.2
	stove_glow.position = Vector3(-25.7, 1.2, 13.8)
	add_child(stove_glow)


func _build_banquet_furniture() -> void:
	$Architecture/BlenderArchitecture.find_child("Banquet_Table", true, false).hide()
	_build_low_table()
	var chair_shape := BoxShape3D.new()
	chair_shape.size = Vector3(0.90, 1.20, 0.90)
	for index in COURSES.size():
		var side := 1.0 if index % 2 == 0 else -1.0
		var row_z := GUEST_SEAT.z + floorf(index / 2.0) * 3.0
		var chair := _build_banquet_chair()
		chair.name = "BanquetSeat%d" % (index + 1)
		chair.position = Vector3(side * SEAT_X, 0, row_z)
		chair.rotation.y = 0.0 if side > 0.0 else PI
		add_child(chair)
		var body := StaticBody3D.new()
		body.name = "SeatCollision"
		chair.add_child(body)
		var collision := CollisionShape3D.new()
		collision.name = "Shape"
		collision.shape = chair_shape
		collision.position.y = 0.60
		body.add_child(collision)
		banquet_chairs.append(chair)
		if index > 0:
			var seat_id := "banquet_seat_%d" % index
			_add_point(seat_id, "在第 %d 席坐下" % (index + 1), chair.position + Vector3(side * 0.85, 0, 0), false)
			points[seat_id].set_meta("seat_index", index)
		var plate_id := "banquet_plate_%d" % index
		_add_point(plate_id, "揭开第 %d 席的餐盖" % (index + 1), Vector3(side * 2.30, 0, row_z + 0.98), false)
		points[plate_id].set_meta("plate_index", index)
		_build_covered_dish(index, Vector3(side * 1.19, TABLE_TOP + 0.034, row_z))
	guest_chair = banquet_chairs[0]
	chair_scrape = _story_sound(guest_chair, true)
	plate_clink = _story_sound(self, false)


func _build_low_table() -> void:
	var table := Node3D.new()
	table.name = "LowBanquetTable"
	add_child(table)
	var walnut := Color("704529")
	var dark_wood := Color("4b2a21")
	var brass := Color("aa8050")
	_box(table, Vector3(3.7, 0.20, 22), Vector3(0, TABLE_TOP - 0.10, 1), walnut)
	_box(table, Vector3(3.42, 0.13, 21.82), Vector3(0, TABLE_TOP - 0.225, 1), dark_wood)
	_box(table, Vector3(1.06, 0.024, 22.04), Vector3(0, TABLE_TOP + 0.012, 1), Color("783238"))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("c9aa77")
	metal.metallic = 0.68
	for side in [-1.0, 1.0]:
		_box(table, Vector3(0.025, 0.013, 22.03), Vector3(side * 0.50, TABLE_TOP + 0.025, 1), brass)
		_box(table, Vector3(0.025, 0.033, 21.94), Vector3(side * 1.85, TABLE_TOP - 0.105, 1), brass)
		for row in 7:
			var z := GUEST_SEAT.z + row * 3.0
			_box(table, Vector3(0.027, 0.025, 0.33), Vector3(side * 1.70, TABLE_TOP + 0.016, z), brass).material_override = metal
			for tine in [-1, 0, 1]:
				_box(table, Vector3(0.012, 0.015, 0.09), Vector3(side * 1.70 + tine * 0.028, TABLE_TOP + 0.02, z - 0.19), brass).material_override = metal
	detail_models.table_trim(table)
	for z in [-7.5, -1.5, 4.5, 10.5]:
		_round_detail(table, Vector3(0, TABLE_TOP + 0.047, z), Vector3(0.34, 0.055, 0.34), brass, true)
		_round_detail(table, Vector3(0, TABLE_TOP + 0.155, z), Vector3(0.075, 0.23, 0.075), brass, true)
		_box(table, Vector3(0.43, 0.04, 0.04), Vector3(0, TABLE_TOP + 0.25, z), brass)
		for x in [-0.18, 0.0, 0.18]:
			var height := 0.19 if x == 0.0 else 0.13
			_round_detail(table, Vector3(x, TABLE_TOP + 0.27 + height * 0.5, z), Vector3(0.061, height, 0.061), Color("eacda1"), true)
			var flame := _round_detail(table, Vector3(x, TABLE_TOP + 0.307 + height, z), Vector3(0.038, 0.075, 0.038), Color("ffd793"))
			var glow := flame.material_override as StandardMaterial3D
			glow.emission_enabled = true
			glow.emission = Color("ffab4e")
			seat_flames.append(flame)


func _build_banquet_chair() -> Node3D:
	var chair := Node3D.new()
	detail_models.chair(chair)
	return chair


func _story_sound(parent: Node3D, scrape: bool) -> AudioStreamPlayer3D:
	var sample_rate := 22050
	var duration := 0.39 if scrape else 0.26
	var samples := PackedByteArray()
	samples.resize(int(duration * sample_rate) * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 193 if scrape else 307
	var grain := 0.0
	for i in int(samples.size() * 0.5):
		var t := float(i) / float(sample_rate)
		grain = lerpf(grain, random.randf_range(-1.0, 1.0), 0.19)
		var sample: float
		if scrape:
			var envelope := sin(PI * t / duration) * (0.7 + 0.3 * sin(t * 170.0))
			sample = envelope * (grain * 0.45 + sin(TAU * (142.0 * t + 28.0 * t * t)) * 0.08)
		else:
			sample = (sin(TAU * t * 1210.0) * 0.10 + sin(TAU * t * 1847.0) * 0.042) * exp(-t * 25.0)
		samples.encode_s16(i * 2, roundi(sample * 32700.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = samples
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.volume_db = -8.0 if scrape else -13.0
	sound.max_distance = 15.0
	parent.add_child(sound)
	return sound


func _build_covered_dish(index: int, dish_position: Vector3) -> void:
	var setting := Node3D.new()
	add_child(setting)
	course_settings.append(setting)
	var plate := MeshInstance3D.new()
	var plate_mesh := CylinderMesh.new()
	plate_mesh.top_radius = 0.42
	plate_mesh.bottom_radius = 0.32
	plate_mesh.height = 0.065
	plate.mesh = plate_mesh
	var ceramic := StandardMaterial3D.new()
	ceramic.albedo_color = Color("f3dcb0")
	plate.material_override = ceramic
	plate.position = dish_position
	setting.add_child(plate)
	if preload("res://assets/chapter3/food_revised/banquet_dish_visuals.gd").add_dish(setting, index, dish_position):
		plate.hide()
	else:
		_build_dish_food(setting, index, dish_position)
	var cloche := MeshInstance3D.new()
	cloche.position = dish_position + Vector3(0, 0.035, 0)
	setting.add_child(cloche)
	detail_models.cloche(cloche)
	var tag_position := dish_position + Vector3(0, 0.015, -0.53)
	_box(setting, Vector3(0.49, 0.025, 0.20), tag_position, Color("c3a484"))
	var tag := Label3D.new()
	tag.name = "MenuTag"
	tag.text = COURSES[index][0]
	tag.hide()
	tag.font_size = 23
	tag.pixel_size = 0.0024
	tag.outline_size = 0
	tag.modulate = Color("382b23")
	tag.position = tag_position + Vector3(0, 0.018, 0)
	tag.rotation.x = -PI * 0.5
	tag.rotation.y = -signf(dish_position.x) * PI * 0.5
	setting.add_child(tag)
	dish_covers.append(cloche)


func _build_dish_food(setting: Node3D, index: int, at: Vector3) -> void:
	var color := Color(COURSES[index][3])
	var dark := color.darkened(0.38)
	var pale := color.lightened(0.42)
	var gold := Color("c4a46b")
	var ceramic := Color("c9bb9b")
	at.y += 0.034
	# gilded foot and rim: the material echoes the hall's period furniture.
	var rim := MeshInstance3D.new()
	var circ := TorusMesh.new()
	circ.inner_radius=0.363
	circ.outer_radius=0.394
	rim.mesh=circ
	var metal := StandardMaterial3D.new()
	metal.albedo_color=gold
	metal.metallic=0.78
	metal.roughness=0.35
	rim.material_override=metal
	rim.position=at+Vector3(0,0.01,0)
	setting.add_child(rim)
	match index:
		0,1,7,9:
			_round_detail(setting,at+Vector3(0,0.078,0),Vector3(0.49,0.16,0.49),ceramic,true)
			_round_detail(setting,at+Vector3(0,0.158,0),Vector3(0.43,0.025,0.43),Color("e8c496") if index==7 else color,true)
			for i in (3 if index == 7 else 8):
				var angle:=i*2.40
				var r:=0.07+0.012*i
				_round_detail(setting,at+Vector3(cos(angle)*r,0.176,sin(angle)*r),Vector3(0.055,0.027,0.038),pale if index!=1 else Color("f6e9c9"))
			if index==9:
				_box(setting,Vector3(0.012,0.12,0.02),at+Vector3(0.22,0.10,0),dark).rotation.z=0.3
		2:
			_round_detail(setting,at+Vector3(0,0.086,0),Vector3(0.49,0.17,0.32),Color("be7a39"))
			for i in 4:
				_box(setting,Vector3(0.11,0.032,0.11),at+Vector3((i-1.5)*0.09,0.16,sin(i*2.1)*0.065),Color("ffe09a")).rotation.y=i*0.72
		3:
			_round_detail(setting,at+Vector3(0,0.09,0),Vector3(0.36,0.18,0.36),color,true)
			_round_detail(setting,at+Vector3(0,0.19,0),Vector3(0.37,0.04,0.37),Color("e7bca8"),true)
			_box(setting,Vector3(0.025,0.10,0.025),at+Vector3(0,0.25,0),Color("ead4aa"))
			_round_detail(setting,at+Vector3(0,0.31,0),Vector3(0.035,0.055,0.035),Color("ffbd67"))
		4,11:
			_round_detail(setting,at+Vector3(0,0.065,0),Vector3(0.50,0.13,0.46),color)
			for i in 12:
				var a:=i*2.4
				var r:=0.035+i*0.012
				_round_detail(setting,at+Vector3(cos(a)*r,0.126,sin(a)*r),Vector3(0.037,0.013,0.026),dark if index==4 else Color("f0d2a0"))
		5:
			for x in [-0.1,0.1]:
				_round_detail(setting,at+Vector3(x,0.105,0),Vector3(0.24,0.19,0.33),Color("81425b")).rotation.y=x*3
			_round_detail(setting,at+Vector3(0.10,0.185,0),Vector3(0.17,0.02,0.24),Color("e3b1c6"))
		6:
			_round_detail(setting,at+Vector3(-0.03,0.115,0),Vector3(0.31,0.23,0.31),Color("b45138"))
			_round_detail(setting,at+Vector3(0.02,0.175,0),Vector3(0.28,0.04,0.27),Color("e7bc8a"))
			_box(setting,Vector3(0.025,0.06,0.025),at+Vector3(-0.07,0.24,0),Color("69452d")).rotation.z=0.24
		8:
			for i in 6:
				_box(setting,Vector3(0.30-i*0.015,0.023,0.24-i*0.012),at+Vector3(i*0.006,0.02+i*0.026,0),color.lightened(i*0.06)).rotation.y=i*0.045
		10:
			for i in 6:
				var angle:=i*2.4
				_round_detail(setting,at+Vector3(cos(angle)*0.14,0.092,sin(angle)*0.14),Vector3(0.12+(i%2)*0.06,0.15,0.17),pale if i%2==0 else color).rotation.y=angle
		12:
			for i in 3:
				_round_detail(setting,at+Vector3(cos(i*TAU/3.0)*0.12,0.075,sin(i*TAU/3.0)*0.12),Vector3(0.19,0.11,0.19),dark)
				_round_detail(setting,at+Vector3(cos(i*TAU/3.0)*0.12,0.129,sin(i*TAU/3.0)*0.12),Vector3(0.15,0.028,0.15),Color("4d3127"))
		13:
			var orb := _round_detail(setting,at+Vector3(0,0.18,0),Vector3(0.12,0.21,0.14),Color("ffe3a4"))
			var glow := orb.material_override as StandardMaterial3D
			glow.emission_enabled=true
			glow.emission=Color("ffbc58")
			glow.emission_energy_multiplier=3.5
			for i in 9:
				var spark := _round_detail(setting,at+Vector3(cos(i*2.4)*0.15,0.13+sin(i*1.7)*0.09,sin(i*2.4)*0.15),Vector3(0.035,0.035,0.035),Color("fbdc99"))
				spark.material_override=glow

func _round_detail(parent: Node3D, at: Vector3, size_: Vector3, color: Color, cylinder := false) -> MeshInstance3D:
	var detail := MeshInstance3D.new()
	if cylinder:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.5
		mesh.bottom_radius = 0.42
		mesh.height = 1.0
		mesh.radial_segments = 16
		mesh.rings = 1
		detail.mesh = mesh
	else:
		var mesh := SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 16
		mesh.rings = 8
		detail.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	detail.material_override = material
	detail.scale = size_
	detail.position = at
	parent.add_child(detail)
	return detail


func _rail_segment(start: Vector3, end: Vector3) -> void:
	var direction := end - start
	var sideways := direction.normalized().cross(Vector3.UP) * 0.45
	for offset in [-sideways, sideways]:
		var rail := _box(self, Vector3(0.045, 0.025, direction.length()), (start + end) * 0.5 + offset + Vector3.UP * 0.085, Color("8c6842"))
		rail.rotation.y = atan2(direction.x, direction.z)

func _box(parent: Node3D, size_: Vector3, where: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size_
	item.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	item.material_override = mat
	item.position = where
	parent.add_child(item)
	return item

func _light_named_seats() -> void:
	for i in seat_lights.size() - 1:
		var plate := seat_lights[i]
		create_tween().tween_callback(func():
			if lamp_blackout:
				plate.show()).set_delay(i * 0.28)

func _extinguish_seat_lamps() -> void:
	for i in seat_flames.size():
		create_tween().tween_callback(seat_flames[i].hide).set_delay(i * 0.19)


func _set_point_material(id: String,color: Color):
	var ring = points[id].get_node("InteractionRing")
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color; mat.emission=color; mat.emission_enabled=true
	ring.material_override=mat


func show_notice(text_: String):
	if notice==null: return
	notice.text=text_; notice_time=4.5; notice.show()

func _show_speech(title_: String, body_: String, speaker: Node3D, reading := false, photo: Texture2D = null) -> void:
	if map_open:
		toggle_map()
	speech_anchor = speaker
	if speaker == boss:
		boss.face_speaker(player)
	speech_height = 4.4 if speaker == boss else (1.62 if speaker == player and seated else (2.3 if speaker == player else 0.55))
	_open_panel(title_, body_, true, reading, photo)


func show_panel(title_: String,body_: String):
	speech_anchor = null
	_open_panel(title_, body_, false, body_.length() > 250)


func _open_panel(title_: String, body_: String, speech: bool, reading := false, photo: Texture2D = null) -> void:
	panel_reading = reading
	var compact := (speech or phase == Phase.DEFENSE) and not reading
	panel.color.a = 0.0 if compact else 0.24
	panel_card.add_theme_stylebox_override("panel", speech_skin if compact else modal_skin)
	panel_card.custom_minimum_size.x = 0.0 if compact else minf(760.0, ui.size.x - 56.0)
	panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if reading else ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.custom_minimum_size = Vector2(minf(700.0, ui.size.x - 100.0), minf(380.0, ui.size.y * (0.44 if seated else 0.54))) if reading else Vector2.ZERO
	panel_photo.texture = photo
	panel_photo.visible = photo != null
	if panel_photo.visible:
		_layout_course_photo()
	panel_scroll.scroll_vertical = 0
	panel_body.custom_minimum_size.x = 0.0 if reading else (minf(380.0, ui.size.x - 54.0) if compact else minf(680.0, ui.size.x - 100.0))
	panel_title.add_theme_font_override("font", banquet_title_font)
	panel_title.add_theme_font_size_override("font_size", 18 if compact else (24 if reading else 28))
	panel_body.add_theme_font_override("font", BANQUET_HANDWRITING if reading else BANQUET_SERIF)
	panel_body.add_theme_font_size_override("font_size", 19 if compact else (20 if reading else 21))
	panel_body.add_theme_constant_override("line_spacing", 2 if reading else 3)
	panel_rule.visible = not compact
	panel_content.add_theme_constant_override("separation", 7 if compact else (9 if reading else 12))
	panel_body.show()
	panel_center.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if compact else Control.PRESET_FULL_RECT)
	if map_open: toggle_map()
	if not panel.visible: saved_player_mode=player.process_mode
	player.process_mode=Node.PROCESS_MODE_DISABLED
	camera.cinematic_locked=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	panel_title.text = title_
	# Keep the story verbatim. Reading view keeps paragraph breaks so long
	# manuscript pages stay readable; only trim excess blank lines.
	var display_text := body_.replace("\r\n", "\n").replace("\r", "\n")
	if reading:
		while display_text.contains("\n\n\n"):
			display_text = display_text.replace("\n\n\n", "\n\n")
		display_text = display_text.strip_edges()
	panel_body.text = display_text
	heat_slider = null
	for child in actions.get_children(): actions.remove_child(child); child.queue_free()
	panel.show()
	if reading:
		panel_scroll.set_deferred("scroll_vertical", 0)
	if compact:
		_position_speech()


func _layout_course_photo() -> void:
	if not panel_photo.visible:
		return
	var card_width := minf(960.0, ui.size.x - 56.0)
	var reading_height := clampf(ui.size.y - (350.0 if seated else 200.0), 72.0, 426.0)
	var photo_width := minf(card_width * 0.29, reading_height * 2.0 / 3.0)
	panel_card.custom_minimum_size.x = card_width
	panel_photo.custom_minimum_size = Vector2(photo_width, photo_width * 1.5)
	panel_scroll.custom_minimum_size = Vector2(0.0, reading_height)


func _follow_dialogue_speaker(delta: float) -> void:
	if phase == Phase.DEFENSE or not is_instance_valid(speech_anchor) or speech_anchor == player:
		return
	var anchor := speech_anchor.global_position + Vector3.UP * speech_height
	var p := camera.unproject_position(anchor)
	if not camera.is_position_behind(anchor) and absf(p.x - ui.size.x * 0.5) < ui.size.x * 0.36:
		return
	var direction := speech_anchor.global_position - player.global_position
	if Vector2(direction.x, direction.z).length_squared() > 0.35:
		camera.yaw = lerp_angle(camera.yaw, atan2(-direction.x, -direction.z), minf(1.0, delta * 8.0))


func _position_speech() -> void:
	panel_center.reset_size()
	var dimensions := panel_card.get_combined_minimum_size()
	var bottom := maxf(158.0, ui.size.y - dimensions.y - 58.0)
	if phase in [Phase.ARRIVAL, Phase.OFFER, Phase.DEFENSE, Phase.AFTERMATH, Phase.FINALE]:
		panel_center.position = Vector2((ui.size.x - dimensions.x) * 0.5, bottom)
		return
	var anchor := speech_anchor.global_position + Vector3.UP * speech_height
	var projected := camera.unproject_position(anchor) if not camera.is_position_behind(anchor) else Vector2(ui.size.x * 0.5, 210.0)
	# Keep dialogue in the middle columns, clear of the heat meter and minimap.
	var left := minf(260.0, maxf(12.0, (ui.size.x - dimensions.x) * 0.5))
	var right := maxf(left, ui.size.x - dimensions.x - left)
	panel_center.position = Vector2(clampf(projected.x - dimensions.x * 0.5, left, right),
		clampf(projected.y - dimensions.y - 10.0, 46.0, bottom))


func button(text_: String,callback: Callable,primary := false):
	var b = Book.button(text_,primary)
	var compact := (is_instance_valid(speech_anchor) or phase == Phase.DEFENSE) and not panel_reading
	b.add_theme_font_override("font", BANQUET_SERIF)
	b.add_theme_font_size_override("font_size", 17 if compact else 20)
	b.custom_minimum_size = Vector2(0, 36 if compact else 43)
	if compact:
		b.custom_minimum_size = Vector2(0, 36)
		var choice_skin := Book.style(Color(0.14, 0.10, 0.065, 0.83), Color(Book.GOLD, 0.48), 5)
		b.add_theme_stylebox_override("normal", choice_skin)
		b.add_theme_stylebox_override("hover", Book.style(Color(0.26, 0.19, 0.10, 0.90), Book.GOLD, 5))
		b.add_theme_stylebox_override("pressed", choice_skin)
	if callback.is_valid():
		b.pressed.connect(callback)
	actions.add_child(b)
	return b

func close_panel():
	player.visual_root.visible=true
	player.input_latch = true
	panel.hide()
	speech_anchor = null
	get_tree().paused=false
	player.process_mode=saved_player_mode
	camera.cinematic_locked=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED


func toggle_map():
	map_open=not map_open
	large_map.visible=map_open
	minimap.visible=not map_open
	if map_open:
		saved_player_mode=player.process_mode; player.process_mode=Node.PROCESS_MODE_DISABLED
		camera.cinematic_locked=true; overview.position=Vector3(0,95,-18); overview.rotation_degrees=Vector3(-90,0,0); overview.size=134; overview.current=true; Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		var roof=$Architecture.find_child("OrnateCeiling",true,false)
		if roof!=null:roof.visible=false
		council_arena.roof.hide()
	else:
		player.process_mode=saved_player_mode; camera.cinematic_locked=false; camera.current=true; Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		var roof=$Architecture.find_child("OrnateCeiling",true,false)
		if roof!=null:roof.visible=true
		council_arena.roof.show()

func _toggle_design_view():
	if panel.visible: close_panel()
	if map_open: toggle_map()
	design_view = not design_view
	var roof = $Architecture.find_child("OrnateCeiling", true, false)
	if roof != null: roof.visible = not design_view
	council_arena.roof.visible = not design_view
	if design_view:
		saved_player_mode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_DISABLED
		camera.cinematic_locked = true
		overview.position = Vector3(83, 115, 100)
		overview.look_at(Vector3(0, 0, -18))
		overview.size = 118
		overview.current = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		show_notice("F6 返回角色视角 · 已暂时隐藏拱顶以便查看整体布局。")
	else:
		player.process_mode = saved_player_mode
		camera.cinematic_locked = false
		camera.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED



func _ensure_inputs():
	for pair in [["move_forward",KEY_W],["move_back",KEY_S],["move_left",KEY_A],["move_right",KEY_D],["dodge",KEY_SHIFT],["jump",KEY_SPACE],["interact",KEY_F],["pause",KEY_ESCAPE],["side_skill_1",KEY_Q],["side_skill_2",KEY_E]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0]); var e=InputEventKey.new(); e.physical_keycode=pair[1]; InputMap.action_add_event(pair[0],e)
	for pair in [["basic_attack",MOUSE_BUTTON_LEFT],["main_skill",MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0]); var e=InputEventMouseButton.new(); e.button_index=pair[1]; InputMap.action_add_event(pair[0],e)

func _build_lighting():
	get_viewport().msaa_3d = Viewport.MSAA_2X
	var world = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a1715")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9baa2")
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	hall_environment = env
	world.environment = env
	add_child(world)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -30, 0)
	sun.light_color = Color("ffe0b5")
	sun.light_energy = 0.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110
	add_child(sun)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35, 140, 0)
	fill.light_color = Color("adbdcc")
	fill.light_energy = 0.16
	add_child(fill)
	for data in [[Vector3(0,6,-36) + CouncilArena.CORE_SHIFT,Color("ffc05b"),2.0,12],[Vector3(0,5,29),Color("efc591"),1.2,12],[Vector3(0,6,1),Color("ffc879"),1.6,18],[Vector3(0,6,-20),Color("ffcb82"),1.4,16],[Vector3(-23,4,20),Color("ffc785"),1.1,16],[Vector3(23,4,20),Color("f8bd69"),1.1,16],[Vector3(0,4,18),Color("f6ca95"),1.0,10]]:
		var lamp = OmniLight3D.new()
		lamp.position = data[0]
		lamp.light_color = data[1]
		lamp.light_energy = data[2]
		lamp.omni_range = data[3]
		add_child(lamp)
		if data[0].z == -36 + CouncilArena.CORE_SHIFT.z: core_light = lamp

func _show_player_status() -> bool:
	return not cinematic_active and not course_reveal_active and not panel.visible and not map_open and not design_view \
		and travel_menu.page.is_empty() and not get_tree().paused \
		and phase != Phase.ENDED


func _build_player_status(meter: Control) -> void:
	const HudStyle := preload("res://scripts/hud.gd")
	player_status_frame = PanelContainer.new()
	player_status_frame.name = "BanquetPlayerStatus"
	player_status_frame.position = Vector2(26, 23)
	player_status_frame.custom_minimum_size.x = 246
	player_status_frame.add_theme_stylebox_override("panel", HudStyle._snow_frame(Color("302019ea"), Color("c49464")))
	ui.add_child(player_status_frame)
	player_status_frame.minimum_size_changed.connect(player_status_frame.reset_size.call_deferred)
	player_status_stack = VBoxContainer.new()
	player_status_stack.add_theme_constant_override("separation", 8)
	player_status_frame.add_child(player_status_stack)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	player_status_stack.add_child(heading)
	heading.add_child(HudStyle.chapter_emblem_label("third", 21))
	heading.add_child(Book.label(RunState.player_name if RunState.has_profile() else "奶蛙", 18, Color("f4e8cc")))
	var rule := ColorRect.new()
	rule.color = Color("c79a7066")
	rule.custom_minimum_size.y = 1
	player_status_stack.add_child(rule)
	var life := VBoxContainer.new()
	life.add_theme_constant_override("separation", 4)
	player_status_stack.add_child(life)
	var row := HBoxContainer.new()
	life.add_child(row)
	var caption := Book.label("♥  生命", 15, Color("ffd9ce"))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	player_health_label = Book.label("", 13, Color("eec9c3"))
	row.add_child(player_health_label)
	player_health_bar = ProgressBar.new()
	player_health_bar.show_percentage = false
	player_health_bar.custom_minimum_size.y = 6
	player_health_bar.add_theme_stylebox_override("background", Book.style(Color("49313f"), Color("49313f"), 0))
	player_health_bar.add_theme_stylebox_override("fill", Book.style(Color("d88082"), Color("d88082"), 0))
	life.add_child(player_health_bar)
	meter.reparent(player_status_stack, false)
	meter.use_snow_row()
	player.pan_heat.attach_volcano_meter(player_status_stack)
	HudStyle.make_status_mouse_transparent(player_status_frame)
	player.health_changed.connect(_refresh_player_health)
	_refresh_player_health(player.health, player.max_health)


func _refresh_player_health(current: float, maximum: float) -> void:
	player_health_bar.max_value = maximum
	player_health_bar.value = clampf(current, 0.0, maximum)
	player_health_label.text = "%d / %d" % [ceili(maxf(current, 0.0)), roundi(maximum)]


func _layout_player_objective() -> void:
	if is_instance_valid(objective_hud) and is_instance_valid(player_status_frame):
		objective_hud.position = player_status_frame.position + Vector2(0, player_status_frame.size.y + 16.0)
		objective_hud.set_tracker_width(player_status_frame.size.x)


func _build_combat_hud() -> void:
	combat_hud = PanelContainer.new()
	combat_hud.add_theme_stylebox_override("panel", Book.style(Color(0.06, 0.083, 0.09, 0.89), Color(Book.GOLD, 0.38), 8))
	combat_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(combat_hud)
	combat_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	combat_hud.offset_left = -180
	combat_hud.offset_right = 180
	combat_hud.offset_top = 42
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	combat_hud.add_child(column)
	boss_health_bar = _combat_meter(column, "无餍之主 · 末席", 340.0, Color("ad5651"))
	core_pressure_bar = _combat_meter(column, "核心压力", 100.0, Color("e2b568"))
	defense_cue = Book.label("", 13, Book.CREAM)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	column.add_child(footer)
	defense_cue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defense_cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	defense_cue.custom_minimum_size.x = 220
	footer.add_child(defense_cue)
	combat_hud.hide()


func _combat_meter(column: VBoxContainer, name_: String, limit: float, tint: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	column.add_child(row)
	var caption := Book.label(name_, 13, Book.CREAM)
	caption.custom_minimum_size.x = 62
	row.add_child(caption)
	var bar := ProgressBar.new()
	bar.max_value = limit
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", Book.style(Color("25272b"), Color("46434a"), 0))
	bar.add_theme_stylebox_override("fill", Book.style(tint, tint.lightened(0.2), 0))
	row.add_child(bar)
	return bar


func _build_ui():
	var layer=CanvasLayer.new(); layer.layer=30; add_child(layer)
	ui=Control.new(); ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.mouse_filter=Control.MOUSE_FILTER_IGNORE; layer.add_child(ui)
	var theme_=Theme.new(); theme_.default_font_size=18; theme_.default_font=BANQUET_SERIF; ui.theme=theme_
	banquet_title_font = FontVariation.new()
	banquet_title_font.base_font = BANQUET_SERIF
	banquet_title_font.variation_embolden = 0.28
	const Banner := preload("res://scripts/location_banner.gd")
	Banner.new().announce(self, Banner.ThemeKind.BANQUET, "第三章 · 终宴大厅")
	journal = Story.card()
	journal.custom_minimum_size = Vector2(252, 0)
	ui.add_child(journal)
	journal.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	journal.offset_left = -278
	journal.offset_right = -26
	journal.offset_top = -148
	journal.offset_bottom = -58
	journal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	journal.hide()
	_build_combat_hud()
	magic_guide = preload("res://scripts/ch03_magic_guide.gd").new()
	magic_guide.name = "BanquetMagicGuide"
	magic_guide.setup(self)
	add_child(magic_guide)
	book_glow = OmniLight3D.new()
	book_glow.light_color = Color("efb54f")
	book_glow.omni_range = 3.4
	book_glow.light_energy = 0.0
	book_glow.position = points.book.position + Vector3(0, 1.6, 0)
	add_child(book_glow)
	var col=VBoxContainer.new(); col.add_theme_constant_override("separation",12); journal.add_child(col)
	col.add_child(Book.label("✧  料理手记",18,Book.GOLD))
	status=Book.paragraph("",17,Book.CREAM); status.custom_minimum_size.x=200; col.add_child(status)
	minimap=MapView.new(); minimap.hall=self; minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); minimap.offset_left=-286; minimap.offset_right=-26; minimap.offset_top=70; minimap.offset_bottom=356; ui.add_child(minimap)
	hint=Book.label("",21); hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); hint.offset_left=-440; hint.offset_right=440; hint.offset_top=-95; hint.offset_bottom=-55; hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; hint.add_theme_constant_override("outline_size",7); hint.add_theme_color_override("font_outline_color",Color("08121d")); ui.add_child(hint)
	var controls=Book.label("F 交互   G 引路   M 地图   Tab 背包",15,Book.MUTED); controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); controls.offset_left=-450; controls.offset_right=450; controls.offset_top=-40; controls.offset_bottom=-15; controls.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; ui.add_child(controls)
	notice=Book.paragraph("",17,Book.CREAM); notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); notice.offset_left=-330; notice.offset_right=330; notice.offset_top=145; notice.offset_bottom=195; notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; notice.add_theme_constant_override("outline_size",5); notice.add_theme_color_override("font_outline_color",Color("07151c")); ui.add_child(notice)
	large_map=MapView.new(); large_map.hall=self; large_map.set_anchors_and_offsets_preset(Control.PRESET_CENTER); large_map.offset_left=-310; large_map.offset_right=450; large_map.offset_top=-335; large_map.offset_bottom=335; ui.add_child(large_map); large_map.hide()
	panel=ColorRect.new(); panel.color=Color(0.015,0.03,0.05,0.78); panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.add_child(panel)
	panel_center = CenterContainer.new()
	panel_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(panel_center)
	panel_card = Story.card()
	panel_card.custom_minimum_size.x = 740
	panel_center.add_child(panel_card)
	modal_skin = Book.style(Color(0.105, 0.075, 0.049, 0.94), Color(Book.GOLD, 0.83), 24)
	speech_skin = Book.style(Color(0.105, 0.075, 0.049, 0.86), Color(Book.GOLD, 0.60), 14)
	panel_content = VBoxContainer.new()
	var content := panel_content
	panel_card.add_child(content)
	panel_title=Book.label("",28,Color("e9c888")); content.add_child(panel_title)
	panel_rule = Book.rule()
	content.add_child(panel_rule)
	var reading_row := HBoxContainer.new()
	reading_row.add_theme_constant_override("separation", 24)
	content.add_child(reading_row)
	panel_photo = TextureRect.new()
	panel_photo.name = "CoursePhoto"
	panel_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel_photo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_photo.hide()
	reading_row.add_child(panel_photo)
	panel_scroll = ScrollContainer.new()
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reading_row.add_child(panel_scroll)
	ui.resized.connect(_layout_course_photo)
	panel_body = Book.paragraph("", 23, Color("f7e8cc"))
	panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	panel_scroll.add_child(panel_body)
	actions=VBoxContainer.new(); actions.add_theme_constant_override("separation",8); content.add_child(actions)
	panel.hide()

# Cinematic story path: real-time cameras layered over the existing hall.
func _build_cinematic_props() -> void:
	# One extra place at the head of the table: never occupied by the player.
	reserved_chair = _build_banquet_chair()
	reserved_chair.name = "ReservedEmptySeat"
	add_child(reserved_chair)
	reserved_chair.position = Vector3(0,0,-11.05)
	reserved_chair.rotation.y = PI*0.5
	_round_detail(self,Vector3(0,TABLE_TOP+0.04,-9.4),Vector3(0.78,0.07,0.78),Color("eddbb7"),true)
	_box(self,Vector3(0.055,0.035,0.38),Vector3(0.49,TABLE_TOP+0.04,-9.4),Color("d8b97a"))
	_add_point("memory_box", "W-C073 手稿匣", Vector3(4.4,0,-11.5))
	story_memory_box = Node3D.new()
	add_child(story_memory_box)
	story_memory_box.position = points.memory_box.position
	_box(story_memory_box, Vector3(0.72,0.28,0.48), Vector3(0,0.18,0), Color("65452d"))
	_box(story_memory_box, Vector3(0.66,0.055,0.42), Vector3(0,0.35,0), Color("c9a770"))
	var tag := Label3D.new()
	tag.text = "W-C073"
	tag.font_size = 36
	tag.position = Vector3(0,0.54,0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	story_memory_box.add_child(tag)
	story_memory_box.hide()
	story_page = _box(self, Vector3(0.46,0.018,0.60), Vector3(1.0,TABLE_TOP+0.045,-8.7), Color("e7c57d"))
	story_page.hide()
	story_energy = Node3D.new()
	add_child(story_energy)
	for i in 9:
		var beam := _box(story_energy,Vector3(0.10,0.10,2.1),Vector3(0.20*sin(i),0.30,-i*2.0+5),Color("8363dc"))
		var mat := beam.material_override as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = Color("9269ff")
		mat.emission_energy_multiplier = 2.0
	story_energy.hide()
	life_line = Node3D.new()
	extraction_line = Node3D.new()
	for line in [life_line, extraction_line]:
		add_child(line)
		line.global_position = points.core.global_position
		var color := Color("71dfc3") if line == life_line else Color("b66bff")
		var side := -1.0 if line == life_line else 1.0
		for j in 4:
			var path_mesh := _box(line, Vector3(2.0,0.035,0.13),Vector3(side*(1.1+j*2.1),0.12,0.6),color)
			var material := path_mesh.material_override as StandardMaterial3D
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = 1.75
		line.hide()
	var rift_anchor := $Architecture/MainRift as Node3D
	for child in rift_anchor.get_children():
		if child is Node3D:
			child.hide()
	reality_rift = preload("res://scripts/reality_rift.gd").new()
	rift_anchor.add_child(reality_rift)
	_set_reality_rift(Vector3(0,4.1,-24), 0.20)


func _make_story_label() -> Label:
	var label := Label.new()
	label.add_theme_font_override("font",BANQUET_SERIF)
	label.add_theme_font_size_override("font_size",26)
	label.add_theme_color_override("font_color",Color("fff2d8"))
	label.add_theme_color_override("font_outline_color",Color("171020"))
	label.add_theme_constant_override("outline_size",8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -100
	label.offset_bottom = -44
	label.hide()
	return label


func battle_subtitle(speaker: String, line: String) -> void:
	if not is_instance_valid(story_subtitle):
		story_subtitle = _make_story_label()
	story_subtitle.text = speaker + "  「" + line + "」"
	story_subtitle.show()
	subtitle_time = 4.5


func _cinematic(shots: Array, title_: String, done: Callable) -> void:
	if cinematic_active:
		return
	cinematic_active = true
	cinematic_done = done
	cinematic_saved_mode = player.process_mode
	player.process_mode = Node.PROCESS_MODE_DISABLED
	camera.cinematic_locked = true
	hint.hide()
	minimap.hide()
	status.hide()
	if is_instance_valid(objective_hud): objective_hud.hide()
	combat_hud.hide()
	if not is_instance_valid(cinematic_camera):
		cinematic_camera = Camera3D.new()
		add_child(cinematic_camera)
		cinematic_camera.fov = 55
	if not shots.is_empty():
		cinematic_camera.global_position = shots[0][0]
		cinematic_camera.look_at(shots[0][1])
	cinematic_camera.current = true
	if not is_instance_valid(cinematic_label):
		cinematic_label = _make_story_label()
	cinematic_label.text = (title_ + "     " if not title_.is_empty() else "") + "F 跳过镜头"
	cinematic_label.show()
	cinematic_tween = create_tween()
	cinematic_tween.set_trans(Tween.TRANS_SINE)
	for shot in shots:
		var from: Vector3 = shot[0]
		var focus: Vector3 = shot[1]
		var duration: float = shot[2]
		cinematic_tween.tween_callback(func():
			cinematic_camera.global_position = from
			cinematic_camera.look_at(focus))
		cinematic_tween.tween_property(cinematic_camera,"global_position",from.lerp(focus,0.16),duration)
	cinematic_tween.tween_callback(_finish_cinematic)


func _finish_cinematic() -> void:
	if not cinematic_active:
		return
	cinematic_active = false
	flash_left = 0.0
	if is_instance_valid(story_flash):
		story_flash.hide()
	if intro_motion != null:
		intro_motion.kill()
		intro_motion = null
	if intro_walking:
		_stop_intro_walk()
	if cinematic_tween != null:
		cinematic_tween.kill()
	cinematic_label.hide()
	camera.current = true
	camera.initialized = false
	camera.cinematic_locked = false
	player.process_mode = cinematic_saved_mode
	player.input_latch = true
	minimap.visible = not seated
	status.show()
	_update_status()
	var done := cinematic_done
	cinematic_done = Callable()
	if done.is_valid():
		done.call()
	if is_instance_valid(objective_hud): objective_hud.refresh()



# In-place flashback: no scene switch, no progress reset and no change to the
# golden-recipe transaction. Original CG audio replaces the hall track briefly.
func play_last_seat_birth(done: Callable) -> void:
	if is_instance_valid(birth_cg_layer):
		return
	var stream := load("res://assets/cinematics/last_seat_birth.ogv") as VideoStream
	if stream == null:
		push_warning("Last Seat birth CG unavailable; continuing story.")
		done.call()
		return
	birth_cg_done = done
	birth_cg_finishing = false
	birth_cg_playing = false
	cinematic_active = true
	cinematic_saved_mode = player.process_mode
	player.velocity = Vector3.ZERO
	player.process_mode = Node.PROCESS_MODE_DISABLED
	camera.cinematic_locked = true
	hint.hide()
	minimap.hide()
	status.hide()
	if is_instance_valid(objective_hud): objective_hud.hide()
	birth_cg_saved_music = hall_music.volume_db
	_fade_hall_music(-60.0, 0.45)
	birth_cg_layer = CanvasLayer.new()
	birth_cg_layer.name = "LastSeatBirthCG"
	birth_cg_layer.layer = 100
	add_child(birth_cg_layer)
	birth_cg_root = ColorRect.new()
	birth_cg_root.color = Color.BLACK
	birth_cg_root.modulate.a = 0.0
	birth_cg_root.mouse_filter = Control.MOUSE_FILTER_STOP
	birth_cg_layer.add_child(birth_cg_root)
	birth_cg_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 16.0 / 9.0
	aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	birth_cg_root.add_child(aspect)
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	birth_cg_video = VideoStreamPlayer.new()
	birth_cg_video.expand = true
	birth_cg_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	birth_cg_video.stream = stream
	birth_cg_video.volume_db = -3.0
	aspect.add_child(birth_cg_video)
	birth_cg_video.hide()
	birth_cg_video.finished.connect(_finish_last_seat_birth)
	var skip := Button.new()
	skip.text = "F  跳过回忆"
	skip.focus_mode = Control.FOCUS_NONE
	skip.custom_minimum_size = Vector2(154, 42)
	birth_cg_root.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.position = Vector2(birth_cg_root.size.x - 178, 24)
	skip.offset_left = -178
	skip.offset_right = -24
	skip.offset_top = 24
	skip.offset_bottom = 66
	skip.hide()
	skip.pressed.connect(_finish_last_seat_birth)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var intro := create_tween()
	intro.tween_property(birth_cg_root, "modulate:a", 1.0, 0.45)
	await intro.finished
	if birth_cg_finishing or not is_instance_valid(birth_cg_video): return
	birth_cg_video.show()
	birth_cg_video.play()
	birth_cg_playing = true
	skip.show()
	# Missing/broken playback must not leave the investigation blocked.
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(birth_cg_video) and not birth_cg_finishing and birth_cg_video.stream_position < 0.05:
		_finish_last_seat_birth()
		return
	await get_tree().create_timer(18.0).timeout
	if is_instance_valid(birth_cg_video) and not birth_cg_finishing:
		_finish_last_seat_birth()


func _finish_last_seat_birth() -> void:
	if not is_instance_valid(birth_cg_layer) or birth_cg_finishing:
		return
	birth_cg_finishing = true
	birth_cg_playing = false
	var tail := create_tween().set_parallel(true)
	tail.tween_property(birth_cg_video, "modulate:a", 0.0, 0.25)
	tail.tween_property(birth_cg_video, "volume_db", -60.0, 0.25)
	await tail.finished
	birth_cg_video.stop()
	_fade_hall_music(birth_cg_saved_music, 0.7)
	var outro := create_tween()
	outro.tween_property(birth_cg_root, "modulate:a", 0.0, 0.45)
	await outro.finished
	birth_cg_layer.queue_free()
	birth_cg_layer = null
	birth_cg_root = null
	birth_cg_video = null
	cinematic_active = false
	player.process_mode = cinematic_saved_mode
	player.input_latch = true
	camera.cinematic_locked = false
	minimap.visible = not seated
	status.show()
	if is_instance_valid(objective_hud): objective_hud.refresh()
	var done := birth_cg_done
	birth_cg_done = Callable()
	if done.is_valid(): done.call()

func _opening_cinematic() -> void:
	if phase != Phase.ARRIVAL or opening_seen:
		return
	if not is_instance_valid(story_subtitle):
		story_subtitle = _make_story_label()
	boss.global_position = Vector3(0,0.1,-12.3)
	# The existing InteractionPoint is parented to FinalBoss; use a local offset, not a world position.
	boss.rotation.y = 0.0
	boss.model.rotation.y = 0.0
	boss.reset_physics_interpolation()
	points.final_boss.position = Vector3(3.7,0.0,3.5)
	points.final_boss.set_meta("title","与末席交谈")
	if not points.final_boss.has_node("Caption"):
		var caption := Label3D.new()
		caption.name = "Caption"
		caption.text = "末席"
		caption.font = BANQUET_SERIF
		caption.font_size = 40
		caption.outline_size = 8
		caption.position = Vector3(0,1.15,0)
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		caption.modulate = Color("ffe2ab")
		points.final_boss.add_child(caption)
		caption.hide()
	boss.reach_for_place_card()
	# Use the hall's original stone arch, no temporary door or disconnected door sound.
	player.global_position = Vector3(0,0.14,20.5)
	player.rotation.y = 0.0
	player.reset_physics_interpolation()
	boss.face_speaker(player)
	# All lids stay closed until the player reveals each memory.
	_fade_hall_music(-24.0,4.0)
	_cinematic([
		[Vector3(0,3.8,24.0), Vector3(0,1.9,13), 4.0],
		[Vector3(4.8,3.6,11.5), Vector3(0,1.0,-8), 3.0],
		[Vector3(4.0,3.0,-15.0), Vector3(0,4.1,-24.0), 2.0],
		[Vector3(6.5,3.6,-7.2), Vector3(0,2.8,-12.3), 4.0]
	], "", func():
		opening_seen = true
		player.global_position = INTRO_STOP
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		var direction: Vector3 = boss.global_position-player.global_position
		player.rotation.y = atan2(-direction.x,-direction.z)
		camera.yaw = player.rotation.y
		camera.pitch = -0.18
		camera.initialized = false
		boss.face_speaker(player)
		_refresh_nearest()
		_sync_guidance(0.0)
		hint.text = _nearby_prompt()
		hint.show()
		battle_subtitle("奶蛙","那扇门……外面好像就是现实世界。")
		_fade_hall_music(-18.0,2.0))
	# Camera takes over while the hero follows the unobstructed aisle around the table.
	intro_walking = true
	if player.hero_motion != null:
		intro_animation_mode = player.hero_motion.player.process_mode
		player.hero_motion.player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.hero_motion.update(2.2,player.move_speed,0.0,false)
	intro_motion = create_tween()
	intro_motion.tween_property(player,"position",Vector3(0,0.14,13.1),3.0)
	intro_motion.tween_callback(func(): player.rotation.y = -PI*0.5)
	intro_motion.tween_property(player,"position",Vector3(INTRO_STOP.x,0.14,13.1),1.4)
	intro_motion.tween_callback(func(): player.rotation.y = 0.0)
	intro_motion.tween_property(player,"position",INTRO_STOP,7.0)
	intro_motion.tween_callback(func():
		if player.hero_motion != null:
			player.hero_motion.update(0.0,player.move_speed,0.0,false)
		player.rotation.y = atan2(INTRO_STOP.x,INTRO_STOP.z - boss.global_position.z))


func _stop_intro_walk() -> void:
	intro_walking = false
	if player.hero_motion != null:
		player.hero_motion.update(0.0,player.move_speed,0.0,false)
		player.hero_motion.player.process_mode = intro_animation_mode

func _update_story_flash() -> void:
	if not is_instance_valid(story_flash):
		story_flash = TextureRect.new()
		story_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		story_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		story_flash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ui.add_child(story_flash)
		story_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if flash_left < 2.2 and flash_left > 1.4:
		story_flash.texture = preload("res://assets/cinematics/chapter1_entry_last.png")
		story_flash.show()
	elif flash_left < 1.3 and flash_left > 0.5:
		story_flash.texture = preload("res://ch02_shots/f_furnace.png")
		story_flash.show()
	else:
		story_flash.hide()


func _set_reality_rift(at: Vector3, strength: float) -> void:
	var anchor := $Architecture/MainRift as Node3D
	anchor.position = at
	anchor.scale = Vector3.ONE
	anchor.show()
	reality_rift.set_strength(strength)


func _close_story_panel_if_open() -> void:
	if panel.visible:
		close_panel()


func _refuse_transaction() -> void:
	final_from_shutdown = false
	life_supply_on = true
	core_stable = false
	_dialogue([["奶蛙","我不要。我不能为了自己想要的东西，让这里的人失去家园。"],["末席","一个年轻人，又能证明什么？他当年也是这么相信你们的。"],["末席","那我就亲自夺取核心。"]], func():
		show_panel("主核心记录", "残页配方有效，但没有完整的万能食谱。追寻黄金食谱的人被抽取魔力，用来维持末席与现实裂隙。保留生活线路，切断魔力抽取。")
		button("F  隔离魔力循环线路", func():
			core_stable = true
			extraction_on = false
			_refresh_core_lines()
			close_panel()
			_begin_story_battle(), true))

func _begin_story_battle() -> void:
	_get_up_or_close()
	for cover in dish_covers:
		if cover.has_meta("opened"): cover.hide()
	_dim_lights(3,true)
	_cinematic([
		[Vector3(5,3,-7),Vector3(0,1.4,-10),2.0]
	], "", _start_defense)


func _prepare_supports() -> void:
	story_supports.clear()
	if RunState.snow_core_use == "hearth" or RunState.ice_castle_keys_returned:
		story_supports.append(["肯德齐","奶蛙！我们还能撑一会儿！",0])
	if Ch02State.has("ch02.fuel_delivered") or Ch02State.has("ch02.helped_after") or Ch02State.get_flag("ch02.energy_branch","") == "stove":
		story_supports.append(["陶陶","备用线路接好了！",1])
	if RunState.has_item("_luck_milkfish_met") or RunState.has_item("snow_transport_manifest"):
		story_supports.append(["豆奶","听得到吗？别忘了回来的路！",2])
	if RunState.match_girl_stage == 3:
		story_supports.append(["卖火柴的小姑娘","我还留着最后一根火柴。",3])
	if not story_supports.is_empty():
		story_supports.append(["末席","他们为什么还愿意帮你？",4])
	story_support_clock = 3.0


func _tick_story_supports(delta: float) -> void:
	if story_supports.is_empty():
		return
	story_support_clock -= delta
	if story_support_clock > 0:
		return
	story_support_clock = 6.0
	var entry: Array = story_supports.pop_front()
	battle_subtitle(entry[0],entry[1])
	match entry[2]:
		0: player.heal(20.0)
		1: pressure = maxf(0.0,pressure-15.0)
		2: show_notice("安全区域 · 沿裂隙标记与凝固糖浆通过")
		3: player.pan_heat.adjust(25.0)
		4: pass


func _refresh_core_lines() -> void:
	if is_instance_valid(life_line): life_line.visible = life_supply_on
	if is_instance_valid(extraction_line): extraction_line.visible = extraction_on

func _move_host_to_core() -> void:
	# Set up the next encounter while the player is still at the distant press.
	# Stand in the open arena, outside the full core interaction radius.
	if host_waiting_at_core:
		return
	var core_at: Vector3 = points.core.global_position
	var left := core_at + Vector3(-7.5,0.1,8.5)
	var right := core_at + Vector3(7.5,0.1,8.5)
	var listener_at: Vector3 = player.global_position
	var destination := right if right.distance_squared_to(listener_at) > left.distance_squared_to(listener_at) else left
	boss.velocity = Vector3.ZERO
	boss.global_position = destination
	boss.reset_physics_interpolation()
	boss.face_speaker(player)
	host_waiting_at_core = true
