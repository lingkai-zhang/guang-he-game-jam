class_name Block
extends MeshInstance3D

# 通用色块模板 (block.tscn)。用于地砖/矮墙/轴/翻面/出口基座。
# setup() 在运行时按关卡数据改尺寸与颜色; 模板本身在编辑器可改默认网格/材质。
var cur_alpha := 1.0

func setup(size: Vector3, color: Color, top_y: float = 0.0) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	mesh = bm
	# 让盒子顶面落在 top_y: 中心 = top_y - size.y/2
	position.y = top_y - size.y / 2.0
	set_color(color)


func set_color(color: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.82
	m.metallic = 0.02
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_BACK
	material_override = m


# 修复①遮挡淡出: 墙在玩家之前时降到 ~0.25 透明
func set_alpha(a: float) -> void:
	var m := material_override as StandardMaterial3D
	if m == null:
		return
	if a >= 0.999:
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			m.albedo_color.a = 1.0
	else:
		if m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.render_priority = 1
		m.albedo_color.a = a

# 平滑淡入淡出到目标 alpha (修复①每帧调用)
func fade_to(target: float, delta: float) -> void:
	if absf(cur_alpha - target) < 0.001:
		return
	cur_alpha = lerpf(cur_alpha, target, clampf(delta * 10.0, 0.0, 1.0))
	if absf(cur_alpha - target) < 0.01:
		cur_alpha = target
	set_alpha(cur_alpha)
