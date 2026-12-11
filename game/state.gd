class_name GameState
extends RefCounted
## Everything about the run: gold, stage, upgrades, allies and souls, with the
## formulas for damage, costs and rewards. Saved to user://pixelhero_save.json.

const PATH := "user://pixelhero_save.json"
const KILLS_PER_STAGE := 10
const BOSS_TIME := 30.0
const OFFLINE_MAX := 8 * 3600.0
const REBIRTH_STAGE := 50

## Hero upgrades: id -> [name, icon, base cost, cost growth, max level (0: none), what it does]
const UPGRADES := {
	"atk": ["공격력", "i_atk", 5.0, 1.07, 0, "용사의 공격력"],
	"tap": ["탭 공격", "i_tap", 20.0, 1.12, 0, "화면을 톡 쳤을 때 피해"],
	"spd": ["공격 속도", "i_spd", 100.0, 1.5, 50, "1초에 휘두르는 횟수"],
	"crit": ["치명타 확률", "i_crit", 150.0, 1.4, 45, "치명타가 터질 확률"],
	"critd": ["치명타 피해", "i_critd", 300.0, 1.25, 0, "치명타일 때 피해 배수"],
	"gold": ["골드 획득", "i_gold", 120.0, 1.22, 0, "몬스터가 떨어뜨리는 골드"],
}
## Allies: [name, sprite, base cost, damage per second per level, stage it joins at, shot]
## The priest deals no damage but raises everyone's.
const ALLIES := [
	["궁수 리나", "rina", 50.0, 5.0, 1, "arrow"],
	["마법사 모모", "momo", 1000.0, 60.0, 5, "orb"],
	["도적 쥐똥", "jjidong", 20000.0, 700.0, 15, "dagger"],
	["사제 세라", "sera", 400000.0, 0.0, 30, "sparkle"],
	["용기사 레드", "red", 8000000.0, 120000.0, 50, "fire"],
]
const ALLY_GROWTH := 1.1
## Skills: id -> [name, icon, cooldown, how long it lasts, stage it opens at, what it does]
const SKILLS := {
	"whirl": ["회오리 베기", "i_whirl", 20.0, 0.0, 3, "공격력의 20배 피해"],
	"rage": ["분노", "i_rage", 45.0, 10.0, 10, "10초 동안 공격 속도 2배"],
	"rain": ["황금비", "i_rain", 60.0, 15.0, 20, "15초 동안 골드 3배"],
	"focus": ["집중", "i_focus", 50.0, 10.0, 35, "10초 동안 모든 공격이 치명타"],
}
## Lands, ten stages each: [name, monsters, boss sprite, boss name].
const LANDS := [
	["초록 들판", ["slime", "mushroom", "boar"], "slime_king", "말랑대왕"],
	["어둠 동굴", ["bat", "ghost", "skeleton"], "skeleton_foreman", "뼈다귀 감독"],
	["눈꽃 설원", ["snow_wolf", "ice_golem", "snowman"], "frost_queen", "서리 여왕"],
	["불꽃 화산", ["fire_imp", "magma_lizard", "fire_spirit"], "lava_golem", "용암 골렘"],
]
## The last stage of every round of the lands belongs to the Ashen King.
const KING := ["ashen_king_grey", "잿빛 왕 그레이"]
## Monsters that float above the ground.
const FLYING := ["bat", "ghost", "fire_spirit"]
## Typing this in 쿠폰 makes gold and diamonds endless (again: back to normal).
const COUPON_UNLIMITED := "PIXELKING"
const LOTS := 1.0e60
const LOTS_GEMS := 999999999

var gold := 0.0
var gems := 0
## Endless gold and diamonds, from the test coupon.
var unlimited := false
var souls := 0
var stage := 1
var kills := 0
var best_stage := 1
## After losing to a boss: keep fighting this stage's monsters until the
## player tries the boss again (or auto-try is on).
var farming := false
var auto_boss := true
var auto_skills := false
var upgrades := {}
var allies := [0, 0, 0, 0, 0]
var rebirths := 0
var last_time := 0
var total_kills := 0
var total_gold := 0.0
var sound := true


func _init() -> void:
	for id in UPGRADES:
		upgrades[id] = 0


# ---------------------------------------------------------------- stats ---

static func milestone(level: int) -> float:
	## Every 25 levels doubles what a level gives.
	return pow(2.0, level / 25)


func level(id: String) -> int:
	return int(upgrades.get(id, 0))


