extends SceneTree

const Themes := preload("res://scripts/ui/minesweeper/MinesweeperTheme.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var first_times := PackedInt64Array()
	var second_times := PackedInt64Array()
	var signature := HashingContext.new()
	signature.start(HashingContext.HASH_SHA256)
	for locale: String in ["en","zh-CN","zh-HK","ja","ko"]:
		for scale: int in [100,125,150]:
			for style: String in ["pixel","readable"]:
				for palette: StringName in [&"after_hours",&"midnight"]:
					for high: bool in [false,true]:
						for preset: String in ["standard","protan","deutan","tritan"]:
							for n in 8:
								var day: Variant = null if n == 0 else n
								var start := Time.get_ticks_usec()
								var theme := Themes._build_context(locale,scale,palette,high,preset,style,day,n==0)
								first_times.append(Time.get_ticks_usec()-start)
								if theme == null or theme.default_font == null:
									quit(1)
									return
								var roles := theme.get_color_list("Minesweeper")
								roles.sort()
								var facts := [locale,scale,style,palette,high,preset,n,theme.default_font.resource_path,theme.default_font_size]
								for role in roles: facts.append([role,theme.get_color(role,"Minesweeper").to_html()])
								signature.update(JSON.stringify(facts).to_utf8_buffer())
								var font := theme.default_font
								var size_before := theme.default_font_size
								var face := theme.get_color("controlled_face","Minesweeper")
								theme.set_color("controlled_face","Minesweeper",Color.MAGENTA)
								theme.default_font = null
								theme.default_font_size = 9
								start = Time.get_ticks_usec()
								var second := Themes._build_context(locale,scale,palette,high,preset,style,day,n==0)
								second_times.append(Time.get_ticks_usec()-start)
								if second == null or second == theme or second.default_font != font or second.default_font_size != size_before or second.get_color("controlled_face","Minesweeper") != face:
									quit(2)
									return
								for j in roles.size():
									if second.get_color(roles[j],"Minesweeper").to_html() != facts[9+j][1]:
										quit(3)
										return
	var repeated := PackedInt64Array()
	for index in 324:
		var start := Time.get_ticks_usec()
		var built := Themes.build_scene("en",125,&"after_hours")
		repeated.append(Time.get_ticks_usec()-start)
		if built == null:
			quit(4)
			return
	print("THEME_SIGNATURE ",signature.finish().hex_encode()," ",first_times.size())
	print("THEME_FIRST ",JSON.stringify(Array(first_times)))
	print("THEME_SECOND ",JSON.stringify(Array(second_times)))
	print("THEME_BOARD ",JSON.stringify(Array(repeated)))
	quit(0)
