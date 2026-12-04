extends GutTest

const PANEL_SCRIPT = preload("res://scripts/ui/minesweeper/MinesweeperPanel.gd")

func test_retained_dimensions_match_fresh_measurements() -> void:
	var panel = PANEL_SCRIPT.new()
	add_child_autofree(panel)
	var facts := {
		"difficulty":"beginner", "rounds":2, "mine_estimate":null, "foresight":null,
		"no_flag":"intact", "custody":false, "difficulty_enabled":["beginner"]
	}
	var claims := [false,false,false,false,false,false,false,false,false]
	var count := 0
	for locale in ["en","ja","zh-CN","zh-HK","ko"]:
		for scale_percent in [100,150]:
			for large in [false,true]:
				for style in ["pixel","readable"]:
					for estimate in [null,10,-8,99]:
						var view := {"register":facts.duplicate(true),"assignments":claims.duplicate()}
						view.register.mine_estimate = estimate
						var retained: Dictionary = panel._measure(view,locale,scale_percent,large,&"after_hours",false,"standard",style)
						panel._measured_key = []
						var fresh: Dictionary = panel._measure(view.duplicate(true),locale,scale_percent,large,&"after_hours",false,"standard",style)
						assert_eq(retained,fresh,str([locale,scale_percent,large,style,estimate]))
						if not fresh.is_empty(): count+=1
	print("ACCEPTED_COMPARISONS ",count)
	assert_eq(count,160)
