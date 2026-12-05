class_name Townsfolk
extends Resident
## An island resident: wanders, sits on benches, dances, greets people and
## answers chat with simple keyword replies.

const NAMES := ["모모", "토리", "새봄", "루루", "하리", "도담", "보리", "나래", "솔이", "구름", "다온", "별이"]
const IDLE_LINES := [
	"오늘 날씨 진짜 좋다~", "분수 소리 들으면 마음이 편해져", "코인 러시 해봤어? 재밌어!",
	"점프 챌린지 꼭대기 가봤어?", "집 꾸미는 거 너무 좋아", "누가 같이 춤출래?", "배고프다… 카페 갈까",
	"호수에서 낚시해 봤어?", "바닷가에서 물놀이하자!", "부표 있는 데까지 수영해 봤어?", "하늘 카페 딸기 라떼 맛있더라", "잡화점에서 풍선 샀어!", "바닷가에서 조개 주웠다!", "네잎클로버 찾으면 행운이래", "빵집 앞에만 가면 배고파져",
	"미니월드에 온 걸 환영해!", "꽃이 활짝 폈네", "나 오늘 새 옷 입었어!",
]
const REPLIES := [
	[["안녕", "하이", "hi", "hello", "반가"], ["안녕! 반가워 ✿", "안녕안녕~", "하이! 오늘 기분 어때?"]],
	[["이름", "누구"], ["나는 %s(이)야!", "%s라고 불러줘~"]],
	[["뭐해", "뭐 해", "심심"], ["그냥 산책 중이야", "광장 구경하고 있었어", "같이 놀래?", "바다에 발 담그러 갈래?"]],
	[["춤", "댄스", "dance"], ["좋아! 같이 추자 ♪", "음악 시작~!"]],
	[["예쁘", "귀엽", "멋지", "멋있"], ["헤헤 고마워!", "너도 진짜 귀여워!", "부끄럽다…"]],
	[["코인", "돈", "게임"], ["코인은 미니게임에서 모을 수 있어!", "놀이 구역 포털에서 코인 러시를 할 수 있어", "호수에서 물고기를 낚으면 코인을 받아!",
		"머리 위에 !가 뜬 친구 부탁을 들어주면 코인을 줘", "하늘 카페에서 아르바이트를 할 수 있대!", "우편함에 매일 선물이 온대"]],
	[["집", "가구"], ["주택가 우체통 있는 집이 네 집이야!", "가구는 집 안에서 꾸미기 버튼을 눌러봐"]],
	[["고마", "땡큐", "thank"], ["천만에~", "언제든지!"]],
	[["잘가", "바이", "bye", "안녕히"], ["또 봐!", "잘 가~ 다음에 또 놀자"]],
	[["ㅋㅋ", "ㅎㅎ", "lol"], ["ㅋㅋㅋ", "히히"]],
]

## Lines said by `notice`, listed here so their glyphs can be prepared early.
const GREETINGS := ["안녕! 처음 보는 얼굴이네", "%s 안녕~!", "어서 와, 미니월드야!"]

static var warmed := false

var rng := RandomNumberGenerator.new()
var target := Vector3.ZERO
## Points still to walk through on the way to `goal_pos`.
var path: Array[Vector3] = []
var state := "idle"
var timer := 0.0
var stuck := 0.0
var last_pos := Vector3.ZERO
var greeted := {}
## Something this resident has asked for ("" for nothing), and whether the
## player has heard the request; a mark floats over their head meanwhile.
var request := ""
var request_taken := false
var marker: Label3D


## Every character residents can say, plus their names.
static func all_text() -> String:
	var parts: Array = NAMES + IDLE_LINES + GREETINGS + Errands.ASK.values() + [Errands.CALL, Errands.THANKS, "!?"]
	for r in REPLIES:
		parts += r[1]
	return "".join(parts)


## Draws the glyphs of everything residents say into the font cache ahead of
## time, a few per frame, so a new speech bubble does not stall the frame
## while its Hangul glyphs are rasterised. Once per session.
static func warm_glyphs(tree: SceneTree) -> void:
	if warmed:
		return
	warmed = true
	var font := World.FONT as FontFile
	if font == null:
		return
	var seen := {}
	for ch in all_text():
		seen[ch.unicode_at(0)] = true
	var k := 0
	for code: int in seen:
		# Bubble text (36 px, outline 22) and name tags (40 px, outline 12).
		for size: Vector2i in [Vector2i(36, 0), Vector2i(36, 22), Vector2i(40, 0), Vector2i(40, 12)]:
			font.render_glyph(0, size, font.get_glyph_index(size.x, code, 0))
		k += 1
		if k % 6 == 0:
			await tree.process_frame


