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
@onready var workspace: SplitContainer = $Backdrop/Dialog/DialogContent/Workspace
@onready var minigame_overlay: ColorRect = $Backdrop/MinigameOverlay
@onready var minigame_card: PanelContainer = $Backdrop/MinigameOverlay/MinigameCard
@onready var minigame_injury: Label = $Backdrop/MinigameOverlay/MinigameCard/MinigameContent/MinigameInjury
@onready var minigame_item_icon: TextureRect = $Backdrop/MinigameOverlay/MinigameCard/MinigameContent/ProcedureIconCenter/ProcedureItemIcon
@onready var minigame_details: Label = $Backdrop/MinigameOverlay/MinigameCard/MinigameContent/MinigameDetails
@onready var minigame_start_button: Button = $Backdrop/MinigameOverlay/MinigameCard/MinigameContent/MinigameStartButton
@onready var minigame_back_button: Button = $Backdrop/MinigameOverlay/MinigameCard/MinigameContent/MinigameBackButton
@onready var analysis_panel: PanelContainer = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel
@onready var injury_title: Label = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/InjuryTitle
@onready var body_zone: Label = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/BodyZone
@onready var analysis_details: Label = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/Details
@onready var feedback_label: Label = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/Feedback
@onready var supplies_title: Label = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/SuppliesTitle
@onready var supplies_scroll: ScrollContainer = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/SuppliesScroll
@onready var supplies_list: VBoxContainer = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/SuppliesScroll/SuppliesList
@onready var cancel_treatment_button: Button = $Backdrop/Dialog/DialogContent/Workspace/AnalysisPanel/AnalysisContent/CancelTreatmentButton
@onready var body_view: PatientBodyView = $Backdrop/Dialog/DialogContent/Workspace/BodyStage/BodyStageContent/BodyView

var modal_open := false
var _patient: Casualty
var _inventory: Inventory
var _selected_item: ItemData
var _selected_injury_index := -1
var _minigame_started := false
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
	workspace.resized.connect(_update_workspace_layout)
	_update_workspace_layout()
	body_view.scan_completed.connect(_on_scan_completed)
	body_view.injury_selected.connect(_on_injury_selected)
	body_view.injury_targeted.connect(_on_injury_targeted)
	body_view.invalid_target_selected.connect(_on_invalid_target_selected)
	$Backdrop/Dialog/DialogContent/Header/CloseButton.pressed.connect(close_dialog)
	cancel_treatment_button.pressed.connect(_cancel_selected_item)
	minigame_start_button.pressed.connect(_start_bleeding_minigame)
	minigame_back_button.pressed.connect(_cancel_minigame_start)
	resized.connect(_update_minigame_layout)
	_update_minigame_layout()
	_on_rescue_clock_changed()


func setup(source: Inventory) -> void:
	_inventory = source
	if not _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.connect(_on_inventory_changed)


func open_examination(patient: Casualty) -> void:
	_patient = patient
	RescueClock.register_patient(patient.display_name, patient.injuries.size())
	_track_patient(patient)
	title_label.text = "Огляд: " + patient.display_name
	_selected_item = null
	_selected_injury_index = -1
	_minigame_started = false
	minigame_overlay.hide()
	body_view.reset_view()
	body_view.configure(patient.body_texture, patient.injuries, patient.get_discovered_flags(), patient.get_treated_flags())
	body_view.show()
	injury_title.text = "Первинний огляд"
	body_zone.text = "Оберіть ділянку"
	analysis_details.text = "Утримуйте ділянку тіла для огляду."
	feedback_label.text = ""
	analysis_panel.show()
	_refresh_supply_choices()
	backdrop.show()
	modal_open = true
	for index in range(patient.injuries.size()):
		if patient.is_injury_discovered(index):
			_reveal_rescue_timer()
			_show_injury_details(index)
			break


func close_dialog() -> void:
	body_view.set_treatment_mode(false)
	minigame_overlay.hide()
	backdrop.hide()
	modal_open = false
	_patient = null
	_selected_item = null
	_selected_injury_index = -1
	_minigame_started = false


func show_treatment_result(patient: Casualty, injury_index: int, succeeded: bool, message: String) -> void:
	if patient != _patient:
		return
	if succeeded:
		RescueClock.record_successful_treatment(injury_index, TREATMENT_TIME_BONUS)
		_show_injury_details(injury_index)
	feedback_label.add_theme_color_override("font_color", Color("a4aa8b") if succeeded else Color("bd8776"))
	feedback_label.text = message


func _on_scan_completed(injury_index: int) -> void:
	if not is_instance_valid(_patient):
		return
	if injury_index < 0 or _patient.get_injury(injury_index) == null:
		feedback_label.add_theme_color_override("font_color", Color("bd8776"))
		feedback_label.text = "Тут нічого помітного. Перевірте іншу ділянку."
		return
	_patient.discover_injury(injury_index)
	_reveal_rescue_timer()
	body_view.configure(_patient.body_texture, _patient.injuries, _patient.get_discovered_flags(), _patient.get_treated_flags())
	_show_injury_details(injury_index)


func _on_injury_selected(index: int) -> void:
	if not is_instance_valid(_patient):
		return
	_show_injury_details(index)


func _on_injury_targeted(index: int) -> void:
	if not is_instance_valid(_patient) or _selected_item == null:
		return
	if not _minigame_started:
		return
	if index != _selected_injury_index or not _patient.is_injury_discovered(index) or _patient.is_injury_treated(index):
		feedback_label.add_theme_color_override("font_color", Color("bd8776"))
		feedback_label.text = "Торкніться вибраної позначки ушкодження."
		return
	treatment_requested.emit(_patient, index, _selected_item)


