# قياس الست عمليات على البيانات المحلية — كل رقم من الرد.
extends SceneTree

func _initialize() -> void:
	var F = load("res://scripts/friends.gd").new()
	F.load_list()
	F.remove_all()
	var ok := 0
	if F.request("id_ahmed", "أحمد"): ok += 1      # إضافة/طلب
	if F.request("id_sara", "سارة"): ok += 1
	if F.accept("id_sara"): ok += 1                # قبول
	if F.block("id_sara"): ok += 1                 # حجب
	if F.unblock("id_sara"): ok += 1               # رفع حجب
	if F.remove("id_ahmed"): ok += 1               # حذف فردي
	var before: int = F.count()
	var removed: int = F.remove_all()                  # حذف جماعي
	print("FRIENDS_UNIT ok_ops=%d of=6 before_all=%d removed_all=%d after=%d" % [ok, before, removed, F.count()])
	F.load_list()
	print("FRIENDS_UNIT_PERSIST reload=%d" % F.count())
	quit(0 if (ok == 6 and removed == 1 and F.count() == 0) else 2)