func setup_npc(w: World, seed_: int, name_: String) -> void:
	world = w
	rng.seed = seed_
	setup(name_, Avatar.random_look(rng))
	running = false
	bounds = w.bounds
	world = w
	timer = rng.randf_range(0.5, 3.0)
	marker = make_label("!", 96, Color(1, 0.85, 0.2), Color(0.55, 0.3, 0.1))
	marker.outline_size = 24
	marker.position = tag.position + Vector3(0, 0.42, 0)
	marker.visible = false


func set_request(kind: String, taken: bool) -> void:
	request = kind
	request_taken = taken
	marker.visible = kind != ""
	marker.text = "?" if taken else "!"


func _physics_process(delta: float) -> void:
	think(delta)
	super(delta)


func think(delta: float) -> void:
	timer -= delta
	match state:
		"idle":
			move_dir = Vector3.ZERO
			if timer <= 0.0:
				choose()
		"walk":
			var to := target - global_position
			to.y = 0
			if to.length() < 0.5:
				if path.is_empty():
					arrive()
				else:
					target = path.pop_front()
			else:
				move_dir = to.normalized()
			if global_position.distance_to(last_pos) < delta * 0.5:
				stuck += delta
				if stuck > 1.5:
					stuck = 0.0
					state = "idle"
					timer = 0.3
			else:
				stuck = 0.0
			last_pos = global_position
			if timer <= 0.0:
				state = "idle"
				timer = 1.0
		"sit", "dance", "emote":
			move_dir = Vector3.ZERO
			if timer <= 0.0:
				stand_up()
				avatar.emote = ""
				state = "idle"
				timer = rng.randf_range(0.5, 2.0)
	if rng.randf() < delta * 0.025 and not bubble.visible:
		say(IDLE_LINES[rng.randi() % IDLE_LINES.size()])


func choose() -> void:
	# Waiting for the player to help: stay put, waving now and then.
	if request != "":
		if rng.randf() < 0.3:
			play_emote("wave")
		state = "idle"
		timer = rng.randf_range(3.0, 6.0)
		return
	var roll := rng.randf()
	if roll < 0.18 and world.seats.size() > 0:
		go(world.seats[rng.randi() % world.seats.size()].pos, "sit")
	elif roll < 0.3 and world.dance_floor != Vector3.ZERO:
		go(world.dance_floor + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6)), "dance")
	elif roll < 0.4:
		play_emote(["wave", "clap", "cheer"][rng.randi() % 3])
		state = "emote"
		timer = rng.randf_range(2.0, 3.5)
	else:
		var base: Vector3 = world.wander[rng.randi() % world.wander.size()]
		go(base + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), "")


## Sets off along the walkways towards `dest`, to do `goal` there.
func go(dest: Vector3, goal: String) -> void:
	path = world.route(global_position, dest)
	target = path.pop_front()
	state = "walk"
	timer = 8.0 + 1.2 * global_position.distance_to(dest)
	set_meta("goal", goal)


func arrive() -> void:
	move_dir = Vector3.ZERO
	var goal: String = get_meta("goal", "")
	if goal == "sit":
		for s in world.seats:
			if (s.pos as Vector3).distance_to(global_position) < 1.0 and not s.get("taken", false):
				sit_on(s)
				state = "sit"
				timer = rng.randf_range(6.0, 14.0)
				return
	if goal == "dance":
		play_emote("dance")
		state = "dance"
		timer = rng.randf_range(6.0, 12.0)
		return
	state = "idle"
	timer = rng.randf_range(1.0, 4.0)


## Someone nearby said something; maybe answer.
func hear(from: Resident, text: String) -> String:
	var lower := text.to_lower()
	for pair in REPLIES:
		for key in pair[0]:
			if lower.contains(key):
				var options: Array = pair[1]
				var line: String = options[rng.randi() % options.size()]
				if line.contains("%s"):
					line = line % nickname
				if (pair[0] as Array).has("춤"):
					play_emote("dance")
					state = "dance"
					timer = 6.0
				face(from)
				return line
	if rng.randf() < 0.35:
		face(from)
		return ["그렇구나~", "오 진짜?", "헤헤", "맞아맞아!", "음… 그런가?"][rng.randi() % 5]
	return ""


func face(other: Node3D) -> void:
	if state == "sit":
		return
	var d := other.global_position - global_position
	yaw = atan2(-d.x, -d.z)
	rotation.y = yaw
	if state == "walk":
		state = "idle"
		timer = 2.5


## Wave at the player the first time they come close.
func notice(player: Resident) -> void:
	if greeted.has(player.get_instance_id()) or state == "sit":
		return
	greeted[player.get_instance_id()] = true
	face(player)
	play_emote("wave")
	state = "emote"
	timer = 2.0
	var line: String = GREETINGS[rng.randi() % GREETINGS.size()]
	say(line % player.nickname if line.contains("%s") else line)
