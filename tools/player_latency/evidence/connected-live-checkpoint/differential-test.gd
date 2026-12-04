extends "res://addons/gut/test.gd"
const LEDGER := preload("res://scripts/profile/DatingAttemptLedger.gd")
func original(v: Variant) -> bool:
	if v is Dictionary:
		for k: Variant in v:
			if not k is String or not original(v[k]): return false
	elif v is Array:
		for c: Variant in v:
			if not original(c): return false
	elif typeof(v) not in [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING]: return false
	return true

func test_differential() -> void:
	var count := 0
	var obj := RefCounted.new()
	for leaf: Variant in [null,true,false,0,-1,9223372036854775807,"","旗",1.0,&"name",NodePath("a"),Vector2.ZERO,Color.RED,PackedByteArray([1]),PackedInt32Array([1]),obj,{},[],{1:"bad"},{&"symbol":1}]:
		for head: Variant in [leaf,[leaf],{"a":leaf},[0,[{"a":[leaf]}]],{"a":[null,leaf,"s"]}]:
			for item: Variant in [head,[head],{"b":head}]:
				if original(item)!=LEDGER._scene_json(item):
					fail_test("Differential mismatch")
					return
				count+=1
	print("DIFFERENTIAL ",count)
	assert_eq(count,300)
