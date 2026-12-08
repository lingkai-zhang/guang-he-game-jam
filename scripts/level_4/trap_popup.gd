extends Control

@onready var title_label: Label = $Window/TitleBar/TitleLabel
@onready var body_label: Label = $Window/BodyLabel
@onready var close_label: Label = $Window/TitleBar/CloseLabel


func configure(popup_index: int, variant: int) -> void:
	title_label.text = "警告_%02d.exe" % popup_index
	close_label.text = "×"
	var messages := [
		"是否关闭？\n\nA（是）    B（否）",
		"系统检测到回头行为。\n是否关闭？\n\nA（是）    B（否）",
		"警告：继续前进存在风险。\n是否关闭？\n\nA（是）    B（否）",
	]
	body_label.text = messages[variant % messages.size()]


func dismiss(duration: float) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ZERO, duration)
	tween.tween_property(self, "modulate:a", 0.0, duration)
	await tween.finished
	queue_free()
