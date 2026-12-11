extends SceneTree
## Renders screenshots for the README:
## godot --path . --resolution 540x960 --script res://ci/screenshots.gd -- <out_dir>

var out := ""
var main: Control


func _initialize() -> void:
	call_deferred("run")


func shot(name: String) -> void:
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func wait(n: int) -> void:
	for k in n:
		await process_frame


## Starts a fresh screen at stage `stage` with the given team.
func play(stage: int, atk: int, allies: Array, kills := 4, last_time := 0) -> void:
	if main != null:
		main.queue_free()
		await process_frame
	var s := GameState.new()
	s.stage = stage
	s.best_stage = stage + 3
	s.kills = kills
	s.gold = 3.4 * pow(1.165, stage) * 40.0
	s.souls = 12 if stage > 30 else 0
	s.upgrades = {"atk": atk, "tap": atk / 3, "spd": mini(stage / 2, 50), "crit": mini(stage / 3, 45), "critd": stage / 4, "gold": stage / 3}
	s.allies = allies
	s.save()
	if last_time != 0:
		var d: Dictionary = s.to_dict()
		d.last_time = last_time
		FileAccess.open(GameState.PATH, FileAccess.WRITE).store_string(JSON.stringify(d))
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	await play(24, 60, [40, 30, 20, 0, 0])
	await wait(170)
	await shot("snow")
	await play(37, 30, [20, 10, 0, 0, 0], 10)
	main.show_tab("allies")
	await wait(100)
	main.battle.use_skill("rage")
	await wait(40)
	await shot("volcano_boss")
	await play(15, 40, [30, 20, 5, 0, 0])
	main.state.auto_skills = true
	await wait(110)
	await shot("cave")
	await play(62, 200, [120, 110, 100, 80, 40])
	main.show_tab("rebirth")
	await wait(100)
	await shot("rebirth")
	await play(45, 120, [60, 50, 40, 30, 0])
	var w: GameState = main.state
	w.weapons = {0: [3, 2], 1: [5, 1], 12: [4, 1], 13: [1, 0], 24: [2, 0], 26: [1, 3], 31: [2, 1], 38: [4, 2]}
	w.weapon = 38
	w.gems = 3200
	main.picked = 38
	main.show_tab("weapons")
	await wait(80)
	await shot("weapons")
	main.scroll.scroll_vertical = 330
	await wait(5)
	await shot("weapons_grid")
	main.weapon_popup(31)
	await wait(5)
	await shot("weapon_popup")
	main.close_popup()
	w.books = 23
	w.skill_levels = {"whirl": 3, "bolt": 4, "ice": 2}
	main.show_tab("skills")
	await wait(10)
	await shot("skills")
	w.allies = [1409, 1378, 1346, 1315, 0]
	w.upgrades["atk"] = 2019
	w.speed = 2
	main.show_tab("allies")
	await wait(10)
	await shot("big_numbers")
	w.speed = 1
	await play(8, 25, [12, 6, 0, 0, 0], 10)
	await wait(130)
	await shot("field_boss")
	await play(40, 60, [60, 50, 40, 30, 10], 10)
	main.state.redeem("PIXELKING")
	main.show_tab("info")
	await wait(140)
	await shot("king_coupon")
	await play(6, 12, [6, 2, 0, 0, 0], 3, int(Time.get_unix_time_from_system()) - 3 * 3600 - 720)
	await wait(60)
	await shot("away")
	quit()
