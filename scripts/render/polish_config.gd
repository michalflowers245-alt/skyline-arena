class_name PolishConfig
extends RefCounted

## Visual / feel quality knobs + resource paths for the fidelity pass.
## Tweaked values stay here so builders and controllers share one source.

## 0=low 1=medium 2=high — set via apply_quality() at map load / menu
static var quality_tier: int = 2

const QUALITY_HIGH := true ## legacy master switch — prefer quality_tier

# --- Resource paths (gun samples already CC0) ---
const GUN_AUDIO_DIR := "res://assets/audio/guns/"
const GUN_AR := [
	"res://assets/audio/guns/ar_01.wav",
	"res://assets/audio/guns/ar_02.wav",
	"res://assets/audio/guns/ar_03.wav",
	"res://assets/audio/guns/ar_04.wav",
]
const GUN_M4 := [
	"res://assets/audio/guns/m4_01.wav",
	"res://assets/audio/guns/m4_02.wav",
	"res://assets/audio/guns/m4_03.wav",
	"res://assets/audio/guns/m4_04.wav",
]
const GUN_DMR := [
	"res://assets/audio/guns/dmr_01.wav",
	"res://assets/audio/guns/dmr_02.wav",
	"res://assets/audio/guns/dmr_03.wav",
]

# --- Rendering (overridden by apply_quality) ---
static var ENABLE_SSAO := true
static var ENABLE_FOG := true
static var ENABLE_VOLUMETRIC_FOG := false ## heavy on low GPU — off by default
static var ENABLE_GLOW := true
static var SHADOW_BLUR := 1.25
static var DECAL_MAX := 64
static var DECAL_LIFE := 18.0
static var SHADOW_SPLITS := 4 ## 2 on low

# --- Viewmodel / recoil feel multipliers by weapon id ---
const FEEL := {
	"ar": {"kick": 1.35, "sway": 1.15, "recover": 0.88, "bob": 1.05},
	"smg": {"kick": 0.85, "sway": 0.75, "recover": 1.15, "bob": 0.9},
	"dmr": {"kick": 1.85, "sway": 0.55, "recover": 0.7, "bob": 0.8},
}

# --- Surface meta keys on StaticBody3D ---
const META_SURFACE := "surface" ## "concrete" | "metal" | "wood" | "grass" | "water"


static func feel_for(weapon_id: String) -> Dictionary:
	return FEEL.get(weapon_id, FEEL["ar"])


static func apply_quality(tier: int = -1) -> void:
	## Call once at startup / when player changes graphics preset.
	if tier < 0:
		tier = quality_tier
	quality_tier = clampi(tier, 0, 2)
	match quality_tier:
		0: # Low — playable on integrated GPU
			ENABLE_SSAO = false
			ENABLE_FOG = false
			ENABLE_VOLUMETRIC_FOG = false
			ENABLE_GLOW = false
			SHADOW_BLUR = 0.6
			DECAL_MAX = 16
			DECAL_LIFE = 8.0
			SHADOW_SPLITS = 2
		1: # Medium
			ENABLE_SSAO = true
			ENABLE_FOG = true
			ENABLE_VOLUMETRIC_FOG = false
			ENABLE_GLOW = true
			SHADOW_BLUR = 1.0
			DECAL_MAX = 40
			DECAL_LIFE = 12.0
			SHADOW_SPLITS = 4
		_: # High
			ENABLE_SSAO = true
			ENABLE_FOG = true
			ENABLE_VOLUMETRIC_FOG = false
			ENABLE_GLOW = true
			SHADOW_BLUR = 1.25
			DECAL_MAX = 64
			DECAL_LIFE = 18.0
			SHADOW_SPLITS = 4


static func quality_label() -> String:
	match quality_tier:
		0:
			return "低"
		1:
			return "中"
		_:
			return "高"
