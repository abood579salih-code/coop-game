extends SceneTree
## Pure rules of the heist gadgets (no autoloads under -s): the vault code (VaultCodeLogic) and the ride paths (RidePath).
## The networked behaviour is covered by the gd_four multiplayer scenario (tools/run_tests.sh).

var _failures: int = 0


func _initialize() -> void:
	_vault_code()
	_ride_math()
	if _failures == 0:
		print("PASS test_gadgets")
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL test_gadgets: %s" % msg)


func _vault_code() -> void:
	var a: VaultCodeLogic = VaultCodeLogic.new(3, 42)
	var b: VaultCodeLogic = VaultCodeLogic.new(3, 42)
	_check(a.code.length() == 3 and a.code.is_valid_int(), "3-digit code (%s)" % a.code)
	_check(a.code == b.code, "same seed, same code")
	var seen: Dictionary = {}
	for s: int in 200:
		seen[VaultCodeLogic.new(3, s).code] = true
	_check(seen.size() > 150, "codes vary per run (%d distinct of 200)" % seen.size())
	var lead_zero: bool = false
	for s: int in 400:
		if VaultCodeLogic.new(3, s).code.begins_with("0"):
			lead_zero = true
	_check(lead_zero, "leading zeros are allowed")
	var f: VaultCodeLogic = VaultCodeLogic.new(3, 1, "472")
	_check(f.code == "472", "forced code")
	_check(VaultCodeLogic.new(3, 1, "47").code.length() == 3, "an invalid forced code is ignored")
	_check(f.submit("47") == VaultCodeLogic.Result.INVALID, "too short is invalid")
	_check(f.submit("4a2") == VaultCodeLogic.Result.INVALID, "letters are invalid")
	_check(f.submit("-47") == VaultCodeLogic.Result.INVALID, "signs are invalid")
	_check(f.strikes == 0, "invalid entries are not strikes")
	_check(f.submit("999") == VaultCodeLogic.Result.WRONG and f.strikes == 1, "first wrong code is a strike")
	_check(f.submit("998") == VaultCodeLogic.Result.WRONG_ALARM and f.strikes == 0, "second wrong code raises the alarm and resets")
	_check(f.submit("997") == VaultCodeLogic.Result.WRONG, "counting starts again")
	var old: String = f.code
	for i: int in 50:
		var prev: String = f.code
		f.rotate()
		_check(f.code != prev and f.code.length() == 3, "rotate always changes the code")
	_check(f.strikes == 0, "rotate clears strikes")
	_check(f.submit(old) != VaultCodeLogic.Result.OK or old == f.code, "the old code stops working after lockdown")
	_check(f.submit(f.code) == VaultCodeLogic.Result.OK and f.solved, "right code opens")
	_check(f.submit("000") == VaultCodeLogic.Result.OK, "a solved lock stays open")
	var one: VaultCodeLogic = VaultCodeLogic.new(1, 3, "5")
	one.rotate()
	_check(one.code != "5" and one.code.length() == 1, "1-digit rotate")
	_check(VaultCodeLogic.result_name(VaultCodeLogic.Result.WRONG_ALARM) == "wrong_alarm", "result names for logs")


func _ride_math() -> void:
	var a: Vector3 = Vector3(0, 10, 0)
	var b: Vector3 = Vector3(0, 6, 20)
	_check(RidePath.cable_point(a, b, 2.0, 0.0).is_equal_approx(a), "cable starts at the anchor")
	_check(RidePath.cable_point(a, b, 2.0, 1.0).is_equal_approx(b), "cable ends at the far post")
	_check(is_equal_approx(RidePath.cable_point(a, b, 2.0, 0.5).y, 6.0), "cable sags 2 m at the middle")
	var prev: float = 0.0
	var mono: bool = true
	for i: int in 101:
		var p: float = RidePath.zip_progress(float(i) * 0.04, 4.0)
		if p < prev - 0.0001:
			mono = false
		prev = p
	_check(mono and is_equal_approx(RidePath.zip_progress(0.0, 4.0), 0.0) and is_equal_approx(RidePath.zip_progress(4.0, 4.0), 1.0), "zip progress 0..1, monotonic")
	_check(RidePath.zip_progress(1.0, 4.0) < 0.25 and RidePath.zip_progress(1.0, 4.0) > 0.1, "zip starts slower than linear but never stalls")
	_check(RidePath.zip_progress(9.0, 4.0) == 1.0 and RidePath.zip_progress(1.0, 0.0) == 1.0, "zip clamps")
	var pts: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3(0, 0, 10), Vector3(10, 0, 10)])
	_check(is_equal_approx(RidePath.length(pts), 20.0), "polyline length")
	_check(RidePath.sample(pts, 15.0).is_equal_approx(Vector3(5, 0, 10)), "sample on the second leg")
	_check(RidePath.sample(pts, -3.0).is_equal_approx(Vector3.ZERO) and RidePath.sample(pts, 99.0).is_equal_approx(Vector3(10, 0, 10)), "sample clamps")
	_check(RidePath.heading(pts, 5.0).is_equal_approx(Vector3(0, 0, 1)), "heading along the first leg")
	_check(is_equal_approx(RidePath.drive_progress(2.0, 4.0), 0.5) and RidePath.drive_progress(0.4, 4.0) < 0.1, "drive eases in and out")
	_check(RidePath.sample(PackedVector3Array(), 3.0) == Vector3.ZERO, "empty path is safe")
