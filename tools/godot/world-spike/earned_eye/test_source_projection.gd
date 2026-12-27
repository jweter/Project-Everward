extends SceneTree
## Check the source list independently of native time, UI and physical mining.
## The integration runner test_rock_returns exercises real native returns.
const Recovery = preload("res://earned_eye/recovery_panel.gd")

class Fixture extends RefCounted:
	var cuts:=1
	var portions:=1
	var first_count:=2
	var second_count:=2
	func get_outcrop(_id: String) -> Dictionary:
		return {"cuts":cuts,"chip_kg":0.1}
	func get_station(_id: String) -> Dictionary:
		return {"rock_portions":{"crash-outcrop-a":portions},"portion_kg":0.1}
	func get_specimen_pieces(id: String) -> int:
		return first_count if id==Recovery.SOURCES[0]["id"] else second_count if id==Recovery.SOURCES[1]["id"] else 1

var failures:=0
var checks:=0
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("SOURCE_PROJECTION_FAIL ",label)

func _initialize() -> void:
	var fixture:=Fixture.new()
	var sources:=Recovery.sources_for(fixture)
	var cut: String=Recovery.CrashSite.OUTCROP["id"]+":cut-01"
	var portion: String=Recovery.CrashSite.OUTCROP["id"]+":portion-01"
	var fresh: String=Recovery.fresh_piece(Recovery.SOURCES[1],2)["id"]
	check(Recovery.source_index(sources,cut)>=Recovery.SOURCES.size(),"registered cut is addressable")
	check(Recovery.source_index(sources,portion)>Recovery.source_index(sources,cut),"registered portion is addressable")
	var original:=Recovery.source_index(sources,fresh)
	check(original>=0 and sources[original]["id"]==fresh,"fresh piece is addressable")
	fixture.cuts+=1
	fixture.portions+=1
	fixture.first_count+=1
	sources=Recovery.sources_for(fixture)
	var shifted:=Recovery.source_index(sources,fresh)
	check(shifted==original+3 and sources[shifted]["id"]==fresh,"new earlier entries never change the saved identity")
	check(Recovery.source_index(sources,"missing:piece")==-1,"unknown identity is refused")
	check(Recovery.source_index(sources,"")==-1,"empty identity is refused")
	check(Recovery.sources_for(null).size()==Recovery.SOURCES.size(),"authored list remains available before boot")
	fixture.first_count=1000000
	sources=Recovery.sources_for(fixture)
	check(sources.size()==Recovery.SOURCES.size()+fixture.cuts+fixture.portions+Recovery.MAX_SPECIMEN_PIECES-1+1,"piece projection is bounded")
	print("SOURCE_PROJECTION checks=",checks," failures=",failures)
	quit(1 if failures else 0)