func soul_bonus() -> float:
	return 1.0 + 0.1 * souls


func priest_bonus() -> float:
	var l: int = allies[3]
	return 1.0 + 0.05 * l * milestone(l)


func damage_bonus() -> float:
	return soul_bonus() * priest_bonus()


## One swing of the hero, before criticals.
func hero_hit() -> float:
	var l := level("atk")
	return (6.0 + 3.0 * l) * milestone(l) * damage_bonus()


func tap_hit() -> float:
	return hero_hit() * (1.0 + 0.4 * level("tap"))


func swings_per_sec() -> float:
	return 1.0 + 0.03 * level("spd")


func crit_chance() -> float:
	return 0.05 + 0.01 * level("crit")


func crit_mult() -> float:
	return 2.0 + 0.1 * level("critd")


func gold_bonus() -> float:
	return (1.0 + 0.1 * level("gold")) * soul_bonus()


func ally_dps(i: int) -> float:
	var l: int = allies[i]
	return float(ALLIES[i][3]) * l * milestone(l) * damage_bonus()


func hero_dps() -> float:
	return hero_hit() * swings_per_sec() * (1.0 + crit_chance() * (crit_mult() - 1.0))


func total_dps() -> float:
	var d := hero_dps()
	for i in ALLIES.size():
		d += ally_dps(i)
	return d


# --------------------------------------------------------------- stages ---

static func land_of(s: int) -> int:
	return ((s - 1) / 10) % LANDS.size()


## The painted background of stage `s`: the place of its boss.
static func backdrop(s: int) -> String:
	return "res://art/backgrounds/%s.png" % boss_of(s)[0]


## The boss at the end of stage `s`: [sprite, name].
static func boss_of(s: int) -> Array:
	if s % (10 * LANDS.size()) == 0:
		return KING
	var l: Array = LANDS[land_of(s)]
	return [l[2], l[3]]


## Monsters get a new colour each time the lands come round again.
static func loop_tint(s: int) -> Color:
	var loop := (s - 1) / (10 * LANDS.size())
	return Color.WHITE if loop == 0 else Color.from_hsv(fmod(loop * 0.23, 1.0), 0.35, 1.0)


static func monster_hp(s: int, boss := false) -> float:
	return 10.0 * pow(1.19, s - 1) * (8.0 if boss else 1.0)


static func monster_gold(s: int, boss := false) -> float:
	return (1.0 + 2.0 * pow(1.165, s - 1)) * (5.0 if boss else 1.0)


func boss_next() -> bool:
	return kills >= KILLS_PER_STAGE and not farming


# ---------------------------------------------------------------- costs ---

func upgrade_cost(id: String, n := 1) -> float:
	var u: Array = UPGRADES[id]
	return series(float(u[2]), float(u[3]), level(id), n)


func ally_cost(i: int, n := 1) -> float:
	return series(float(ALLIES[i][2]), ALLY_GROWTH, allies[i], n)


## Cost of `n` levels from level `l` when level k costs base·growth^k.
static func series(base: float, growth: float, l: int, n: int) -> float:
	return base * pow(growth, l) * (pow(growth, n) - 1.0) / (growth - 1.0)


## How many levels `gold` buys (at most `cap`, 0 for no cap).
static func affordable(base: float, growth: float, l: int, gold_: float, cap := 0) -> int:
	var first := base * pow(growth, l)
	if gold_ < first:
		return 0
	var n := int(floor(log(gold_ * (growth - 1.0) / first + 1.0) / log(growth)))
	# Guard against rounding at the edge.
	while n > 0 and series(base, growth, l, n) > gold_ * 1.000001:
		n -= 1
	return mini(n, cap) if cap > 0 else n


func upgrade_max(id: String) -> int:
	var u: Array = UPGRADES[id]
	return int(u[4])


## Levels to buy for the chosen amount (1, 10, 100, or -1 for as many as gold allows).
func upgrade_count(id: String, amount: int) -> int:
	var u: Array = UPGRADES[id]
	var left := upgrade_max(id) - level(id) if upgrade_max(id) > 0 else 1 << 30
	if amount > 0:
		return mini(amount, left)
	return maxi(1, affordable(float(u[2]), float(u[3]), level(id), gold, left)) if left > 0 else 0


func ally_count(i: int, amount: int) -> int:
	if amount > 0:
		return amount
	return maxi(1, affordable(float(ALLIES[i][2]), ALLY_GROWTH, allies[i], gold))


