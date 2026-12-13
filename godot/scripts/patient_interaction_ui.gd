class_name PatientInteractionUI
extends Control

signal treatment_requested(patient: Casualty, injury_index: int, item: ItemData)
signal game_won

const TREATMENT_TIME_BONUS := 30.0

@onready var tasks_panel: PanelContainer = $TasksPanel
@onready var tasks_list: VBoxContainer = $TasksPanel/TasksContent/TasksScroll/TasksList
@onready var rescue_timer: PanelContainer = $RescueTimer
@onready var rescue_time_label: Label = $RescueTimer/TimerContent/TimerValue
@onready var ambulance_time_label: Label = $RescueTimer/TimerContent/AmbulanceValue
@onready var victory_overlay: ColorRect = $VictoryOverlay
@onready var victory_message: Label = $VictoryOverlay/VictoryCard/VictoryContent/VictoryMessage
@onready var backdrop: ColorRect = $Backdrop
@onready var title_label: Label = $Backdrop/Dialog/DialogContent/Header/Title
@onready var minigame_overlay: ColorRect = $Backdrop/MinigameOverlay
@onready var bandage_minigame: BandageMinigame = $Backdrop/MinigameOverlay/BandageMinigame
@onready var analysis_panel: PanelContainer = $Backdrop/AnalysisPanel
@onready var injury_title: Label = $Backdrop/AnalysisPanel/AnalysisContent/InjuryTitle
@onready var body_zone: Label = $Backdrop/AnalysisPanel/AnalysisContent/BodyZone
@onready var analysis_details: Label = $Backdrop/AnalysisPanel/AnalysisContent/Details
@onready var feedback_label: Label = $Backdrop/AnalysisPanel/AnalysisContent/Feedback
@onready var supplies_title: Label = $Backdrop/AnalysisPanel/AnalysisContent/SuppliesTitle
@onready var supplies_scroll: ScrollContainer = $Backdrop/AnalysisPanel/AnalysisContent/SuppliesScroll
@onready var supplies_list: VBoxContainer = $Backdrop/AnalysisPanel/AnalysisContent/SuppliesScroll/SuppliesList
@onready var body_view: PatientBodyView = $Backdrop/Dialog/DialogContent/Workspace/BodyStage/BodyStageContent/BodyView
@onready var body_hint: Label = $Backdrop/Dialog/DialogContent/Workspace/BodyStage/BodyStageContent/BodyHint

var modal_open := false
var _patient: Casualty
var _inventory: Inventory
var _selected_item: ItemData
var _selected_injury_index := -1
var _tracked_patients: Array[Casualty] = []
var _game_finished := false


func _ready() -> void:
	backdrop.hide()
	tasks_panel.hide()
	rescue_timer.hide()
	victory_overlay.hide()
	analysis_panel.hide()
	RescueClock.ensure_started()
	RescueClock.changed.connect(_on_rescue_clock_changed)
	RescueClock.game_won.connect(_finish_game_successfully)
	RescueClock.game_lost.connect(_finish_game_unsuccessfully)
	body_view.scan_completed.connect(_on_scan_completed)
	body_view.injury_selected.connect(_on_injury_selected)
	bandage_minigame.finished.connect(_on_bandage_finished)
	bandage_minigame.cancel_requested.connect(_cancel_bandage_minigame)
	$Backdrop/Dialog/DialogContent/Header/CloseButton.pressed.connect(close_dialog)
	resized.connect(_update_analysis_layout)
	_update_analysis_layout()
	_on_rescue_clock_changed()


func setup(source: Inventory) -> void:
	_inventory = source
	if not _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.connect(_on_inventory_changed)


func open_examination(patient: Casualty) -> void:
	_patient = patient
	modal_open = true
	tasks_panel.hide()
	rescue_timer.hide()
	RescueClock.register_patient(patient.display_name, patient.injuries.size())
	_track_patient(patient)
	title_label.text = "Огляд: " + patient.display_name
	_selected_item = null
	_selected_injury_index = -1
	analysis_panel.hide()
	minigame_overlay.hide()
	body_view.reset_view()
	body_view.configure(patient.get_analysis_texture(), patient.injuries, patient.get_discovered_flags(), patient.get_treated_flags())
	body_view.show()
	body_hint.text = "Утримуйте ділянку для аналізу · перетягуйте модель для огляду"
	injury_title.text = "Первинний огляд"
	body_zone.text = "Оберіть ділянку"
	analysis_details.text = "Утримуйте ділянку тіла для огляду."
	feedback_label.text = ""
	_refresh_supply_choices()
	backdrop.show()
	_update_analysis_layout()
	for index in range(patient.injuries.size()):
		if patient.is_injury_discovered(index):
			_reveal_rescue_timer()
			_show_injury_details(index)
			break


