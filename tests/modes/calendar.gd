extends SceneTree

# Independent Python hashlib vectors from the candidate-001 identity table.
const VECTORS := {
	"0001-01-01": "16880716519096691985",
	"2000-02-29": "3939380839649648923",
	"2024-02-29": "10097663666689991891",
	"2024-03-01": "11939844885281945231",
	"2025-12-31": "7258573116508482789",
	"2026-01-01": "5659951557020907914",
	"9999-12-31": "14422252049793706125",
}


const Calendar := preload("res://calendar.gd")


func _initialize() -> void:
	for date in VECTORS:
		if Calendar.seed(date) != VECTORS[date]:
			push_error("Wrong Daily seed on " + date)
			quit(1)
			return
	for invalid in ["", "0000-01-01", "1900-02-29", "2100-02-29", "2023-02-29",
			"2024-00-01", "2024-13-01", "2024-04-31", "2024-12-00", "2024-12-32",
			"2024-2-29", "2024/02/29", "2024-01-01 ", "+024-01-01", "2024-01-1x"]:
		if Calendar.seed(invalid) != "":
			push_error("Accepted invalid Daily date " + invalid)
			quit(1)
			return
	# Allow midnight between the two clock reads.
	var before := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()))
	var today: String = Calendar.today()
	var after := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()))
	if today not in [before, after]:
		push_error("Daily calendar disagrees with UTC")
		quit(1)
		return
	print("PASS calendar")
	quit()