func buy_upgrade(id: String, amount := 1) -> bool:
	var n := upgrade_count(id, amount)
	if n <= 0:
		return false
	var cost := upgrade_cost(id, n)
	if cost > gold:
		return false
	gold -= cost
	upgrades[id] = level(id) + n
	top_up()
	return true


func ally_open(i: int) -> bool:
	return best_stage >= int(ALLIES[i][4])


func buy_ally(i: int, amount := 1) -> bool:
	if not ally_open(i):
		return false
	var n := ally_count(i, amount)
	var cost := ally_cost(i, n)
	if cost > gold:
		return false
	gold -= cost
	allies[i] += n
	top_up()
	return true


# --------------------------------------------------------------- coupon ---

## Uses a coupon code. Returns what happened, for the player to read.
func redeem(code: String) -> String:
	if code.strip_edges().to_upper() != COUPON_UNLIMITED:
		return "없는 쿠폰이에요"
	unlimited = not unlimited
	if unlimited:
		top_up()
		return "골드와 다이아가 무한이 됐어요!"
	gold = 0.0
	gems = 0
	return "무한 골드·다이아를 껐어요"


## Keeps the purse full while the coupon is on.
func top_up() -> void:
	if unlimited:
		gold = LOTS
		gems = LOTS_GEMS


# --------------------------------------------------------------- reward ---

func earn(amount: float) -> void:
	gold += amount
	total_gold += amount


## Souls a rebirth would give now.
func rebirth_souls() -> int:
	if best_stage < REBIRTH_STAGE:
		return 0
	return int(floor(pow((best_stage - 40) / 5.0, 1.5)))


## Starts over from stage 1 with the souls earned; souls make everything stronger.
func rebirth() -> int:
	var got := rebirth_souls()
	if got <= 0:
		return 0
	souls += got
	rebirths += 1
	gold = 0.0
	stage = 1
	kills = 0
	best_stage = 1
	farming = false
	for id in upgrades:
		upgrades[id] = 0
	allies = [0, 0, 0, 0, 0]
	top_up()
	return got


## Gold earned while away for `secs`: monsters of the current stage, at the
## pace the party kills them, but at most eight hours.
func offline_gold(secs: float) -> float:
	secs = minf(secs, OFFLINE_MAX)
	if secs < 60.0:
		return 0.0
	var per_kill := 1.4  # walking to the next monster
	var rate := minf(total_dps() / monster_hp(stage), 1.0 / per_kill)
	return rate * secs * monster_gold(stage) * gold_bonus()


# ----------------------------------------------------------------- save ---

func to_dict() -> Dictionary:
	return {
		"gold": gold, "gems": gems, "unlimited": unlimited, "souls": souls, "stage": stage, "kills": kills, "best_stage": best_stage,
		"farming": farming, "auto_boss": auto_boss, "auto_skills": auto_skills, "upgrades": upgrades,
		"allies": allies, "rebirths": rebirths, "last_time": last_time, "total_kills": total_kills,
		"total_gold": total_gold, "sound": sound,
	}


func from_dict(d: Dictionary) -> void:
	gold = float(d.get("gold", 0.0))
	gems = int(d.get("gems", 0))
	unlimited = bool(d.get("unlimited", false))
	souls = int(d.get("souls", 0))
	stage = maxi(1, int(d.get("stage", 1)))
	kills = clampi(int(d.get("kills", 0)), 0, KILLS_PER_STAGE)
	best_stage = maxi(stage, int(d.get("best_stage", 1)))
	farming = bool(d.get("farming", false))
	auto_boss = bool(d.get("auto_boss", true))
	auto_skills = bool(d.get("auto_skills", false))
	var u: Dictionary = d.get("upgrades", {})
	for id in UPGRADES:
		upgrades[id] = int(u.get(id, 0))
	var a: Array = d.get("allies", [])
	for i in ALLIES.size():
		allies[i] = int(a[i]) if i < a.size() else 0
	rebirths = int(d.get("rebirths", 0))
	last_time = int(d.get("last_time", 0))
	total_kills = int(d.get("total_kills", 0))
	total_gold = float(d.get("total_gold", 0.0))
	sound = bool(d.get("sound", true))


func save() -> void:
	last_time = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict()))


static func load_or_new() -> GameState:
	var s := GameState.new()
	if FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			s.from_dict(d)
	return s
