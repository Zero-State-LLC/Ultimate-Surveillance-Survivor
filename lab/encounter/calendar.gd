extends RefCounted
## Resolve the UTC day at the shell boundary before simulation starts.
const Movement := preload("res://movement.gd")


static func civic_enabled() -> bool:
	return OS.get_cmdline_user_args().has("--civic-seam")


# New launches use the selected edition. Replay uses the receipt's edition,
# even if the player has since launched the game with different flags.
static func seed(date: String, civic: bool = civic_enabled()) -> String:
	if not _valid_date(date):
		return ""
	var identity := (Movement.VERSIONS_CIVIC if civic else Movement.VERSIONS).duplicate()
	identity.merge({"mode": "daily", "difficulty": "normal", "date": date})
	var digest := JSON.stringify(identity, "", true).sha256_buffer()
	# Keep the first 63 bits signed-safe. Divide by five before restoring
	# the final bit to obtain the unsigned decimal quotient and last digit.
	var half := 0
	for i in 7:
		half = (half << 8) | digest[i]
	half = (half << 7) | (digest[7] >> 1)
	@warning_ignore("integer_division")
	var quotient := half / 5
	var digit := (half % 5) * 2 + (digest[7] & 1)
	return str(quotient, digit) if quotient else str(digit)


static func _valid_date(date: String) -> bool:
	if date.length() != 10:
		return false
	for i in date.length():
		if i == 4 or i == 7:
			if date[i] != "-":
				return false
		elif date[i] < "0" or date[i] > "9":
			return false
	var year := date.left(4).to_int()
	var month := date.substr(5, 2).to_int()
	var day := date.right(2).to_int()
	if year == 0 or month < 1 or month > 12:
		return false
	const DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var limit: int = DAYS[month - 1]
	if month == 2 and year % 4 == 0 and (year % 100 != 0 or year % 400 == 0):
		limit += 1
	return day >= 1 and day <= limit


static func today() -> String:
	return Time.get_date_string_from_system(true)