func _on_invalid_target_selected() -> void:
	if _selected_item != null:
		feedback_label.add_theme_color_override("font_color", Color("bd8776"))
		feedback_label.text = "Торкніться позначеного ушкодження або скасуйте вибір предмета."


func _show_injury_details(index: int) -> void:
	if not is_instance_valid(_patient):
		return
	var injury := _patient.get_injury(index)
	if injury == null:
		return
	_selected_injury_index = index
	_selected_item = null
	_minigame_started = false
	body_view.set_selected_injury(index)
	body_view.set_treatment_mode(false)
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
		feedback_label.text = "Оберіть предмет, щоб підготувати процедуру."
	_refresh_supply_choices()


func _select_item(item: ItemData) -> void:
	if not is_instance_valid(_patient) or _selected_injury_index < 0 or _patient.is_injury_treated(_selected_injury_index):
		return
	if _inventory == null or not _inventory.items.has(item):
		feedback_label.text = "Цей предмет більше недоступний."
		_refresh_supply_choices()
		return
	var injury := _patient.get_injury(_selected_injury_index)
	if injury == null or not injury.accepts_item(item):
		_selected_item = null
		_minigame_started = false
		body_view.set_treatment_mode(false)
		feedback_label.add_theme_color_override("font_color", Color("bd8776"))
		feedback_label.text = "Цей предмет не підходить. Оберіть інший."
		_refresh_supply_choices()
		return
	_selected_item = item
	_minigame_started = false
	body_view.set_treatment_mode(false)
	feedback_label.add_theme_color_override("font_color", Color("b6ab87"))
	feedback_label.text = "Підготовлено: %s" % item.display_name
	minigame_injury.text = "%s · %s" % [injury.body_zone_label, injury.title]
	minigame_item_icon.texture = item.icon
	minigame_details.text = "%s готовий. Почніть процедуру, щоб перейти до етапу зупинки кровотечі." % item.display_name
	minigame_start_button.text = "Почати процедуру"
	minigame_back_button.text = "Назад до огляду"
	minigame_overlay.show()
	_refresh_supply_choices()


func _start_bleeding_minigame() -> void:
	if not is_instance_valid(_patient) or _selected_item == null or _selected_injury_index < 0:
		return
	_minigame_started = true
	minigame_overlay.hide()
	body_view.set_treatment_mode(true)
	feedback_label.add_theme_color_override("font_color", Color("bd8776"))
	feedback_label.text = "Зупинка кровотечі розпочалася. Торкніться вибраної позначки."


func _cancel_minigame_start() -> void:
	minigame_overlay.hide()
	_selected_item = null
	_minigame_started = false
	body_view.set_treatment_mode(false)
	feedback_label.text = "Предмет залишився у спорядженні."
	_refresh_supply_choices()


func _cancel_selected_item() -> void:
	_selected_item = null
	_minigame_started = false
	minigame_overlay.hide()
	body_view.set_treatment_mode(false)
	feedback_label.text = "Вибір предмета скасовано."
	_refresh_supply_choices()


func _refresh_supply_choices() -> void:
	for child in supplies_list.get_children():
		child.queue_free()
	var can_treat := is_instance_valid(_patient) and _selected_injury_index >= 0 and not _patient.is_injury_treated(_selected_injury_index)
	supplies_title.visible = can_treat
	supplies_scroll.visible = can_treat
	cancel_treatment_button.visible = can_treat and _selected_item != null
	if not can_treat or _inventory == null:
		return
	if _selected_item != null and not _inventory.items.has(_selected_item):
		_selected_item = null
		_minigame_started = false
		minigame_overlay.hide()
		body_view.set_treatment_mode(false)
		cancel_treatment_button.hide()
	for item in _inventory.items:
		if item == null:
			continue
		var item_button := Button.new()
		item_button.custom_minimum_size = Vector2(0.0, 52.0)
		item_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_button.text = ("✓ " if item == _selected_item else "") + item.display_name
		item_button.tooltip_text = item.display_name
		_style_supply_button(item_button, item == _selected_item)
		item_button.pressed.connect(_select_item.bind(item))
		supplies_list.add_child(item_button)
	if _inventory.items.is_empty():
		feedback_label.text = "Спорядження немає. Знайдіть предмети й поверніться до огляду."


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


func _update_workspace_layout() -> void:
	var viewport_size := get_viewport_rect().size
	var stacked := viewport_size.x < viewport_size.y or workspace.size.x < 700.0
	workspace.vertical = stacked
	workspace.split_offsets = PackedInt32Array([-70 if stacked else 120])


func _update_minigame_layout() -> void:
	var viewport_size := get_viewport_rect().size
	var portrait := viewport_size.x < viewport_size.y
	var card_width := minf(viewport_size.x * (0.92 if portrait else 0.74), viewport_size.x - 24.0)
	var target_height := 480.0 if portrait else clampf(viewport_size.y * 0.78, 380.0, 420.0)
	var card_height := minf(target_height, viewport_size.y - 24.0)
	minigame_card.anchor_left = 0.5
	minigame_card.anchor_right = 0.5
	minigame_card.anchor_top = 0.5
	minigame_card.anchor_bottom = 0.5
	minigame_card.offset_left = -card_width / 2.0
	minigame_card.offset_right = card_width / 2.0
	minigame_card.offset_top = -card_height / 2.0
	minigame_card.offset_bottom = card_height / 2.0


func _on_inventory_changed() -> void:
	_refresh_supply_choices()


func _reveal_rescue_timer() -> void:
	RescueClock.reveal_timer()
	rescue_timer.show()


func _on_rescue_clock_changed() -> void:
	rescue_timer.visible = RescueClock.timer_revealed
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
	get_tree().change_scene_to_file("res://scenes/victory.tscn")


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
	tasks_panel.visible = task_count > 0
