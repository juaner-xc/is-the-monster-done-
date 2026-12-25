extends TextureRect
## Original 40-frame GIF, converted to alpha sprites; preserves the source's 6/7 cs timing.
const FRAMES := "res://assets/ui/milkfish/milkfish_clean.png"
var _atlas := AtlasTexture.new()
var _elapsed := 0.0
var _ends: Array[float] = []
var _frame := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120,160)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_atlas.atlas = load(FRAMES)
	_atlas.filter_clip = true
	texture = _atlas
	var total := 0.0
	for i in 40:
		total += 0.06 if i % 3 == 1 else 0.07
		_ends.append(total)
	_set_frame(0)

func _process(delta: float) -> void:
	_elapsed = fposmod(_elapsed + delta, _ends.back())
	_set_frame(_ends.bsearch(_elapsed, false))

func _set_frame(index: int) -> void:
	_frame = clampi(index, 0, 39)
	_atlas.region = Rect2(Vector2(_frame % 8, floori(_frame / 8.0)) * Vector2(240,320), Vector2(240,320))
