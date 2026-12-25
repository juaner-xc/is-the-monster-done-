extends Node
## One shared non-spatial voice player; keep working while a dialogue pauses the tree.
const VOICES := {
	"naiwa_wake": ["res://assets/Audio/Voice/Naiwa/wake.mp3", -5.0],
	"naiwa_first_fight": ["res://assets/Audio/Voice/Naiwa/first_fight.mp3", -5.0],
	"naiwa_hello": ["res://assets/Audio/Voice/Naiwa/hello.mp3", -6.0],
	"naiwa_chest": ["res://assets/Audio/Voice/Naiwa/chest.mp3", -6.0],
	"naiwa_dodge": ["res://assets/Audio/Voice/Naiwa/dodge.mp3", -8.0],
	"kendzi_wake": ["res://assets/Audio/Voice/Kendzi/first_meet.mp3", -8.0],
	"kendzi": ["res://assets/Audio/Voice/Kendzi/conversation.mp3", -8.0],
	"taotao": ["res://assets/Audio/Voice/Taotao/first_meet.mp3", -8.0],
	"milkfish": ["res://assets/Audio/Voice/DouNai/first_meet.mp3", -9.0],
	"dounai": ["res://assets/Audio/Voice/DouNai/conversation.mp3", -9.0],
	"match_girl": ["res://assets/Audio/Voice/MatchGirl/first_meet.mp3", -9.0],
	"taotao_collapse": ["res://assets/Audio/Voice/Taotao/collapse.mp3", -6.0],
}

var _player: AudioStreamPlayer
var _current_id := ""
var _reaction_streams: Dictionary = {}
var _dialogue_owner: Node
var _dialogue_speaker := ""
var _dialogue_spoken: Dictionary = {}
var _dialogue_clip := false

## Short character reactions belong to the currently displayed speaker, not to the interaction button.
func begin_dialogue(owner: Node) -> void:
	if _dialogue_clip:
		stop_voice()
	_dialogue_owner = owner
	_dialogue_speaker = ""
	_dialogue_spoken.clear()

func speak_line(owner: Node, speaker: String, specific_id := "") -> void:
	if _dialogue_owner != owner:
		begin_dialogue(owner)
	var normalized := "肯德齐" if speaker == "老人" else speaker
	if normalized != _dialogue_speaker:
		if _dialogue_clip:
			stop_voice()
		_dialogue_speaker = normalized
	var id: String = specific_id
	if id.is_empty():
		id = String({"肯德齐": "kendzi", "奶鱼": "milkfish", "豆奶": "dounai", "小女孩": "match_girl", "陶陶": "taotao"}.get(normalized, ""))
	if id.is_empty() or _dialogue_spoken.has(id):
		return
	# Each short reaction plays once per conversation; consecutive lines stay quiet.
	if not _play_clip(id):
		return
	_dialogue_clip = true
	_dialogue_spoken[id] = true
	# The wake line already serves as his greeting for this conversation.
	if id == "kendzi_wake":
		_dialogue_spoken["kendzi"] = true

func end_dialogue(owner: Node) -> void:
	if _dialogue_owner != owner:
		return
	if _dialogue_clip:
		stop_voice()
	_dialogue_owner = null
	_dialogue_speaker = ""
	_dialogue_spoken.clear()

func _play_clip(id: String) -> bool:
	if not VOICES.has(id) or not is_instance_valid(_player):
		return false
	var entry: Array = VOICES[id]
	var stream := load(String(entry[0])) as AudioStream
	if stream == null:
		return false
	_player.stop()
	_dialogue_clip = false
	_current_id = id
	_player.stream = stream
	_player.volume_db = float(entry[1])
	_player.pitch_scale = 1.0
	_player.play()
	return true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.name = "CharacterVoicePlayer"
	add_child(_player)
	for id in ["naiwa_chest", "naiwa_dodge"]:
		_reaction_streams[id] = load(String(VOICES[id][0])) as AudioStream

func play_once(id: String) -> void:
	if not VOICES.has(id) or RunState.character_voices_seen.has(id):
		return
	if not _play_clip(id):
		return
	RunState.character_voices_seen[id] = true
	RunState.save_progress()

## The goddess greets the player every time a new guide card appears.
## Unlike story reactions, this must not be gated by the saved voice history.
func play_milkfish_appearance() -> void:
	_play_clip("milkfish")

## Repeatable action reactions never interrupt dialogue or story lines.
func play_reaction(id: String) -> void:
	if is_instance_valid(_dialogue_owner) or not _reaction_streams.has(id):
		return
	if _player.playing and not (id == "naiwa_chest" and _current_id == "naiwa_dodge"):
		return
	var stream := _reaction_streams[id] as AudioStream
	if stream == null:
		return
	_player.stop()
	_current_id = id
	_player.stream = stream
	_player.volume_db = float(VOICES[id][1])
	_player.pitch_scale = 1.0
	_player.play()

func stop_voice() -> void:
	_dialogue_clip = false
	if is_instance_valid(_player):
		_player.stop()
