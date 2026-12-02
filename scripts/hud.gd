class_name Hud
extends CanvasLayer

# HUD: 用代码构建 Control 树 (可靠、可运行时检视), 结构挂在 maze.tscn 的 HUD 节点下。
# 顶栏 / 左侧(罗盘+统计) / 底部(D-pad+旋转+翻面) / toast / 五个 overlay。
# 通过信号把交互回传 main.gd。

signal start_pressed
signal next_pressed
signal replay_pressed
signal retry_pressed
signal levels_pressed
signal restart_pressed
signal hint_pressed
signal mute_pressed
signal again_pressed
signal level_selected(idx)
signal close_menu_pressed
signal dpad_pressed(dir_name)
signal rotate_pressed(dir)      # -1 CCW / +1 CW
signal flip_pressed

var root: Control
var _lv_name: Label
var _lv_obj: Label
var _compass: Array[Label] = []
var _shard_lbl: Label
var _move_lbl: Label
var _budget: ProgressBar
var _star_lbl: RichTextLabel
var _flip_lbl: Label
var _btn_ccw: Button
var _btn_cw: Button
var _btn_flip: Button
var _btn_mute: Button
var _toast: Label
var _toast_tw: Tween
var _title: Control
var _complete: Control
var _loss: Control
var _gameover: Control
var _menu: Control
var _cp_title: Label
var _cp_stars: Label
var _cp_shards: Label
var _cp_moves: Label
var _cp_rank: Label
var _cp_msg: Label
var _btn_next: Button
var _go_stars: Label
var _go_total: Label
var _menu_grid: GridContainer
var _hint_lbl: Label

const INK := Color("150d24")
const SURFACE := Color("2a1c42")
const SURFACE2 := Color("372654")
const TEXT := Color("f6ecd9")
const MUTED := Color("c0aed2")
const CREAM := Color("f6e7c9")
const AMBER := Color("f4a259")
const GOLD := Color("ffd76a")
const TEAL := Color("4fe3d0")
const RUBY := Color("ff5d73")
const LINE := Color(0.95, 0.63, 0.35, 0.28)

func _ready() -> void:
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_topbar()
	_build_left()
	_build_bottom()
	_build_toast()
	_build_overlays()

# ---------- helpers ----------
func _lbl(text: String, size: int, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 4)
	return l

func _btn(text: String, big := false, ghost := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 17 if big else 13)
	var sb := StyleBoxFlat.new()
	sb.bg_color = (SURFACE2 if not big else (Color("3a2a52") if ghost else AMBER))
	sb.set_corner_radius_all(12 if not big else 15)
	sb.set_content_margin_all(10 if not big else 14)
	sb.border_color = LINE
	sb.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", sb)
	var sh := StyleBoxFlat.new()
	sh.bg_color = (SURFACE2.lightened(0.1) if not big else (Color("4a3a62") if ghost else AMBER.lightened(0.15)))
	sh.set_corner_radius_all(12 if not big else 15)
	sh.set_content_margin_all(10 if not big else 14)
	sh.border_color = AMBER
	sh.set_border_width_all(1)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	var sd := StyleBoxFlat.new()
	sd.bg_color = SURFACE2.darkened(0.3)
	sd.set_corner_radius_all(12)
	sd.set_content_margin_all(10)
	b.add_theme_stylebox_override("disabled", sd)
	b.add_theme_color_override("font_color", TEXT if not big or ghost else Color("2a1608"))
	b.add_theme_color_override("font_hover_color", CREAM if not big else Color("2a1608"))
	b.add_theme_color_override("font_disabled_color", MUTED.darkened(0.3))
	return b

func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.2, 0.72)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(12)
	sb.border_color = LINE
	sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	return p

