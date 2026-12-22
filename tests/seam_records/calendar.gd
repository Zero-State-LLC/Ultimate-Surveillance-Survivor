extends SceneTree
## #27 A13. Independent SHA-256 vectors from the seven Civic identities
## plus Daily, Normal and the Gregorian UTC day, sorted by UTF-8 key.
const Calendar := preload("res://calendar.gd")
const DAYS := {
	"0001-01-01": "2408067461289751169",
	"2000-02-29": "18422419604460836951",
	"2026-12-13": "7690812252781183953",
	"2026-12-14": "17233948069379360632",
	"9999-12-31": "18164370478456169254",
}

func _initialize():
	for date in DAYS:
		if Calendar.seed(date) != DAYS[date]:
			print("FAIL Civic Daily ", date, " got ", Calendar.seed(date))
			quit(1)
			return
	if Calendar.seed("2100-02-29") != "":
		print("FAIL invalid UTC date")
		quit(1)
		return
	print("PASS Civic Daily")
	quit()
