from pathlib import Path
p=Path(__file__).resolve().parent
src=(p/'style-input.txt').read_text()
a=src.index('\tvar base_layer_info',src.index('func bench_create_layout'))
b=src.index('\n\tbase_scene.set_meta',a)
seg=src[a:b]
seg=seg.replace('var base_layer_info', 'var start := Time.get_ticks_usec()\n\tvar base_layer_info')
seg=seg.replace('if base_layer_info.path.is_empty():','var packed_base: PackedScene\n\tif base_layer_info.path.is_empty():').replace('base_scene = DialogicStylesUtil.get_default_layout_base().instantiate()', 'packed_base = DialogicStylesUtil.get_default_layout_base()').replace('base_scene = load(base_layer_info.path).instantiate()', '''packed_base = load(base_layer_info.path)
	layout_span("base.load",start)
	start = Time.get_ticks_usec()
	base_scene = packed_base.instantiate()
	layout_span("base.instantiate",start)
	start = Time.get_ticks_usec()''')
seg=seg.replace('# Load layers','layout_span("base.configure",start)\n\n\t# Load layers')
seg=seg.replace('var layer :=','start = Time.get_ticks_usec()\n\t\tvar layer :=')
seg=seg.replace('var layer_scene: DialogicLayoutLayer = null','''var prefix: String = "layer." + layer.path.get_file().get_basename()
		layout_span(prefix+".lookup",start)
		start = Time.get_ticks_usec()
		var packed: PackedScene''').replace('layer_scene = ResourceLoader.load_threaded_get(layer.path).instantiate()','packed = ResourceLoader.load_threaded_get(layer.path)').replace('layer_scene = load(layer.path).instantiate()','''packed = load(layer.path)
		layout_span(prefix+".load",start)
		start = Time.get_ticks_usec()
		var layer_scene: DialogicLayoutLayer = packed.instantiate()
		layout_span(prefix+".instantiate",start)
		start = Time.get_ticks_usec()''')
seg += '\t\tlayout_span(prefix+".attach_and_configure",start)\n'
src=src[:a]+seg+src[b:]
src+='\nfunc layout_span(label: String, start: int) -> void:\n\tif Engine.has_meta("day7_span"): Engine.get_meta("day7_span").call(label,start,Time.get_ticks_usec())\n'
(p/'src/style.txt').write_text(src)
