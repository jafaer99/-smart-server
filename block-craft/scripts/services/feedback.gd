class_name Feedback
extends Node
## Sounds and vibration in one place. The settings screen (Milestone 5) will
## change the two switches below.

const DROP_MS := 20
const CLEAR_MS := 45
## Each chain level raises the clear sound by one semitone.
const PITCH_STEP := 1.0594631

var sound_on: bool = true
var vibration_on: bool = true

var _players: Dictionary = {}


func _ready() -> void:
	for sound: String in ["pickup", "drop", "clear", "game_over"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/sounds/%s.wav" % sound)
		add_child(player)
		_players[sound] = player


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
	if sound_on:
		var player: AudioStreamPlayer = _players[sound]
		player.pitch_scale = pitch
		player.play()


func _vibrate(milliseconds: int, strength: float) -> void:
	if vibration_on:
		Input.vibrate_handheld(milliseconds, strength)
