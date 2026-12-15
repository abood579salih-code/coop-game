class_name JuiceWallet
extends RefCounted
## One peer's Juice for one Phone Booth visit. Can never go negative, and can only refund what was spent here.

var balance: int = 0
var spent: int = 0 ## net Juice spent this visit (what refund() can give back)


func _init(starting: int = 0) -> void:
	balance = maxi(starting, 0)


func can_afford(amount: int) -> bool:
	return amount >= 0 and amount <= balance


## True and deducts when affordable. Negative amounts and overdrafts are rejected untouched.
func spend(amount: int) -> bool:
	if amount < 0 or amount > balance:
		return false
	balance -= amount
	spent += amount
	return true


## Gives back up to what was spent this visit (never mints Juice). Returns false when `amount` is invalid.
func refund(amount: int) -> bool:
	if amount < 0 or amount > spent:
		return false
	balance += amount
	spent -= amount
	return true
