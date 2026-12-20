extends RefCounted
## Pure checks for D03 unlock notices.
const Unlock = preload("res://earned_eye/unlock_notices.gd")

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append({"name":"D03 a new row on a known lot, or ready on a finish, is an unlock","ok":Unlock.is_unlock("","blocked",true,false) and Unlock.is_unlock("blocked","ready",true,true) and Unlock.is_unlock("future instrument","ready",true,true)})
	results.append({"name":"D03 setup flicker, first sight of a lot and finished steps are not unlocks","ok":not Unlock.is_unlock("blocked","ready",true,false) and not Unlock.is_unlock("","blocked",false,false) and not Unlock.is_unlock("ready","ready",true,true) and not Unlock.is_unlock("blocked","investigated",true,true) and not Unlock.is_unlock("","investigated",true,true)})
	results.append({"name":"D03 completion needs an earlier unfinished state","ok":Unlock.is_completion("ready","investigated") and not Unlock.is_completion("","investigated") and not Unlock.is_completion("investigated","investigated")})
	var one := Unlock.summary("lot-02",[{"question":"Form an electrical part","cause":"Qualify for electrical use"}])
	results.append({"name":"D03 summary says what, where and why","ok":one.begins_with("NEW ON lot-02 — 1 step unlocked:") and one.contains("Form an electrical part (unlocked by your result: Qualify for electrical use)")})
	var two := Unlock.summary("lot-02",[{"question":"A","cause":""},{"question":"B","cause":"C"}])
	results.append({"name":"D03 summary pluralises and omits an unknown cause","ok":two.contains("2 steps unlocked") and two.contains("• A\n") and not two.contains("A (unlocked")})
	var many := Unlock.summary("lot-02",[{"question":"A"},{"question":"B"},{"question":"C"},{"question":"D"},{"question":"E"}])
	results.append({"name":"D03 long unlock lists stay short","ok":many.contains("5 steps unlocked") and many.contains("• C") and not many.contains("• D") and many.contains("+2 more, marked NEW in the list")})
	results.append({"name":"D03 empty summary and plain tab when nothing is new","ok":Unlock.summary("lot-02",[]).is_empty() and Unlock.tab_label("Research",0)=="Research" and Unlock.tab_label("Research",2)=="Research • 2 new"})
	return results
