class_name Updater
extends Node
## In-app updates for the Android build. On start it deletes any APK an
## earlier update left behind (by then that version is installed), then asks
## GitHub for the newest Pixel Hero release (the repository also holds Mini
## World's releases, so it looks for pixelhero-v tags). If it is newer, `available` fires; after
## the player agrees, `download()` fetches the APK into the app's own storage
## and hands it to Android's installer.

signal available(version: String, size_mb: float)
signal progress(fraction: float)
signal failed(message: String)
signal installing

const RELEASES := "https://api.github.com/repos/jjongjjongs/My-mini-world/releases?per_page=30"
const DIR := "user://update"
const TAG_PREFIX := "pixelhero-v"

var latest := ""
var apk_url := ""
var apk_size := 0
var apk_path := ""
var check_http: HTTPRequest
var download_http: HTTPRequest
## For tests run behind an HTTPS proxy; empty in the game.
var proxy_host := ""
var proxy_port := 0


static func enabled() -> bool:
	return OS.get_name() == "Android" and current_version() != ""


static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## True when version `a` (like "0.3.0") is newer than `b`.
static func newer(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for k in maxi(pa.size(), pb.size()):
		var x := int(pa[k]) if k < pa.size() else 0
		var y := int(pb[k]) if k < pb.size() else 0
		if x != y:
			return x > y
	return false


## Deletes downloaded APKs. Called at start-up, when any earlier download
## has either been installed (this is the new version) or was abandoned.
static func cleanup() -> int:
	var removed := 0
	var dir := DirAccess.open(DIR)
	if dir == null:
		return 0
	for f in dir.get_files():
		if f.get_extension() == "apk" or f.ends_with(".part"):
			if dir.remove(f) == OK:
				removed += 1
	return removed


func _ready() -> void:
	cleanup()
	if enabled():
		check.call_deferred()


func check() -> void:
	check_http = make_http()
	check_http.timeout = 15.0
	add_child(check_http)
	check_http.request_completed.connect(_on_checked)
	check_http.request(RELEASES, ["Accept: application/vnd.github+json", "User-Agent: PixelHero-Updater"])


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	check_http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return  # Offline or rate-limited: try again next launch.
	var list: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not list is Array:
		return
	var data := newest(list)
	if data.is_empty():
		return
	var tag := str(data.get("tag_name", ""))
	var version := tag.trim_prefix(TAG_PREFIX)
	if not newer(version, current_version()):
		return
	for asset in data.get("assets", []):
		var name := str(asset.get("name", ""))
		if name.ends_with("-arm64.apk"):
			latest = version
			apk_url = str(asset.get("browser_download_url", ""))
			apk_size = int(asset.get("size", 0))
			available.emit(latest, apk_size / 1048576.0)
			return


## The newest published Pixel Hero release in `list`, or {} if there is none.
static func newest(list: Array) -> Dictionary:
	var best := {}
	for r in list:
		if not r is Dictionary or r.get("draft", false) or r.get("prerelease", false):
			continue
		var tag := str(r.get("tag_name", ""))
		if not tag.begins_with(TAG_PREFIX):
			continue
		if best.is_empty() or newer(tag.trim_prefix(TAG_PREFIX), str(best.tag_name).trim_prefix(TAG_PREFIX)):
			best = r
	return best


func make_http() -> HTTPRequest:
	var h := HTTPRequest.new()
	if proxy_host != "":
		h.set_https_proxy(proxy_host, proxy_port)
	return h


func download() -> void:
	if apk_url == "" or download_http != null:
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	apk_path = DIR + "/PixelHero-%s.apk" % latest
	download_http = make_http()
	download_http.timeout = 600.0
	download_http.download_file = apk_path + ".part"
	add_child(download_http)
	download_http.request_completed.connect(_on_downloaded)
	var err := download_http.request(apk_url, ["User-Agent: PixelHero-Updater"])
	if err != OK:
		_fail("업데이트를 내려받지 못했어요.")


func _process(_delta: float) -> void:
	if download_http != null and apk_size > 0:
		progress.emit(clampf(float(download_http.get_downloaded_bytes()) / apk_size, 0.0, 1.0))


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	download_http.queue_free()
	download_http = null
	var part := apk_path + ".part"
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		DirAccess.remove_absolute(part)
		_fail("업데이트를 내려받지 못했어요. 인터넷 연결을 확인해 주세요.")
		return
	var f := FileAccess.open(part, FileAccess.READ)
	var size := f.get_length() if f != null else 0
	f = null
	if apk_size > 0 and size != apk_size:
		DirAccess.remove_absolute(part)
		_fail("내려받은 파일이 완전하지 않아요. 다시 시도해 주세요.")
		return
	DirAccess.rename_absolute(part, apk_path)
	install()


## Opens Android's package installer on the downloaded APK. The first time,
## Android asks the player to allow installs from Pixel Hero.
func install() -> void:
	installing.emit()
	var err := OS.shell_open(ProjectSettings.globalize_path(apk_path))
	if err != OK:
		_fail("설치 화면을 열지 못했어요.")


func _fail(message: String) -> void:
	failed.emit(message)
