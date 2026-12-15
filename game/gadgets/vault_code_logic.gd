class_name VaultCodeLogic
extends RefCounted
## Pure rules of the vault code (no autoloads, so unit tests can use it). The host owns one instance per keypad.
## A code is `digits` decimal digits, leading zeros allowed. `strikes_for_alarm` wrong tries in a row raise the alarm once
## and reset the count. `rotate()` picks a new code that differs from the old one (lockdown).

enum Result { OK, WRONG, WRONG_ALARM, INVALID }

var digits: int = 3
var strikes_for_alarm: int = 2
var code: String = ""
var strikes: int = 0
var solved: bool = false

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(p_digits: int = 3, seed_value: int = -1, forced: String = "") -> void:
	digits = maxi(1, p_digits)
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	code = forced if is_valid_entry(forced) else _roll()


func _roll() -> String:
	var s: String = ""
	for i: int in digits:
		s += str(_rng.randi_range(0, 9))
	return s


## A new code, always different from the current one.
func rotate() -> String:
	var old: String = code
	for i: int in 20:
		code = _roll()
		if code != old:
			break
	if code == old: # astronomically unlikely, but never return the same code
		code = str((int(old) + 1) % int(pow(10, digits))).pad_zeros(digits)
	strikes = 0
	return code


func is_valid_entry(entry: String) -> bool:
	return entry.length() == digits and entry.is_valid_int() and not entry.begins_with("-") and not entry.begins_with("+")


func submit(entry: String) -> Result:
	if not is_valid_entry(entry):
		return Result.INVALID
	if solved or entry == code:
		solved = true
		strikes = 0
		return Result.OK
	strikes += 1
	if strikes >= strikes_for_alarm:
		strikes = 0
		return Result.WRONG_ALARM
	return Result.WRONG


static func result_name(r: Result) -> String:
	return Result.keys()[r].to_lower()
