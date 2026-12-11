class_name Num
extends RefCounted
## Big numbers in Korean units: 1,234 → 1.23만 → 4.56억 → 7.89조 …

const UNITS := ["", "만", "억", "조", "경", "해", "자", "양", "구", "간", "정", "재", "극", "항하사", "아승기", "나유타", "불가사의", "무량대수"]


static func fmt(x: float) -> String:
	if x < 0.0:
		return "-" + fmt(-x)
	if x < 10000.0:
		return comma(int(floor(x)))
	var k := int(floor(log(x) / log(10000.0)))
	if k >= UNITS.size():
		var e := int(floor(log(x) / log(10.0)))
		return "%.2fe%d" % [x / pow(10.0, e), e]
	var v := x / pow(10000.0, k)
	# Three significant digits: 1.23만, 12.3만, 123만, 1234만.
	var s := "%.2f" % v if v < 10.0 else ("%.1f" % v if v < 100.0 else str(int(floor(v))))
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return s + UNITS[k]


static func comma(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


## "3시간 12분", "5분 3초", "12초"
static func duration(secs: float) -> String:
	var t := int(secs)
	if t >= 3600:
		return "%d시간 %d분" % [t / 3600, (t % 3600) / 60]
	if t >= 60:
		return "%d분 %d초" % [t / 60, t % 60]
	return "%d초" % t
