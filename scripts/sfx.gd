extends Node

## Lightweight one-shot sound helper. Callers ask for a named effect instead of
## wiring AudioStreamPlayers into every scene. World effects use a 2D player so
## they pan with the camera; UI and game-state effects stay screen-centered.
const SOUNDS := {
	"punch_swing": "res://assets/sound/Combat and Gore/swipe.wav",
	"hit": "res://assets/sound/Combat and Gore/punch.wav",
	"heavy_hit": "res://assets/sound/Combat and Gore/kick.wav",
	"enemy_death": "res://assets/sound/Combat and Gore/splat_quick.wav",
	"squelch": "res://assets/sound/Combat and Gore/squelching_1.wav",
	"bridge_plank": "res://assets/sound/Materials/wood_small_drop.wav",
	"bridge_splash": "res://assets/sound/Environment/water_splashing.wav",
	"barrel_break": "res://assets/sound/Materials/wood_small_hollow.wav",
	"fireball_launch": "res://assets/sound/Environment/fire_lighting.wav",
	"fireball_hit": "res://assets/sound/Environment/fire_lighting.wav",
	"pellet_launch": "res://assets/sound/Environment/water_drop_synthetic.wav",
	"pellet_hit": "res://assets/sound/Environment/water_drop_medium.wav",
	"orb_launch": "res://assets/sound/Other/whoosh_2.wav",
	"orb_hit": "res://assets/sound/Combat and Gore/crunch_splat.wav",
	"ice_pickup": "res://assets/sound/Items/gem_collect.wav",
	"reward_appear": "res://assets/sound/Musical Effects/vibraphone_chime_positive.wav",
	"fire_pickup": "res://assets/sound/Environment/fire_lighting.wav",
	"heart_collect": "res://assets/sound/Items/heart_collect.wav",
	"dash": "res://assets/sound/Other/whoosh_1.wav",
	"freeze": "res://assets/sound/Environment/ice_in_water.wav",
	"footstep_1": "res://assets/sound/Footsteps/foley_footstep_concrete_1.wav",
	"footstep_2": "res://assets/sound/Footsteps/foley_footstep_concrete_2.wav",
	"footstep_3": "res://assets/sound/Footsteps/foley_footstep_concrete_3.wav",
	"footstep_4": "res://assets/sound/Footsteps/foley_footstep_concrete_4.wav",
	"ui_select": "res://assets/sound/UI/select_1.wav",
	"ui_cancel": "res://assets/sound/UI/cancel.wav",
	"game_over": "res://assets/sound/Musical Effects/8_bit_defeated.wav",
	"boss_enrage": "res://assets/sound/Musical Effects/horror_sting.wav",
	"boss_death": "res://assets/sound/Musical Effects/8_bit_level_complete.wav",
}

## Prevents repeated effects in the same frame from stacking into a loud buzz.
const MIN_GAP_MSEC := 40

## Looping background tracks. Only one track plays at a time.
const MUSIC := {
	"default": "res://assets/sound/Environment/ambient_wind.wav",
}

const DEFAULT_MUSIC_VOLUME_DB := -18.0

var _streams: Dictionary = {}
var _last_played: Dictionary = {}
var _music_streams: Dictionary = {}
var _music_player: AudioStreamPlayer
var _music_name := ""
var _music_tween: Tween


func _ready() -> void:
	play_music()


## Starts a looping background track, fading it up from silence.
func play_music(
	name: String = "default",
	volume_db: float = DEFAULT_MUSIC_VOLUME_DB,
	fade_time: float = 2.0
) -> void:
	var stream := _get_music_stream(name)
	if stream == null:
		return

	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.name = "Music"
		# Keep playing under the paused game-over screen.
		_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_music_player)

	if _music_name == name and _music_player.playing:
		set_music_volume(volume_db, fade_time)
		return

	_music_name = name
	_music_player.stream = stream
	_music_player.volume_db = -60.0
	_music_player.play()
	set_music_volume(volume_db, fade_time)


## Fades the current track out and stops it.
func stop_music(fade_time: float = 1.0) -> void:
	_music_name = ""
	if _music_player == null or not _music_player.playing:
		return

	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(_music_player, "volume_db", -60.0, fade_time)
	_music_tween.tween_callback(_music_player.stop)


## Fades the background music to a new volume, e.g. to duck it during game over.
func set_music_volume(volume_db: float, fade_time: float = 1.0) -> void:
	if _music_player == null:
		return

	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()

	if fade_time <= 0.0:
		_music_player.volume_db = volume_db
		return

	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(_music_player, "volume_db", volume_db, fade_time)


func _get_music_stream(name: String) -> AudioStream:
	if _music_streams.has(name):
		return _music_streams[name]

	var path: String = MUSIC.get(name, "")
	if path.is_empty():
		push_error("Sfx: unknown music '%s'." % name)
		return null

	var base := load(path) as AudioStream
	if base == null:
		push_error("Sfx: could not load '%s'." % path)
		return null

	var stream: AudioStream = base
	# Imported WAVs are not looping by default. Duplicate so looping only
	# affects the music player, then loop the whole sample.
	var wav := base as AudioStreamWAV
	if wav != null:
		var looped := wav.duplicate() as AudioStreamWAV
		looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
		looped.loop_begin = 0
		looped.loop_end = int(round(looped.get_length() * looped.mix_rate))
		stream = looped

	_music_streams[name] = stream
	return stream


## Plays a named effect. Pass a world position to make it positional.
func play(
	name: String,
	world_position: Vector2 = Vector2.ZERO,
	volume_db: float = -4.0,
	pitch_scale: float = 1.0,
	positional: bool = false
) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_played.get(name, -10000) < MIN_GAP_MSEC:
		return
	_last_played[name] = now

	var stream := _get_stream(name)
	if stream == null:
		return

	# AudioStreamPlayer and AudioStreamPlayer2D are separate classes, so use a
	# generic Node reference and set their shared properties by name.
	var player: Node
	if positional:
		player = AudioStreamPlayer2D.new()
	else:
		player = AudioStreamPlayer.new()

	player.set("stream", stream)
	player.set("volume_db", volume_db)
	player.set("pitch_scale", pitch_scale)
	# Keep effects alive even while the game-over screen pauses the tree.
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)

	if positional:
		(player as AudioStreamPlayer2D).global_position = world_position

	player.connect("finished", player.queue_free)
	player.call("play")


func _get_stream(name: String) -> AudioStream:
	if _streams.has(name):
		return _streams[name]

	var path: String = SOUNDS.get(name, "")
	if path.is_empty():
		push_error("Sfx: unknown effect '%s'." % name)
		return null

	var stream := load(path) as AudioStream
	if stream == null:
		push_error("Sfx: could not load '%s'." % path)
		return null

	_streams[name] = stream
	return stream
