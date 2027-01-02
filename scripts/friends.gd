# friends.gd — الست عمليات الأصحاب على البيانات المحلية (SaveSystem).
# السيرفر (Nakama) لسه مش شغال، فالربط بيه بعدين — هنا البيانات بتفضل على الجهاز.
extends RefCounted

const ST_FRIEND := "friend"
const ST_OUT := "pending_out"
const ST_IN := "pending_in"
const ST_BLOCKED := "blocked"

var _list: Array = []

func load_list() -> int:
	_list = SaveSystem.friends_list()
	return _list.size()

func _save() -> void:
	SaveSystem.friends_save(_list)

func _idx(id: String) -> int:
	for i in _list.size():
		if String((_list[i] as Dictionary).get("id", "")) == id:
			return i
	return -1

func state_of(id: String) -> String:
	var i := _idx(id)
	return "" if i < 0 else String((_list[i] as Dictionary).get("state", ""))

func count() -> int:
	return _list.size()

func list() -> Array:
	return _list.duplicate(true)

# ١) إضافة / ٢) طلب بالاسم أو Character ID
func request(id: String, name: String = "") -> bool:
	if id.strip_edges() == "":
		print("FRIENDS_ADD reject=empty_id")
		return false
	var i := _idx(id)
	if i >= 0:
		var st := String((_list[i] as Dictionary).get("state", ""))
		print("FRIENDS_ADD reject=exists id=", id, " state=", st)
		return false
	_list.append({"id": id, "name": (name if name != "" else id), "state": ST_OUT})
	_save()
	print("FRIENDS_ADD ok=1 id=", id, " state=", ST_OUT, " total=", _list.size())
	return true

# ٣) قبول طلب جاي
func accept(id: String) -> bool:
	var i := _idx(id)
	if i < 0:
		print("FRIENDS_ACCEPT reject=unknown id=", id)
		return false
	var e: Dictionary = _list[i]
	if String(e.get("state", "")) != ST_IN and String(e.get("state", "")) != ST_OUT:
		print("FRIENDS_ACCEPT reject=state id=", id, " state=", e.get("state", ""))
		return false
	e["state"] = ST_FRIEND
	_save()
	print("FRIENDS_ACCEPT ok=1 id=", id, " state=", ST_FRIEND, " total=", _list.size())
	return true

# ٤) حجب
func block(id: String) -> bool:
	var i := _idx(id)
	if i < 0:
		_list.append({"id": id, "name": id, "state": ST_BLOCKED})
	else:
		(_list[i] as Dictionary)["state"] = ST_BLOCKED
	_save()
	print("FRIENDS_BLOCK ok=1 id=", id, " state=", ST_BLOCKED, " total=", _list.size())
	return true

# ٥) رفع الحجب
func unblock(id: String) -> bool:
	var i := _idx(id)
	if i < 0 or String((_list[i] as Dictionary).get("state", "")) != ST_BLOCKED:
		print("FRIENDS_UNBLOCK reject=not_blocked id=", id)
		return false
	(_list[i] as Dictionary)["state"] = ST_FRIEND
	_save()
	print("FRIENDS_UNBLOCK ok=1 id=", id, " state=", ST_FRIEND, " total=", _list.size())
	return true

# ٦) حذف (فردي أو جماعي)
func remove(id: String) -> bool:
	var i := _idx(id)
	if i < 0:
		print("FRIENDS_DELETE reject=unknown id=", id)
		return false
	_list.remove_at(i)
	_save()
	print("FRIENDS_DELETE ok=1 id=", id, " total=", _list.size())
	return true

func remove_all() -> int:
	var n := _list.size()
	_list.clear()
	_save()
	print("FRIENDS_DELETE_ALL ok=1 removed=", n, " total=0")
	return n

func summary() -> String:
	var c := {ST_FRIEND: 0, ST_OUT: 0, ST_IN: 0, ST_BLOCKED: 0}
	for e in _list:
		var st := String((e as Dictionary).get("state", ""))
		c[st] = int(c.get(st, 0)) + 1
	print("FRIENDS_STATE total=", _list.size(), " friend=", c[ST_FRIEND], " pending_out=", c[ST_OUT],
		" pending_in=", c[ST_IN], " blocked=", c[ST_BLOCKED])
	return "friend=%d out=%d in=%d blocked=%d" % [c[ST_FRIEND], c[ST_OUT], c[ST_IN], c[ST_BLOCKED]]
