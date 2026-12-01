extends Control

@onready var menu_music: AudioStreamPlayer = $MenuMusic
@onready var ui_click: AudioStreamPlayer = $UIClick
var starting_game: bool = false
var playstation_enabled: bool = false

const SETTINGS_PATH := "user://settings.cfg"

func _ready() -> void:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		playstation_enabled = settings.get_value("controls", "playstation_enabled", false)
	_update_playstation_button()
	menu_music.finished.connect(_on_menu_music_finished)
	menu_music.play()

func _on_play_pressed() -> void:
	if starting_game:
		return
	starting_game = true
	ui_click.play()
	await get_tree().create_timer(0.16).timeout
	get_tree().change_scene_to_file("res://scenes/world.tscn")

func _on_controls_pressed() -> void:
	ui_click.play()
	$ControlsPanel.visible = not $ControlsPanel.visible

func _on_playstation_pressed() -> void:
	ui_click.play()
	playstation_enabled = not playstation_enabled
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	settings.set_value("controls", "playstation_enabled", playstation_enabled)
	settings.save(SETTINGS_PATH)
	_update_playstation_button()

func _update_playstation_button() -> void:
	$ButtonPanel/PlayStationButton.text = "PlayStation controller: %s" % ("ON" if playstation_enabled else "OFF")

func _on_menu_music_finished() -> void:
	menu_music.play()
