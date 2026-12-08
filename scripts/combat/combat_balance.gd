extends Object

## Central numbers — CS-inspired gunfight + hero mobility.

const HP_MAX := 100.0
const ARMOR_MAX := 100.0
const ARMOR_DEFAULT_ARENA := 100.0 ## kevlar + helmet durability
const DOWNED_DURATION := 0.0 ## CS-style: lethal = immediate eliminate
const HEAD_MULT := 4.0 ## CS hitgroup head
const BODY_MULT := 1.0
const USE_CS_ARMOR := true ## hp_dmg = raw * armor_pen while armored
const HEADSHOT_ALWAYS_LETHAL := true ## 爆头一枪死（含全甲）

const WALK_SPEED := 5.5
const SPRINT_SPEED := 8.5
const AIR_SPEED := 7.5
const JUMP_VELOCITY := 9.1
const GRAVITY := 32.0
const ACCEL_GROUND := 28.0
const DECEL_GROUND := 22.0
const ACCEL_BRAKE := 55.0
const AIR_CONTROL := 0.35
const SLIDE_SPEED := 10.0
const SLIDE_TIME := 1.0
const SLIDE_FRICTION := 6.5
const CLIMB_SPEED := 5.5
const CLIMB_MIN_H := 2.2
const CLIMB_MAX_H := 3.5
const MAX_GROUND_SPEED := 11.0
const MAX_AIR_SPEED := 14.0
const MAX_SLIDE_SPEED := 14.0

const JET_IMPULSE := 11.0
const JET_HOLD_THRUST := 18.0
const JET_HORIZ := 14.0
const GLIDE_GRAVITY_MULT := 0.28
const GLIDE_MIN_FALL := 6.0
const LAND_HARD_SPEED := 14.0
const HIT_STUN_TIME := 0.35
const SOFT_CEILING_Y := 28.0
const ARENA_HALF := 34.0
const WORLD_BOUNDS := 36.0
const BOUNDARY_WALL_H := 22.0

const ALLOW_AIR_FIRE := true
const AIM_SENS_MULT := 0.75

const JET_REGEN_DELAY := 0.35
const JET_AIR_REGEN := 4.0

## Death knockback (bot ragdoll-lite)
const KILL_KNOCK_HS := 14.0
const KILL_KNOCK_BODY := 9.0
const KILL_UP_HS := 6.5
const KILL_UP_BODY := 3.5
