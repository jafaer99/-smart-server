extends Node
## Music, sounds and vibration in one place (autoload "Feedback"). Each can be
## turned off in the settings.

const DROP_MS := 20
const CLEAR_MS := 45
## Each chain level raises the clear sound by one semitone.
const PITCH_STEP := 1.0594631
## Quiet enough to stay behind the sounds.
const MUSIC_DB := -12.0
## Moving pieces happens all the time, so those two files are recorded very softly.
const SOUND_DB := {"pickup": 0.0, "drop": 0.0, "clear": 0.0, "game_over": 0.0}

var _players: Dictionary = {}
var _music: AudioStreamPlayer


func _ready() -> void:
	for sound: String in SOUND_DB:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/sounds/%s.wav" % sound)
		player.volume_db = SOUND_DB[sound]
		add_child(player)
		_players[sound] = player
	_music = AudioStreamPlayer.new()
	var stream: AudioStreamOggVorbis = load("res://assets/sounds/music.ogg")
	stream.loop = true
	_music.stream = stream
	_music.volume_db = MUSIC_DB
	add_child(_music)
	refresh_music()
	# Ads load after this node.
	(func() -> void: Ads.full_screen_changed.connect(func(open: bool) -> void: _music.stream_paused = open)).call_deferred()


## Starts or stops the music to match the setting.
func refresh_music() -> void:
	if Save.music_on != _music.playing:
		_music.playing = Save.music_on


func pickup() -> void:
	_play("pickup")


func drop() -> void:
	_play("drop")
	_vibrate(DROP_MS, 0.35)


func clear(chain: int) -> void:
	_play("clear", pow(PITCH_STEP, chain - 1))
	_vibrate(CLEAR_MS, 0.7)


func game_over() -> void:
	_play("game_over")


func _play(sound: String, pitch: float = 1.0) -> void:
	if Save.sound_on:
		var player: AudioStreamPlayer = _players[sound]
		player.pitch_scale = pitch
		player.play()


func _vibrate(milliseconds: int, strength: float) -> void:
	if Save.vibration_on:
		Input.vibrate_handheld(milliseconds, strength)
