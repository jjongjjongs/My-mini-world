class_name Errands
extends Node
## Small ways to earn coins around the village, looked after by main:
##   - townsfolk ask for something from a shop and pay well when you bring it,
##   - shells on the beach and four-leaf clovers in the grass to pick up and
##     sell at the variety shop,
##   - a present of coins in your mailbox once a day (more for every day in a row).

## What townsfolk ask for and what they pay when you bring it.
const REWARD := {"drink": 20, "bread": 20, "flowers": 35, "balloon": 30}
const ASK := {
	"drink": "목말라… 하늘 카페에서 음료 하나 사다 줄래?",
	"bread": "배고파… 빵집에서 빵 하나 사다 줄래?",
	"flowers": "꽃다발이 갖고 싶어! 꽃집에서 하나 사다 줄래?",
	"balloon": "풍선 하나만 갖다 줄래? 잡화점에 있어!",
}
const CALL := "저기… 부탁 하나 들어줄래?"
const THANKS := "와, 정말 고마워! 이거 받아!"
const MAX_REQUESTS := 2

## Things to pick up: name -> [coins at the shop, where it is found].
const FINDS := {
	"조개": [3, "beach"], "소라": [5, "beach"], "불가사리": [6, "beach"], "네잎클로버": [15, "grass"],
}
const MAX_BEACH := 8
const MAX_CLOVERS := 3

var main: Node
var rng := RandomNumberGenerator.new()
## Townsfolk name -> {kind, taken}: kept while the village is rebuilt.
var requests := {}
var request_timer := 8.0
## Things lying around: [{name, pos}]; their nodes live in the village.
var finds: Array = []
var find_nodes: Array[Node3D] = []
var find_timer := 0.0


func _init(main_: Node) -> void:
	main = main_
	rng.randomize()


func village() -> Village:
	return main.level as Village


# ---------------------------------------------------------- each place ---

## After going somewhere: put the requests back on the townsfolk and the
## shells back on the beach.
func arrived(where: String) -> void:
	find_nodes.clear()
	if where != "plaza":
		return
	for n: Townsfolk in main.npcs:
		var r: Dictionary = requests.get(n.nickname, {})
		n.set_request(r.get("kind", ""), r.get("taken", false))
	if finds.is_empty():
		for k in MAX_BEACH:
			add_find("beach")
		for k in MAX_CLOVERS:
			add_find("grass")
	for f in finds:
		find_nodes.append(make_find(f))
	update_mail()


func tick(delta: float) -> void:
	if main.place != "plaza":
		return
	request_timer -= delta
	if request_timer <= 0.0:
		request_timer = rng.randf_range(40.0, 80.0)
		new_request()
	# Picking things up: just walk over them.
	var p: Vector3 = main.player.global_position
	for i in range(finds.size() - 1, -1, -1):
		var at: Vector3 = finds[i].pos
		if Vector2(p.x - at.x, p.z - at.z).length() < 0.8 and absf(p.y - at.y) < 1.2:
			pick(i)
	find_timer -= delta
	if find_timer <= 0.0:
		find_timer = 20.0
		var beach := finds.filter(func(f): return FINDS[f.name][1] == "beach").size()
		var where := "beach" if beach < MAX_BEACH else ("grass" if finds.size() - beach < MAX_CLOVERS else "")
		if where != "":
			add_find(where)
			find_nodes.append(make_find(finds[-1]))


# ------------------------------------------------------------ requests ---

func new_request() -> void:
	if requests.size() >= MAX_REQUESTS or main.npcs.is_empty():
		return
	var free: Array = (main.npcs as Array).filter(func(n): return not requests.has(n.nickname))
	if free.is_empty():
		return
	var n: Townsfolk = free[rng.randi() % free.size()]
	var kinds := REWARD.keys()
	var kind: String = kinds[rng.randi() % kinds.size()]
	requests[n.nickname] = {"kind": kind, "taken": false}
	n.set_request(kind, false)
	n.say(CALL)


## Someone close by with a request: to hear it, or to hand over what they asked for.
func request_action() -> Dictionary:
	var best: Townsfolk = null
	var best_d := 2.4
	for n: Townsfolk in main.npcs:
		var d: float = n.global_position.distance_to(main.player.global_position)
		if n.request != "" and d < best_d:
			best = n
			best_d = d
	if best == null:
		return {}
	if not best.request_taken:
		return {"kind": "hear", "label": "%s의 부탁 듣기" % best.nickname, "who": best}
	if main.player.held_kind == best.request:
		return {"kind": "deliver", "label": "%s 건네주기" % Held.ITEMS[best.request][0], "who": best}
	return {}


