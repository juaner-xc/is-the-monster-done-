extends SceneTree
class TestPlayer extends CharacterBody3D:
	var health := 100.0
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var player := TestPlayer.new()
	root.add_child(player)
	player.add_to_group("player")
	player.set_physics_process(true)
	var shop = load("res://scripts/town_curio_shop.gd").new()
	root.add_child(shop)
	var call_audio: AudioStreamPlayer3D = shop.get_node("ChestnutShopCall")
	shop._process(0.0)
	var shop_ok: bool = call_audio.playing and call_audio.stream.loop and call_audio.volume_db == 2.0 and call_audio.unit_size == 12.0
	var band = load("res://scenes/npcs/winds_of_the_coast.tscn").instantiate()
	root.add_child(band)
	band._update_music(1.0)
	var music: AudioStreamPlayer3D = band.get_node("BandMusic")
	var voice: AudioStreamPlayer3D = band.get_node("BandLeaderVoice")
	var near_ok := is_equal_approx(music.volume_db,-2.0) and is_equal_approx(voice.volume_db,3.0)
	band._update_approach_voice()
	band._update_music(0.1)
	var invite_ok := voice.playing and music.volume_db < -2.0
	band.play_performance_praise(100)
	var praise_ok: bool = voice.stream == band.PRAISE_VOICE and voice.playing
	print("SHOP=",shop_ok," BAND=",near_ok," INVITE=",invite_ok," PRAISE=",praise_ok)
	quit(0 if shop_ok and near_ok and invite_ok and praise_ok else 1)