# ---------- top bar ----------
func _build_topbar() -> void:
	var bar := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK.r, INK.g, INK.b, 0.82)
	sb.set_content_margin_all(0)
	bar.add_theme_stylebox_override("panel", sb)
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 58.0
	root.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	bar.add_child(h)
	var hb := MarginContainer.new()
	hb.add_theme_constant_override("margin_left", 16)
	hb.add_theme_constant_override("margin_top", 10)
	h.add_child(hb)
	var brandv := VBoxContainer.new()
	hb.add_child(brandv)
	brandv.add_child(_lbl("旋径", 20, CREAM, true))
	brandv.add_child(_lbl("MONUMENT MAZE", 9, AMBER))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(mid)
	_lv_name = _lbl("—", 16, GOLD, true)
	_lv_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_lv_name)
	_lv_obj = _lbl("", 12, MUTED)
	_lv_obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_lv_obj)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	h.add_child(btns)
	var mr := MarginContainer.new()
	mr.add_theme_constant_override("margin_right", 16)
	mr.add_theme_constant_override("margin_top", 10)
	btns.add_child(mr)
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	mr.add_child(inner)
	var bh := _btn("提示"); bh.pressed.connect(func(): hint_pressed.emit())
	var bm := _btn("🔊 声音"); _btn_mute = bm; bm.pressed.connect(func(): mute_pressed.emit())
	var br := _btn("重开"); br.pressed.connect(func(): restart_pressed.emit())
	var bl := _btn("关卡"); bl.pressed.connect(func(): levels_pressed.emit())
	for b in [bh, bm, br, bl]:
		inner.add_child(b)

# ---------- left panel: compass + stats ----------
func _build_left() -> void:
	var wrap := VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	wrap.offset_left = 16.0
	wrap.offset_top = -110.0
	wrap.offset_right = 190.0
	wrap.offset_bottom = 130.0
	wrap.add_theme_constant_override("separation", 12)
	root.add_child(wrap)
	# compass
	var cp := _panel()
	wrap.add_child(cp)
	var cg := Control.new()
	cg.custom_minimum_size = Vector2(120, 120)
	cp.add_child(cg)
	var dirs := [["N", "↑", Vector2(41, 0)], ["E", "→", Vector2(82, 41)], ["S", "↓", Vector2(41, 82)], ["W", "←", Vector2(0, 41)]]
	for d in dirs:
		var l := _lbl(String(d[1]) + "\n" + String(d[0]), 12, MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(38, 38)
		l.position = d[2]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.05)
		sb.set_corner_radius_all(9)
		l.add_theme_stylebox_override("normal", sb)
		cg.add_child(l)
		_compass.append(l)
	var hub := ColorRect.new()
	hub.color = TEAL
	hub.custom_minimum_size = Vector2(16, 16)
	hub.position = Vector2(52, 52)
	cg.add_child(hub)
	# stats
	var sp := _panel()
	wrap.add_child(sp)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sp.add_child(sv)
	var r1 := HBoxContainer.new(); sv.add_child(r1)
	r1.add_child(_lbl("光屑", 12, MUTED))
	_shard_lbl = _lbl("0 / 0", 12, GOLD, true)
	_shard_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shard_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r1.add_child(_shard_lbl)
	var r2 := HBoxContainer.new(); sv.add_child(r2)
	r2.add_child(_lbl("步数", 12, MUTED))
	_move_lbl = _lbl("0 / 0", 12, CREAM, true)
	_move_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_move_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r2.add_child(_move_lbl)
	var r3 := HBoxContainer.new(); sv.add_child(r3)
	r3.add_child(_lbl("翻面", 12, MUTED))
	_flip_lbl = _lbl("—", 12, Color("ff7ad9"), true)
	_flip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r3.add_child(_flip_lbl)
	_budget = ProgressBar.new()
	_budget.custom_minimum_size = Vector2(0, 8)
	_budget.show_percentage = false
	_budget.max_value = 1.0
	var bgf := StyleBoxFlat.new(); bgf.bg_color = Color(1, 1, 1, 0.09); bgf.set_corner_radius_all(5)
	_budget.add_theme_stylebox_override("background", bgf)
	var fl := StyleBoxFlat.new(); fl.bg_color = TEAL; fl.set_corner_radius_all(5)
	_budget.add_theme_stylebox_override("fill", fl)
	sv.add_child(_budget)
	_star_lbl = RichTextLabel.new()
	_star_lbl.bbcode_enabled = true
	_star_lbl.fit_content = true
	_star_lbl.scroll_active = false
	_star_lbl.custom_minimum_size = Vector2(0, 22)
	_star_lbl.add_theme_font_size_override("normal_font_size", 16)
	sv.add_child(_star_lbl)