func hear(n: Townsfolk) -> void:
	requests[n.nickname] = {"kind": n.request, "taken": true}
	n.set_request(n.request, true)
	n.face(main.player)
	n.say(ASK[n.request])
	main.hud.add_chat(n.nickname, ASK[n.request])
	main.hud.toast("부탁: %s에게 %s 갖다주기 (코인 %d)" % [n.nickname, Held.ITEMS[n.request][0], REWARD[n.request]], 3.0)
	update_quest()


func deliver(n: Townsfolk) -> void:
	var kind := n.request
	var reward: int = REWARD[kind]
	main.player.drop_held()
	n.hold(kind)
	n.set_request("", false)
	requests.erase(n.nickname)
	n.face(main.player)
	n.say(THANKS)
	n.play_emote("cheer")
	main.hud.add_chat(n.nickname, THANKS)
	main.save.coins += reward
	main.save.save()
	main.refresh_hud()
	main.hud.toast("부탁 완료! 코인 %d개를 받았어요" % reward, 3.0)
	update_quest()


func update_quest() -> void:
	var parts: Array[String] = []
	for name: String in requests:
		if requests[name].taken:
			parts.append("%s에게 %s" % [name, Held.ITEMS[requests[name].kind][0]])
	main.hud.set_quest("부탁: " + ", ".join(parts) if not parts.is_empty() else "")


# --------------------------------------------------------------- finds ---

func add_find(where: String) -> void:
	var names := FINDS.keys().filter(func(k): return FINDS[k][1] == where)
	var name: String = names[rng.randi() % names.size()]
	finds.append({"name": name, "pos": village().find_spot(where, rng)})


func make_find(f: Dictionary) -> Node3D:
	var n := Find.make(f.name)
	village().add_child(n)
	n.position = f.pos
	return n


func pick(i: int) -> void:
	var f: Dictionary = finds[i]
	finds.remove_at(i)
	for n in find_nodes:
		if is_instance_valid(n) and n.position.is_equal_approx(f.pos):
			n.queue_free()
	var bag: Dictionary = main.save.bag
	bag[f.name] = int(bag.get(f.name, 0)) + 1
	main.save.save()
	var total := 0
	for k in bag:
		total += int(bag[k])
	main.hud.toast("%s%s 주웠어요! (가방 %d개 · 잡화점에서 팔 수 있어요)" % [f.name, "를" if Fishing.ends_in_vowel(f.name) else "을", total], 2.5)


func bag_count() -> int:
	var total := 0
	for k in main.save.bag:
		total += int(main.save.bag[k])
	return total


func bag_value() -> int:
	var total := 0
	for k in main.save.bag:
		if FINDS.has(k):
			total += int(main.save.bag[k]) * int(FINDS[k][0])
	return total


func sell() -> void:
	var coins := bag_value()
	if coins <= 0:
		return
	main.save.coins += coins
	main.save.bag = {}
	main.save.save()
	main.refresh_hud()
	var shop := main.level as Shop
	if shop != null and shop.keeper != null:
		shop.keeper.say("와, 예쁘다! 잘 쓸게요~")
	main.hud.toast("주운 것을 팔아서 코인 %d개를 받았어요!" % coins, 3.0)


# ------------------------------------------------------------- mailbox ---

static func today() -> String:
	return Time.get_date_string_from_system()


static func day_before(date: String) -> String:
	var t := Time.get_unix_time_from_datetime_string(date)
	return Time.get_date_string_from_unix_time(t - 86400)


func mail_ready() -> bool:
	return main.save.last_claim != today()


func update_mail() -> void:
	var v := village()
	if v != null and v.mail_marker != null:
		v.mail_marker.visible = mail_ready()


## Opens the mailbox: coins once a day, a little more each day in a row.
func open_mail() -> void:
	if not mail_ready():
		return
	var s: SaveData = main.save
	s.streak = s.streak + 1 if s.last_claim == day_before(today()) else 1
	s.last_claim = today()
	var coins := 20 + 10 * mini(s.streak - 1, 6)
	s.coins += coins
	s.save()
	main.refresh_hud()
	main.player.play_emote("cheer")
	main.hud.toast("출석 %d일째! 우편함에 코인 %d개가 들어 있었어요" % [s.streak, coins], 3.5)
	update_mail()


## Labels and whether a place's spot is on offer right now.
func spot_ok(s: Dictionary) -> bool:
	match s.kind:
		"mail":
			return mail_ready()
		"sell":
			return bag_count() > 0
	return true


func spot_label(s: Dictionary) -> String:
	if s.kind == "sell":
		return "주운 것 팔기 · %d개 · 코인 %d" % [bag_count(), bag_value()]
	return s.label
