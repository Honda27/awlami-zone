extends RefCounted
class_name ChallengeRewards
## صرف القرش. رصيد واحد في user://economy.json.
## مفتاح الصرف = معرّف التحدي + الفترة، فمستحيل يتصرف مرتين.

const DATA_PATH := "res://data/zone_challenges.json"
const SAVE_PATH := "user://economy.json"

var data: Dictionary = {}
var save_path := SAVE_PATH
var state: Dictionary = {"balance": 0, "spent": 0, "claimed": {}}


func setup(p_save_path: String = SAVE_PATH) -> bool:
	save_path = p_save_path
	if FileAccess.file_exists(DATA_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			data = parsed
	if FileAccess.file_exists(save_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if typeof(saved) == TYPE_DICTIONARY:
			state = saved
	if not state.has("claimed"):
		state["claimed"] = {}
	return not data.is_empty()


func _save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(state))
	f.close()


func balance() -> int:
	return int(state.get("balance", 0))


func _key(challenge_id: String, period: String) -> String:
	return "%s:%s" % [challenge_id, period]


## صرف مكافأة تحدي. بيرجّع true لو اتصرفت دلوقتي، وfalse لو كانت اتصرفت قبل كده.
func grant(challenge_id: String, period: String, coins: int) -> bool:
	var key := _key(challenge_id, period)
	if state["claimed"].has(key):
		return false
	state["claimed"][key] = true
	state["balance"] = int(state.get("balance", 0)) + coins
	_save()
	return true


func grant_daily(challenge_id: String) -> int:
	var coins := int(data.get("daily", {}).get("coins", 0))
	return coins if grant(challenge_id, "daily", coins) else 0


func grant_weekly(challenge_id: String) -> int:
	var pool: Array = data.get("weekly", {}).get("pool", [])
	var coins := int(data.get("weekly", {}).get("coins_per", 0))
	for item in pool:
		if String(item.get("id", "")) == challenge_id:
			coins = int(item.get("coins", coins))
	var mission: Dictionary = data.get("weekly", {}).get("mission", {})
	if String(mission.get("id", "")) == challenge_id:
		coins = int(mission.get("coins", coins))
	return coins if grant(challenge_id, "weekly", coins) else 0


func grant_match(completed: bool, won: bool) -> int:
	var eco: Dictionary = data.get("economy", {})
	var coins := int(eco.get("match_avg", 0))
	if won:
		coins += int(eco.get("win_bonus", 0))
	if not completed:
		coins -= int(eco.get("early_quit_penalty", 0))
	if coins < 0:
		coins = 0
	state["balance"] = int(state.get("balance", 0)) + coins
	_save()
	return coins


func price(item: String) -> int:
	return int(data.get("economy", {}).get("prices", {}).get(item, 0))


func spend(amount: int) -> bool:
	if amount <= 0:
		return false
	if balance() < amount:
		return false
	state["balance"] = balance() - amount
	state["spent"] = int(state.get("spent", 0)) + amount
	_save()
	return true