# ---------- bottom controls ----------
func _build_bottom() -> void:
	var wrap := HBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	wrap.offset_top = -104.0
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_theme_constant_override("separation", 26)
	root.add_child(wrap)
	# dpad
	var dp := GridContainer.new()
	dp.columns = 3
	wrap.add_child(dp)
	var nw := _btn("↖"); nw.custom_minimum_size = Vector2(46, 46); nw.pressed.connect(func(): dpad_pressed.emit("NW"))
	var ne := _btn("↗"); ne.custom_minimum_size = Vector2(46, 46); ne.pressed.connect(func(): dpad_pressed.emit("NE"))
	var sw := _btn("↙"); sw.custom_minimum_size = Vector2(46, 46); sw.pressed.connect(func(): dpad_pressed.emit("SW"))
	var se := _btn("↘"); se.custom_minimum_size = Vector2(46, 46); se.pressed.connect(func(): dpad_pressed.emit("SE"))
	var midc := _lbl("点击\n地砖", 10, MUTED); midc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; midc.custom_minimum_size = Vector2(46, 46)
	dp.add_child(nw); dp.add_child(Control.new()); dp.add_child(ne)
	dp.add_child(Control.new()); dp.add_child(midc); dp.add_child(Control.new())
	dp.add_child(sw); dp.add_child(Control.new()); dp.add_child(se)
	# rotate + flip
	var rw := VBoxContainer.new()
	rw.alignment = BoxContainer.ALIGNMENT_CENTER
	rw.add_theme_constant_override("separation", 8)
	wrap.add_child(rw)
	var rb := HBoxContainer.new()
	rb.add_theme_constant_override("separation", 10)
	rw.add_child(rb)
	_btn_ccw = _btn("↺ 左转"); _btn_ccw.custom_minimum_size = Vector2(96, 0); _btn_ccw.pressed.connect(func(): rotate_pressed.emit(-1))
	_btn_cw = _btn("↻ 右转"); _btn_cw.custom_minimum_size = Vector2(96, 0); _btn_cw.pressed.connect(func(): rotate_pressed.emit(1))
	rb.add_child(_btn_ccw); rb.add_child(_btn_cw)
	_btn_flip = _btn("⇅ 翻面"); _btn_flip.custom_minimum_size = Vector2(96, 0); _btn_flip.pressed.connect(func(): flip_pressed.emit())
	rw.add_child(_btn_flip)
	_hint_lbl = _lbl("走到发光的轴上转动地图 · F 翻面穿梭到另一侧（限次）", 11, MUTED)
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.custom_minimum_size = Vector2(230, 0)
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rw.add_child(_hint_lbl)

func _build_toast() -> void:
	_toast = _lbl("", 13, CREAM)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 96.0
	_toast.offset_left = -200.0
	_toast.offset_right = 200.0
	_toast.offset_bottom = 130.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.2, 0.94)
	sb.border_color = AMBER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	_toast.add_theme_stylebox_override("normal", sb)
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)

# ---------- overlays ----------
func _overlay_card() -> Array:
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.035, 0.1, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(center)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = SURFACE
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(28)
	sb.border_color = LINE
	sb.set_border_width_all(1)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(460, 0)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	ov.visible = false
	root.add_child(ov)
	return [ov, v]

