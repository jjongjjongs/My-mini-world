extends SceneTree
## Headless gameplay test: godot --headless --fixed-fps 60 --script tests/smoke.gd

var failures := 0


func check(ok: bool, what: String) -> void:
	if ok:
		print("ok   ", what)
	else:
		failures += 1
		print("FAIL ", what)


func frames(n: int) -> void:
	for k in n:
		await process_frame


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	# Numbers.
	check(Num.fmt(0) == "0" and Num.fmt(999) == "999" and Num.fmt(1234) == "1,234", "small numbers")
	check(Num.fmt(12345) == "1.23만" and Num.fmt(123456) == "12.3만" and Num.fmt(1.0e8) == "1억", "만 and 억")
	check(Num.fmt(3.5e12) == "3.5조" and Num.fmt(1.0e60).contains("e"), "bigger units, then exponents")
	check(Num.duration(3725) == "1시간 2분" and Num.duration(65) == "1분 5초", "durations")

	# Costs and buying.
	var s := GameState.new()
	check(is_equal_approx(s.upgrade_cost("atk"), 5.0) and is_equal_approx(s.upgrade_cost("atk", 2), 5.0 + 5.0 * 1.07), "costs grow")
	s.gold = 100.0
	var n := s.upgrade_count("atk", -1)
	check(n > 1 and s.upgrade_cost("atk", n) <= 100.0 and s.upgrade_cost("atk", n + 1) > 100.0, "최대 buys as many as gold allows")
	check(s.buy_upgrade("atk", -1) and s.level("atk") == n and s.gold < s.upgrade_cost("atk"), "buying levels up and spends gold")
	check(not s.buy_upgrade("gold", 1), "cannot buy without gold")
	s.gold = 1.0e30
	s.buy_upgrade("spd", 100)
	check(s.level("spd") == 50 and s.upgrade_count("spd", 1) == 0, "attack speed stops at its top level")
	check(GameState.milestone(24) == 1.0 and GameState.milestone(25) == 2.0, "every 25 levels doubles")
	check(not s.buy_ally(4) and s.ally_open(0) and s.buy_ally(0), "allies join at their stage")
	check(GameState.monster_hp(10, true) == GameState.monster_hp(10) * 8.0, "bosses are tougher")
	check(GameState.land_of(1) == 0 and GameState.land_of(11) == 1 and GameState.land_of(41) == 0, "lands change every ten stages")
	check(GameState.loop_tint(5) == Color.WHITE and GameState.loop_tint(45) != Color.WHITE, "monsters change colour on the next round")

	# Bosses and drawn creatures.
	check(GameState.boss_of(5)[0] == "slime_king" and GameState.boss_of(35)[0] == "lava_golem", "each land has its boss")
	check(GameState.boss_of(40)[0] == "ashen_king_grey" and GameState.boss_of(80)[0] == "ashen_king_grey", "the Ashen King ends each round")
	var ids := ["dot", GameState.KING[0]]
	for a in GameState.ALLIES:
		ids.append(a[1])
	for l in GameState.LANDS:
		ids.append(l[2])
		ids.append_array(l[1])
	var drawn := true
	for id in ids:
		var sf := Sprites.frames(id)
		drawn = drawn and sf.has_animation("idle") and sf.has_animation("attack") and sf.get_frame_count("idle") >= 4
		drawn = drawn and (sf.has_animation("death") or sf.has_animation("defeat") or sf.has_animation("run"))
	check(drawn and ids.size() == 23, "all 23 creatures have their motions")
	for a in GameState.ALLIES:
		drawn = drawn and Sprites.portrait(a[1]) != null
	check(drawn and Sprites.portrait("frost_queen").get_width() == 64, "portraits")

	# The test coupon.
	var c := GameState.new()
	check(c.redeem("nope") == "없는 쿠폰이에요" and not c.unlimited, "a wrong coupon does nothing")
	c.redeem(" pixelking ")
	check(c.unlimited and c.gold == GameState.LOTS and c.gems == GameState.LOTS_GEMS, "the coupon fills gold and diamonds")
	check(c.buy_upgrade("atk", -1) and c.level("atk") > 100 and c.gold == GameState.LOTS, "and they never run out")
	var cc := GameState.new()
	cc.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(cc.unlimited and cc.gems == GameState.LOTS_GEMS, "the coupon is saved")
	c.redeem("PIXELKING")
	check(not c.unlimited and c.gold == 0.0, "the same coupon turns it off")

	# Updates: only Pixel Hero's releases count in the shared repository.
	var rel := [{"tag_name": "miniworld-v9.0.0"}, {"tag_name": "pixelhero-v0.1.0"},
		{"tag_name": "pixelhero-v0.3.0", "draft": true}, {"tag_name": "pixelhero-v0.2.0"}]
	check(Updater.newest(rel).get("tag_name") == "pixelhero-v0.2.0", "updates skip Mini World and drafts")
	check(Updater.newest([{"tag_name": "miniworld-v1.0.0"}]).is_empty(), "no Pixel Hero release, no update")

	# Save round trip.
	s.stage = 12
	s.best_stage = 14
	s.souls = 3
	var copy := GameState.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check(copy.stage == 12 and copy.best_stage == 14 and copy.souls == 3 and copy.level("spd") == 50 and copy.allies[0] == 1, "the save round-trips")

	# Away from the game.
	var away := GameState.new()
	away.stage = 10
	away.upgrades["atk"] = 30
	check(away.offline_gold(30.0) == 0.0 and away.offline_gold(3600.0) > 0.0, "gold while away (after a minute)")
	check(is_equal_approx(away.offline_gold(100000.0), away.offline_gold(GameState.OFFLINE_MAX)), "at most eight hours count")

	# Rebirth.
	var r := GameState.new()
	r.best_stage = 49
	check(r.rebirth_souls() == 0 and r.rebirth() == 0, "no rebirth before stage 50")
	r.best_stage = 60
	r.stage = 60
	r.gold = 5000.0
	r.upgrades["atk"] = 100
	var dmg_before := GameState.new().hero_hit()
	check(r.rebirth() == 8 and r.souls == 8 and r.stage == 1 and r.gold == 0.0 and r.level("atk") == 0, "rebirth gives souls and starts over")
	check(is_equal_approx(r.hero_hit(), dmg_before * 1.8) and is_equal_approx(r.gold_bonus(), 1.8), "souls make you stronger")

	# The fight.
	var path := ProjectSettings.globalize_path(GameState.PATH)
	DirAccess.remove_absolute(path)
	var main: Control = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(2)
	var st: GameState = main.state
	var b: Battle = main.battle
	check(st.stage == 1 and st.gold == 0.0 and main.popup == null, "a new game starts at stage 1")
	await frames(200)
	check(st.total_kills >= 1 and st.gold > 0.0, "the hero beats monsters and earns gold")
	st.upgrades["atk"] = 200
	var kills_before := st.total_kills
	for k in 3000:
		await process_frame
		if st.stage >= 3:
			break
	check(st.stage >= 3 and st.best_stage >= 3 and st.total_kills > kills_before + 10, "beating the boss moves to the next stage")
	# Tapping.
	st.upgrades["atk"] = 0
	b.free_enemy()
	await frames(80)
	var hp: float = b.enemy_hp
	check(b.enemy != null and b.tap() and b.enemy_hp < hp, "tapping hits the monster")
	# Allies shoot.
	st.allies[0] = 10
	var shot := false
	for k in 120:
		await process_frame
		if not b.shots.is_empty():
			shot = true
			break
	check(shot, "the archer shoots arrows")
	# Skills.
	st.best_stage = 1
	check(not b.use_skill("whirl") and not b.skill_open("rage"), "skills open with stages")
	st.best_stage = 40
	b.free_enemy()
	await frames(60)
	check(b.use_skill("rage") and b.active.rage > 0.0 and not b.use_skill("rage"), "a skill works, then waits")
	check(b.cooldowns.rage > 40.0, "its cool-down runs")
	# Losing to a boss.
	st.stage = 20
	st.kills = GameState.KILLS_PER_STAGE
	st.allies[0] = 0
	st.auto_boss = false
	b.free_enemy()
	await frames(60)
	check(b.enemy != null and b.enemy_boss and b.enemy_hp == GameState.monster_hp(20, true), "the tenth monster is a boss")
	b.boss_left = 0.01
	await frames(3)
	check(st.farming and st.kills == 0 and st.stage == 20, "losing to the boss keeps you on the stage")
	main.refresh_stage()
	check(main.boss_button.visible, "a button to try the boss again")
	await frames(120)
	check(st.kills <= GameState.KILLS_PER_STAGE and not b.enemy_boss, "no boss while farming")
	main.boss_button.pressed.emit()
	check(not st.farming and st.boss_next(), "trying again brings the boss")
	# The land changes with the stage.
	st.upgrades["atk"] = 2000
	st.stage = 10
	st.kills = GameState.KILLS_PER_STAGE
	b.free_enemy()
	for k in 600:
		await process_frame
		if st.stage == 11:
			break
	check(st.stage == 11 and b.land == 1, "after stage 10 the cave begins")

	# Menus.
	main.show_tab("hero")
	await frames(1)
	st.gold = 1.0e80
	main.refresh_rows()
	var row: Dictionary = main.rows[0]
	var lvl := st.level("atk")
	(row.buy as Button).pressed.emit()
	check(st.level("atk") == lvl + 1, "the 강화 button levels up")
	main.amount = 10
	main.show_tab("allies")
	await frames(1)
	var mage: int = st.allies[1]
	st.best_stage = 40
	main.refresh_rows()
	(main.rows[1].buy as Button).pressed.emit()
	check(st.allies[1] == mage + 10, "x10 hires ten levels at once")
	check((main.rows[4].buy as Button).disabled and main.rows[4].buy.text == "잠김", "allies not met yet are locked")
	main.show_tab("rebirth")
	st.best_stage = 70
	main.show_tab("rebirth")
	await frames(1)
	main.confirm_rebirth()
	check(main.popup != null, "rebirth asks first")
	var ok_button: Button = main.popup.find_children("*", "Button", true, false)[0]
	ok_button.pressed.emit()
	await frames(2)
	check(st.souls == 8 + int(floor(pow(6.0, 1.5))) - 8 and st.stage == 1 and main.popup == null, "rebirth from the menu")
	main.show_tab("info")
	await frames(1)
	check(main.content.get_child_count() > 0, "the info tab shows records")
	main.ask_coupon()
	var field: LineEdit = main.popup.find_children("*", "LineEdit", true, false)[0]
	field.text = "PIXELKING"
	(main.popup.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	await frames(2)
	check(st.unlimited and main.gold_label.text == "무한" and main.gem_label.text == "무한", "the coupon from the menu")
	st.redeem("PIXELKING")

	# Coming back later pays out.
	main.save_game()
	st.last_time -= 7200
	st.upgrades["atk"] = 50
	main.welcome_back()
	check(main.popup != null, "coming back shows what was earned")
	var gold_before: float = st.gold
	(main.popup.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	check(st.gold > gold_before, "and gives the gold")
	main.save_game()
	var loaded := GameState.load_or_new()
	check(loaded.souls == st.souls and loaded.level("atk") == 50, "the game is saved to disk")

	print("PASS: all checks" if failures == 0 else "FAILED: %d checks" % failures)
	quit(1 if failures > 0 else 0)
