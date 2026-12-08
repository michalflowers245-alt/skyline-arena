class_name PbrMaterials
extends RefCounted

## Layered PBR: real albedo/normal/rough PNG sets + noise fallback.
## Textures kill the flat "colored cube" look on BoxMesh surfaces.

const PolishConfigScript = preload("res://scripts/render/polish_config.gd")

const TEX_ROOT := "res://assets/textures/"

static var _ready: bool = false
static var _tex_cache: Dictionary = {} ## path -> Texture2D
static var _mat_cache: Dictionary = {} ## key -> StandardMaterial3D
static var _noise_normal: Dictionary = {}
static var _noise_rough: Dictionary = {}


static func warm_cache() -> void:
	if _ready:
		return
	for kind in ["concrete", "metal", "wood", "asphalt", "brick", "grass"]:
		textured(kind, 2.0)
	for s in [1, 7, 11, 21]:
		_normal_noise(s, 0.11)
		_rough_noise(s, 0.07)
	_ready = true


static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t: Resource = load(path)
		if t is Texture2D:
			_tex_cache[path] = t
			return t
	# Runtime PNG fallback (before Godot import)
	if FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK:
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[path] = tex
			return tex
	return null


static func textured(kind: String, tiles_per_meter: float = 0.45, metal: float = -1.0) -> StandardMaterial3D:
	## kind: concrete | metal | wood | asphalt | brick | grass
	var key := "%s_%.3f_%.2f" % [kind, tiles_per_meter, metal]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var alb := _load_tex(TEX_ROOT + kind + "_albedo.png")
	var nrm := _load_tex(TEX_ROOT + kind + "_normal.png")
	var rgh := _load_tex(TEX_ROOT + kind + "_rough.png")
	if alb:
		m.albedo_texture = alb
		m.albedo_color = Color(1, 1, 1)
	else:
		m.albedo_color = Color(0.4, 0.4, 0.4)
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 1.0
	if rgh:
		m.roughness_texture = rgh
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
	match kind:
		"metal":
			m.metallic = 0.85 if metal < 0.0 else metal
			m.roughness = 0.35
		"wood":
			m.metallic = 0.0
		"grass":
			m.metallic = 0.0
		_:
			m.metallic = 0.05 if metal < 0.0 else metal
	# BoxMesh UV is 0..1 per face — scale by world meters approximation via uv1_scale
	m.uv1_scale = Vector3(tiles_per_meter, tiles_per_meter, tiles_per_meter)
	m.uv1_triplanar = true ## hides cube UV seams / stretching
	m.uv1_triplanar_sharpness = 4.0
	_mat_cache[key] = m
	return m


static func for_surface(surface: String, size: Vector3 = Vector3(2, 2, 2)) -> StandardMaterial3D:
	## Map surface meta → textured material; tile density from size.
	var span := maxf(size.x, maxf(size.y, size.z))
	var tiles := clampf(span * 0.55, 1.5, 28.0)
	match surface:
		"metal":
			return textured("metal", tiles * 0.35)
		"wood":
			return textured("wood", tiles * 0.4)
		"grass":
			return textured("grass", tiles * 0.5)
		"water":
			var g := glass(Color(0.3, 0.5, 0.6, 0.45))
			return g
		"brick":
			return textured("brick", tiles * 0.45)
		"asphalt":
			return textured("asphalt", tiles * 0.4)
		_:
			return textured("concrete", tiles * 0.4)


static func _normal_noise(seed: int, freq: float) -> NoiseTexture2D:
	var key := "%d_n_%.3f" % [seed, freq]
	if _noise_normal.has(key):
		return _noise_normal[key]
	var n := FastNoiseLite.new()
	n.seed = seed + 100
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 128 if PolishConfigScript.QUALITY_HIGH else 64
	t.height = t.width
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 4.5
	t.noise = n
	_noise_normal[key] = t
	return t


static func _rough_noise(seed: int, freq: float) -> NoiseTexture2D:
	var key := "%d_r_%.3f" % [seed, freq]
	if _noise_rough.has(key):
		return _noise_rough[key]
	var n := FastNoiseLite.new()
	n.seed = seed + 200
	n.frequency = freq
	var t := NoiseTexture2D.new()
	t.width = 64
	t.height = 64
	t.seamless = true
	t.noise = n
	_noise_rough[key] = t
	return t


static func _apply_maps(m: StandardMaterial3D, seed: int, normal_str: float = 0.55) -> void:
	if not PolishConfigScript.QUALITY_HIGH:
		return
	m.normal_enabled = true
	m.normal_texture = _normal_noise(seed, 0.12)
	m.normal_scale = normal_str
	m.roughness_texture = _rough_noise(seed, 0.08)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_scale = Vector3(2.5, 2.5, 2.5)


static func worn_surface(base: Color, metal: float = 0.05, rough: float = 0.7, seed: int = 1) -> StandardMaterial3D:
	## Prefer concrete textures; tint with modulate-like albedo.
	var m := textured("concrete", 3.0, metal)
	m = m.duplicate()
	m.albedo_color = base
	m.roughness = rough
	return m


static func metal_paint(base: Color, accent: Color = Color(0, 0, 0, 0), seed: int = 7) -> StandardMaterial3D:
	var m := textured("metal", 4.0)
	m = m.duplicate()
	m.albedo_color = base
	if accent.a > 0.01:
		m.emission_enabled = true
		m.emission = accent
		m.emission_energy_multiplier = 0.1
	return m


static func brushed_steel(base: Color = Color(0.28, 0.3, 0.32), seed: int = 11) -> StandardMaterial3D:
	var m := textured("metal", 5.0)
	m = m.duplicate()
	m.albedo_color = base
	return m


static func rubber(base: Color = Color(0.08, 0.08, 0.09), seed: int = 17) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.metallic = 0.02
	m.roughness = 0.92
	_apply_maps(m, seed, 0.35)
	return m


static func cloth(base: Color, seed: int = 21) -> StandardMaterial3D:
	## Grass/cloth: use grass set if greenish, else soft noise.
	if base.g > base.r and base.g > base.b:
		var m := textured("grass", 4.0)
		m = m.duplicate()
		m.albedo_color = base
		return m
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = base
	m2.metallic = 0.0
	m2.roughness = 0.88
	_apply_maps(m2, seed, 0.45)
	return m2


static func plastic(base: Color, seed: int = 29) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.metallic = 0.12
	m.roughness = 0.55
	_apply_maps(m, seed, 0.3)
	return m


static func rust(base: Color = Color(0.42, 0.22, 0.12), seed: int = 41) -> StandardMaterial3D:
	var m := textured("metal", 3.0)
	m = m.duplicate()
	m.albedo_color = base
	m.metallic = 0.35
	m.roughness = 0.85
	return m


static func glass(tint: Color = Color(0.55, 0.75, 0.85, 0.35)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = 0.05
	m.roughness = 0.08
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.refraction_enabled = true
	m.refraction_scale = 0.02
	return m