func close_dialog() -> void:
	bandage_minigame.cancel()
	minigame_overlay.hide()
	backdrop.hide()
	modal_open = false
	_patient = null
	_selected_item = null
	_selected_injury_index = -1
	analysis_panel.hide()
	_refresh_tasks()
	_on_rescue_clock_changed()


func show_treatment_result(patient: Casualty, injury_index: int, succeeded: bool, message: String) -> void:
	if patient != _patient:
		return
	if succeeded:
		RescueClock.record_successful_treatment(injury_index, TREATMENT_TIME_BONUS)
		body_view.configure(patient.get_analysis_texture(), patient.injuries, patient.get_discovered_flags(), patient.get_treated_flags())
		_show_injury_details(injury_index)
	analysis_panel.show()
	feedback_label.add_theme_color_override("font_color", Color("a4aa8b") if succeeded else Color("bd8776"))
	feedback_label.text = message


func _on_scan_completed(injury_index: int) -> void:
	if not is_instance_valid(_patient):
		return
	if injury_index < 0 or _patient.get_injury(injury_index) == null:
		body_hint.text = "Тут нічого помітного. Перевірте іншу ділянку."
		feedback_label.add_theme_color_override("font_color", Color("bd8776"))
		feedback_label.text = "Тут нічого помітного. Перевірте іншу ділянку."
		return
	_patient.discover_injury(injury_index)
	RescueClock.record_body_analysis()
	_reveal_rescue_timer()
	body_view.configure(_patient.get_analysis_texture(), _patient.injuries, _patient.get_discovered_flags(), _patient.get_treated_flags())
	body_hint.text = "Ушкодження знайдено. Перетягніть модель, щоб оглянути її."
	_show_injury_details(injury_index)


func _on_injury_selected(index: int) -> void:
	if not is_instance_valid(_patient):
		return
	_show_injury_details(index)


func _show_injury_details(index: int) -> void:
	if not is_instance_valid(_patient):
		return
	var injury := _patient.get_injury(index)
	if injury == null:
		return
	_selected_injury_index = index
	_selected_item = null
	body_view.set_selected_injury(index)
	body_hint.text = "Знахідка: %s · перетягніть, щоб дослідити модель далі" % injury.title
	if _patient.is_injury_treated(index):
		injury_title.text = injury.title
		body_zone.text = injury.body_zone_label
		analysis_details.text = injury.description
		feedback_label.add_theme_color_override("font_color", Color("a4aa8b"))
		feedback_label.text = "Обробку завершено."
	else:
		injury_title.text = injury.title
		body_zone.text = injury.body_zone_label
		analysis_details.text = injury.description
		feedback_label.add_theme_color_override("font_color", Color("b6ab87"))
		feedback_label.text = "Оберіть предмет для зупинки кровотечі."
	analysis_panel.show()
	_refresh_supply_choices()


func _select_item(item: ItemData) -> void:
	if (
		not is_instance_valid(_patient)
		or _selected_injury_index < 0
		or not _patient.is_injury_discovered(_selected_injury_index)
		or _patient.is_injury_treated(_selected_injury_index)
	):
		return
	if _inventory == null or not _inventory.items.has(item):
		feedback_label.text = "Цей предмет більше недоступний."
		_refresh_supply_choices()
		return
	var injury := _patient.get_injury(_selected_injury_index)
	if injury == null or not injury.accepts_item(item):
		_selected_item = null
		feedback_label.add_theme_color_override("font_color", Color("bd8776"))
		feedback_label.text = "Цей предмет не підходить. Оберіть інший."
		_refresh_supply_choices()
		return
	_selected_item = item
	bandage_minigame.begin(item, injury)
	analysis_panel.hide()
	minigame_overlay.show()
	_refresh_supply_choices()


func _cancel_bandage_minigame() -> void:
	bandage_minigame.cancel()
	minigame_overlay.hide()
	_selected_item = null
	analysis_panel.show()
	feedback_label.add_theme_color_override("font_color", Color("b6ab87"))
	feedback_label.text = "Спробу скасовано. Предмет залишився у спорядженні."
	_refresh_supply_choices()


func _on_bandage_finished(succeeded: bool) -> void:
	var patient := _patient
	var injury_index := _selected_injury_index
	var item := _selected_item
	var failure_reason := bandage_minigame.failure_reason
	if not is_instance_valid(patient) or item == null:
		return
	_selected_item = null
	bandage_minigame.cancel()
	minigame_overlay.hide()
	analysis_panel.show()
	if succeeded:
		treatment_requested.emit(patient, injury_index, item)
		return
	if _inventory != null:
		_inventory.consume_item(item)
	feedback_label.add_theme_color_override("font_color", Color("bd8776"))
	_refresh_supply_choices()
	feedback_label.text = "Бинт закінчився: бракувало %s. Кровотечу не зупинено." % failure_reason


