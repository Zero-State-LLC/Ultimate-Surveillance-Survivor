extends RefCounted
## xoshiro256**. Only the stream's 64-bit words wrap in signed integer storage.

const MAX_SEED := "18446744073709551615"
const RANGE32 := 4294967296
var _state: Array[int] = []


static func valid_seed(seed: Variant) -> bool:
	if typeof(seed) != TYPE_STRING or seed.is_empty() or seed.length() > 20:
		return false
	if seed.length() > 1 and seed[0] == "0":
		return false
	for digit in seed:
		if digit < "0" or digit > "9":
			return false
	return seed.length() < 20 or seed <= MAX_SEED


static func _right(word: int, bits: int) -> int:
	return (word >> bits) & ((1 << (64 - bits)) - 1)


func _init(seed: String, domain: int = 0):
	assert(valid_seed(seed) and domain >= 0 and domain < 4)
	var x := 0
	for digit in seed:
		x = x * 10 + digit.to_int()
	x ^= domain
	for i in 4:
		# SplitMix64 constants as signed decimal bit patterns.
		x -= 7046029254386353131
		var z := (x ^ _right(x, 30)) * -4658895280553007687
		z = (z ^ _right(z, 27)) * -7723592293110705685
		_state.append(z ^ _right(z, 31))


func _next() -> int:
	var five := _state[1] * 5
	var result := ((five << 7) | _right(five, 57)) * 9
	var shift := _state[1] << 17
	_state[2] ^= _state[0]
	_state[3] ^= _state[1]
	_state[1] ^= _state[2]
	_state[0] ^= _state[3]
	_state[2] ^= shift
	_state[3] = (_state[3] << 45) | _right(_state[3], 19)
	return result


func next_decimal() -> String:
	var word := _next()
	if word >= 0:
		return str(word)
	# Unsigned word / 10 = floor((word >> 1) / 5).
	var half := (word >> 1) & 9223372036854775807
	@warning_ignore("integer_division")
	return str(half / 5, (half % 5) * 2 + (word & 1))


func bounded(n: int) -> int:
	assert(n > 0 and n <= RANGE32)
	var ceiling := RANGE32 - RANGE32 % n
	var high := _right(_next(), 32)
	while high >= ceiling:
		high = _right(_next(), 32)
	return high % n