func _build_overlays() -> void:
	# title
	var t := _overlay_card(); _title = t[0]
	var tv: VBoxContainer = t[1]
	var logo := _lbl("旋径", 50, GOLD, true); logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(logo)
	var sub := _lbl("MONUMENT MAZE · 旋转迷宫", 12, TEAL); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(sub)
	var desc := _lbl("一座漂浮在暮色里的等距迷宫。走到轴上把地图转向，让罗盘对准门的方向即可通行；按 F 可在限次内把整座岛翻到另一面，同一条小径在两面截然不同。收集光屑，抵达传送门。", 13, MUTED)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(420, 0)
	tv.add_child(desc)
	var bs := _btn("开始旅程", true); bs.pressed.connect(func(): start_pressed.emit())
	var bm := _btn("选择关卡", true, true); bm.pressed.connect(func(): levels_pressed.emit())
	var keys := _lbl("点击 行走 · 小键盘 7/9/1/3 斜向移动 · Q/E 旋转 · F 翻面 · R 重开 · H 提示 · M 静音 · 滚轮或 +/- 缩放", 11, MUTED)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for c in [bs, bm, keys]:
		tv.add_child(c)
	# complete
	var c := _overlay_card(); _complete = c[0]
	var cv: VBoxContainer = c[1]
	_cp_title = _lbl("关卡完成", 24, GOLD, true); _cp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cp_stars = _lbl("★★★", 44, Color(1, 1, 1, 0.18)); _cp_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_cp_title); cv.add_child(_cp_stars)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 22)
	cv.add_child(row)
	var mk := func(lab: String, l: Label) -> VBoxContainer:
		var vb := VBoxContainer.new(); vb.add_child(_lbl(lab, 12, MUTED)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(l); return vb
	_cp_shards = _lbl("0/0", 16, CREAM, true); _cp_moves = _lbl("0", 16, CREAM, true); _cp_rank = _lbl("—", 16, CREAM, true)
	row.add_child(mk.call("光屑", _cp_shards)); row.add_child(mk.call("步数", _cp_moves)); row.add_child(mk.call("评价", _cp_rank))
	_cp_msg = _lbl("", 13, MUTED); _cp_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _cp_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_cp_msg)
	_btn_next = _btn("下一关 →", true); _btn_next.pressed.connect(func(): next_pressed.emit())
	var brep := _btn("重玩本关", true, true); brep.pressed.connect(func(): replay_pressed.emit())
	cv.add_child(_btn_next); cv.add_child(brep)
	# loss
	var l := _overlay_card(); _loss = l[0]
	var lv: VBoxContainer = l[1]
	var lt := _lbl("迷路了", 24, RUBY, true); lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lm := _lbl("步数用尽，暮色吞没了小径。\n别急，再试一次——轴还在原处等你。", 13, MUTED)
	lm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(lt); lv.add_child(lm)
	var lr := _btn("重试本关", true); lr.pressed.connect(func(): retry_pressed.emit())
	var ll := _btn("选择关卡", true, true); ll.pressed.connect(func(): levels_pressed.emit())
	lv.add_child(lr); lv.add_child(ll)
	# gameover
	var g := _overlay_card(); _gameover = g[0]
	var gv: VBoxContainer = g[1]
	var gt := _lbl("旅程完成", 38, GOLD, true); gt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gs := _lbl("ALL PATHS TURNED HOME", 12, TEAL); gs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gv.add_child(gt); gv.add_child(gs)
	_go_stars = _lbl("★★★", 40, GOLD); _go_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gv.add_child(_go_stars)
	_go_total = _lbl("", 16, GOLD, true); _go_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gv.add_child(_go_total)
	var ga := _btn("再玩一次", true); ga.pressed.connect(func(): again_pressed.emit())
	var gl := _btn("选择关卡", true, true); gl.pressed.connect(func(): levels_pressed.emit())
	gv.add_child(ga); gv.add_child(gl)
	# menu
	var m := _overlay_card(); _menu = m[0]
	var mv: VBoxContainer = m[1]
	var mt := _lbl("选择关卡", 24, GOLD, true); mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(mt)
	_menu_grid = GridContainer.new(); _menu_grid.columns = 3; _menu_grid.add_theme_constant_override("h_separation", 12); _menu_grid.add_theme_constant_override("v_separation", 12)
	mv.add_child(_menu_grid)
	var mc := _btn("返回", true, true); mc.pressed.connect(func(): close_menu_pressed.emit())
	mv.add_child(mc)

