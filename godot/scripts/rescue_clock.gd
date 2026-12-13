extends Node

signal changed
signal game_won
signal game_lost
signal start_that

const DEFAULT_RESCUE_TIME := 45.0
const DEFAULT_AMBULANCE_ARRIVAL_TIME := 60.0
const LEVEL_TIMINGS := {
	"res://scenes/first_level/level_1_0.tscn": {
		"rescue_time": 45.0,
		"ambulance_time": 60.0,
	}
}

var rescue_time_remaining := DEFAULT_RESCUE_TIME
var ambulance_time_remaining := DEFAULT_AMBULANCE_ARRIVAL_TIME
var timer_revealed := false
var game_finished := false
var body_analyzed := false
var ending_video_path := ""
var patient_name := "Постраждалий"
var injury_total := 0
var treated_injury_count := 0
var saved_time_remaining := 0.0
var _started := false
var _ambulance_arrived := false
var _treated_injury_ids: Array[String] = []

var started_that := false

func _process(delta: float) -> void:
	if not _started or game_finished or _ambulance_arrived:
		return
	rescue_time_remaining = maxf(0.0, rescue_time_remaining - delta)
	ambulance_time_remaining = maxf(0.0, ambulance_time_remaining - delta)
	changed.emit()
	if rescue_time_remaining <= 0.0:
		game_finished = true
		_ambulance_arrived = true
		ending_video_path = "res://assets/locations/location1/cut-scene/%s.ogv" % ("bad-ending" if body_analyzed else "AFK")
		game_lost.emit()
	elif rescue_time_remaining > ambulance_time_remaining:
		game_finished = true
		_ambulance_arrived = true
		saved_time_remaining = rescue_time_remaining
		ending_video_path = "res://assets/locations/location1/cut-scene/good-ending.ogv"
		game_won.emit()
	elif ambulance_time_remaining == 0.0:
		_ambulance_arrived = true


func start_new_run(level_path: String = "") -> void:
	OstPlayer.play()
	var timings: Dictionary = LEVEL_TIMINGS.get(level_path, {})
	rescue_time_remaining = timings.get("rescue_time", DEFAULT_RESCUE_TIME)
	ambulance_time_remaining = timings.get("ambulance_time", DEFAULT_AMBULANCE_ARRIVAL_TIME)
	timer_revealed = false
	game_finished = false
	body_analyzed = false
	ending_video_path = ""
	patient_name = "Постраждалий"
	injury_total = 0
	treated_injury_count = 0
	saved_time_remaining = 0.0
	_treated_injury_ids.clear()
	started_that = false
	_started = true
	_ambulance_arrived = false
	changed.emit()


func ensure_started() -> void:
	if not _started:
		start_new_run()


func abandon_mission() -> void:
	if game_finished:
		return
	game_finished = true
	_started = false
	_ambulance_arrived = true
	ending_video_path = "res://assets/locations/location1/cut-scene/leave.ogv"
	changed.emit()


func record_body_analysis() -> void:
	body_analyzed = true


func reveal_timer() -> void:
	timer_revealed = true
	if !started_that:
		OstPlayer.switch_play(1)
		started_that = true
	changed.emit()


func register_patient(new_patient_name: String, total_injuries: int) -> void:
	patient_name = new_patient_name
	injury_total = total_injuries


func record_successful_treatment(injury_index: int, seconds: float) -> void:
	OstPlayer.switch_off()
	var injury_id := "%s:%d" % [patient_name, injury_index]
	if _ambulance_arrived or rescue_time_remaining <= 0.0 or _treated_injury_ids.has(injury_id):
		return
	_treated_injury_ids.append(injury_id)
	treated_injury_count += 1
	rescue_time_remaining += seconds
	changed.emit()
