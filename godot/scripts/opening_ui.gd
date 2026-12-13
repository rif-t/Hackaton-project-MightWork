extends CanvasLayer

@onready var info_btn: Button = $info_btn
@onready var panel_container: PanelContainer = $PanelContainer

var showed : bool = false

func _ready() -> void:
	panel_container.visible = false

func _on_info_btn_pressed() -> void:
	showed = !showed
	info_btn.text = "X" if showed else "i"
	panel_container.visible = showed