func _refresh_supply_choices() -> void:
	for child in supplies_list.get_children():
		child.queue_free()
	var can_treat := (
		is_instance_valid(_patient)
		and _selected_injury_index >= 0
		and _patient.is_injury_discovered(_selected_injury_index)
		and not _patient.is_injury_treated(_selected_injury_index)
	)
	var injury: PatientInjury = _patient.get_injury(_selected_injury_index) if can_treat else null
	supplies_title.visible = false
	supplies_scroll.visible = false
	if not can_treat or injury == null or _inventory == null:
		return
	if _selected_item != null and not _inventory.items.has(_selected_item):
		_selected_item = null
		minigame_overlay.hide()
		analysis_panel.show()
	var compatible_items: Array[ItemData] = []
	for item in _inventory.items:
		if item != null and injury.accepts_item(item):
			compatible_items.append(item)
	if compatible_items.is_empty():
		feedback_label.text = "Потрібен предмет: %s. Знайдіть його й поверніться до постраждалого." % injury.required_item_name
		return
	supplies_title.text = "Оберіть предмет"
	supplies_title.visible = true
	supplies_scroll.visible = true
	for item in compatible_items:
		var item_button := Button.new()
		item_button.custom_minimum_size = Vector2(0.0, 52.0)
		item_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_button.text = item.display_name
		item_button.tooltip_text = item.display_name
		_style_supply_button(item_button, false)
		item_button.pressed.connect(_select_item.bind(item))
		supplies_list.add_child(item_button)


func _style_supply_button(button: Button, selected: bool) -> void:
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color("ddd8c9"))
	button.add_theme_color_override("font_hover_color", Color("e8e2d3"))
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("39382e") if selected else Color("252824")
		if state == &"hover" or state == &"pressed":
			style.bg_color = Color("414033") if selected else Color("34372e")
		style.border_color = Color("716b51") if selected else Color("4b4a40")
		style.set_border_width_all(1)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)


func _update_analysis_layout() -> void:
	var panel_width := minf(maxf(0.0, size.x - 32.0), 620.0)
	analysis_panel.anchor_left = 0.5
	analysis_panel.anchor_right = 0.5
	analysis_panel.anchor_top = 1.0
	analysis_panel.anchor_bottom = 1.0
	analysis_panel.offset_left = -panel_width * 0.5
	analysis_panel.offset_right = panel_width * 0.5
	analysis_panel.offset_top = -232.0
	analysis_panel.offset_bottom = -16.0


func _on_inventory_changed() -> void:
	_refresh_supply_choices()


func _reveal_rescue_timer() -> void:
	RescueClock.reveal_timer()
	rescue_timer.visible = not modal_open


func _on_rescue_clock_changed() -> void:
	rescue_timer.visible = RescueClock.timer_revealed and not modal_open
	_update_rescue_timer()


func _update_rescue_timer() -> void:
	rescue_time_label.text = _format_time(RescueClock.rescue_time_remaining)
	ambulance_time_label.text = _format_time(RescueClock.ambulance_time_remaining)
	rescue_time_label.add_theme_color_override("font_color", Color("bd8776") if RescueClock.rescue_time_remaining <= 30.0 else Color("ddd8c9"))
	ambulance_time_label.add_theme_color_override("font_color", Color("ddd8c9"))


func _format_time(time_left: float) -> String:
	var total_seconds := ceili(time_left)
	return "%02d:%02d" % [total_seconds / 60, total_seconds % 60]


func _finish_game_successfully() -> void:
	if _game_finished:
		return
	_game_finished = true
	modal_open = true
	victory_overlay.show()
	game_won.emit()
	var wake_tween := create_tween()
	wake_tween.tween_property(victory_message, "modulate:a", 1.0, 1.0)
	await wake_tween.finished
	get_tree().change_scene_to_file("res://scenes/ending.tscn")


func _finish_game_unsuccessfully() -> void:
	if _game_finished:
		return
	_game_finished = true
	get_tree().change_scene_to_file("res://scenes/ending.tscn")


func _track_patient(patient: Casualty) -> void:
	if not _tracked_patients.has(patient):
		_tracked_patients.append(patient)
		patient.state_changed.connect(_refresh_tasks)
	_refresh_tasks()


func _refresh_tasks() -> void:
	for child in tasks_list.get_children():
		child.queue_free()
	var task_count := 0
	for patient in _tracked_patients:
		if not is_instance_valid(patient):
			continue
		for index in range(patient.injuries.size()):
			if not patient.is_injury_discovered(index) or patient.get_injury(index) == null:
				continue
			var injury := patient.get_injury(index)
			var task := Label.new()
			task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			task.add_theme_font_size_override("font_size", 16)
			task.add_theme_color_override("font_color", Color("e6dfcc"))
			if patient.is_injury_treated(index):
				task.text = "✓ %s — %s: виконано" % [patient.display_name, injury.title]
			else:
				task.text = "□ %s — %s\n%s" % [patient.display_name, injury.body_zone_label, injury.description]
			tasks_list.add_child(task)
			task_count += 1
	tasks_panel.visible = task_count > 0 and not modal_open