# ---------- public API ----------
func set_level_info(idx: int, lvl_name: String, obj: String) -> void:
	_lv_name.text = "第%d关 · %s" % [idx + 1, lvl_name]
	_lv_obj.text = obj

func set_compass(orient: int) -> void:
	for i in 4:
		var on := i == orient
		_compass[i].modulate = (GOLD if on else Color(1, 1, 1, 0.55))

func set_stats(got: int, total: int, moves: int, budget: int, par: int) -> void:
	_shard_lbl.text = "%d / %d" % [got, total]
	_move_lbl.text = "%d / %d" % [moves, budget]
	var frac := clampf(1.0 - float(moves) / float(max(1, budget)), 0.0, 1.0)
	_budget.value = frac
	var fill := _budget.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = (Color(0.95, 0.4, 0.45) if frac < 0.28 else TEAL)
	var all := total > 0 and got == total
	var eff := moves <= par
	var pv := 1 + (1 if all else 0) + (1 if eff else 0)
	var bb := "[center]"
	for i in 3:
		bb += "[color=#ffd76a]★[/color]" if i < pv else "[color=#3a3148]★[/color]"
	bb += "[/center]"
	_star_lbl.text = bb

func set_rotate_enabled(can: bool) -> void:
	_btn_ccw.disabled = not can
	_btn_cw.disabled = not can

func set_flip(visible: bool, enabled: bool) -> void:
	_btn_flip.visible = visible
	_btn_flip.disabled = not enabled

func set_flips(left: int, max_flips: int) -> void:
	if max_flips <= 0:
		_flip_lbl.text = "—"
		return
	_flip_lbl.text = "%d / %d" % [left, max_flips]
	if left <= 0:
		_btn_flip.disabled = true

func toast(msg: String) -> void:
	_toast.text = msg
	if _toast_tw and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.0)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.3)

func hide_overlays() -> void:
	for ov in [_title, _complete, _loss, _gameover, _menu]:
		ov.visible = false

func show_title() -> void:
	hide_overlays(); _title.visible = true

func show_complete(idx: int, lvl_name: String, stars: int, got: int, total: int, moves: int, par: int, is_last: bool) -> void:
	hide_overlays()
	_cp_title.text = "「%s」 完成" % lvl_name
	_cp_stars.text = ""
	for i in 3:
		_cp_stars.text += "★"
	_cp_stars.add_theme_color_override("font_color", GOLD)
	_cp_shards.text = "%d/%d" % [got, total]
	_cp_moves.text = "%d / %d" % [moves, par]
	_cp_rank.text = "完美" if stars == 3 else ("很好" if stars == 2 else "通过")
	var all := total > 0 and got == total
	_cp_msg.text = "每一片光屑都收下了，路线干净利落。" if stars == 3 else ("还有光屑留在迷宫里——回来找找看？" if not all else "步数略多，试着规划更短的路线。")
	_btn_next.text = "查看结局 ✦" if is_last else "下一关 →"
	_complete.visible = true

func show_loss() -> void:
	hide_overlays(); _loss.visible = true

func show_gameover(total_stars: int, max_stars: int) -> void:
	hide_overlays()
	_go_stars.text = "★ ★ ★"
	_go_total.text = "总评价：%d / %d ★" % [total_stars, max_stars]
	_gameover.visible = true

func show_menu(levels: Array, unlocked: int, stars: Dictionary, cur_idx: int) -> void:
	hide_overlays()
	for ch in _menu_grid.get_children():
		ch.queue_free()
	for i in levels.size():
		var L: Dictionary = levels[i]
		var locked: bool = i > unlocked
		var st: int = stars.get(str(i), 0)
		var cell := _btn("", false, false)
		cell.custom_minimum_size = Vector2(120, 74)
		var starstr := ("★".repeat(st) + "☆".repeat(3 - st)) if not locked else "—"
		cell.text = "第%d关%s\n%s\n%s" % [i + 1, (" 🔒" if locked else ""), String(L["name"]), starstr]
		if locked:
			cell.disabled = true
		else:
			var idx := i
			cell.pressed.connect(func(): level_selected.emit(idx))
		_menu_grid.add_child(cell)
	_menu.visible = true
