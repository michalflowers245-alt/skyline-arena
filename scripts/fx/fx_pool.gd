extends RefCounted

## Tiny MeshInstance3D pool to cut allocs during spray / deaths.
## Preload this script — avoid class_name parse-order issues.

static var _free: Array = []
const MAX_POOL := 48


static func acquire(scene: Node) -> MeshInstance3D:
	var mi: MeshInstance3D
	if not _free.is_empty():
		mi = _free.pop_back() as MeshInstance3D
	else:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mi.get_parent() != null:
		mi.get_parent().remove_child(mi)
	scene.add_child(mi)
	mi.visible = true
	mi.scale = Vector3.ONE
	return mi


static func release(mi: MeshInstance3D) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	mi.visible = false
	if mi.get_parent() != null:
		mi.get_parent().remove_child(mi)
	mi.material_override = null
	mi.scale = Vector3.ONE
	# Do not null mesh — headless renderer errors on null RID
	if _free.size() < MAX_POOL:
		_free.append(mi)
	else:
		mi.queue_free()


static func release_after(mi: MeshInstance3D, host: Node, delay: float) -> void:
	if host == null or mi == null or not is_instance_valid(host):
		return
	var tw := host.get_tree().create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): release(mi))
