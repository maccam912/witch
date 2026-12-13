extends Node

# Trim by ear-friendly groups. The short cues vary considerably in source level.
const LEVEL := {
	"cast": -11, "ice": -5, "zap": -13, "blast": -9, "enemy": 5,
	"hit": -7, "find": 1, "bell": 0, "death": 5, "boss": -7,
	"ui": 9, "fly": 4, "title": 0, "wind": 6,
}
var players := {}
var recent := {}
var enabled := true
var ambience := ""
var audible := DisplayServer.get_name() != "headless"

func _ready() -> void:
	for cue in LEVEL:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/" + cue + ".mp3")
		player.volume_db = LEVEL[cue]
		player.max_polyphony = 2
		if cue in ["title", "wind"]:
			player.stream.loop = true
		add_child(player)
		players[cue] = player

func play(cue: String) -> void:
	if not audible or not enabled or not players.has(cue):
		return
	var now := Time.get_ticks_msec()
	if now - recent.get(cue, -1000) < (185 if cue == "blast" else 90):
		return
	recent[cue] = now
	var player: AudioStreamPlayer = players[cue]
	if cue in ["cast", "ice", "enemy", "zap", "blast", "fly"]:
		player.pitch_scale = randf_range(0.92, 1.12)
	player.play()

func scene(cue: String, on: bool) -> void:
	if enabled != on or cue != ambience:
		for player in players.values():
			if not on or player == players.get(ambience):
				player.stop()
		enabled = on
		ambience = cue
		if enabled and audible:
			players[cue].play()
