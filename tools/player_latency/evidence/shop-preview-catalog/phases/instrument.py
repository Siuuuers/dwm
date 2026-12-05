import sys
from pathlib import Path
p=Path(__file__).resolve().parent
s=(Path(sys.argv[1])/'autoload/GameState.gd').read_text()
a=s.index('func _prepare_scene_shop_gameplay');b=s.index('\nfunc commit_scene_shop_purchase',a)
body=s[a:b]
body=body.replace('var raw: Variant', 'var t:=Time.get_ticks_usec()\n\tvar raw: Variant').replace('if not raw is Dictionary','_trace_preview("catalog",t)\n\tif not raw is Dictionary').replace('var captured: Dictionary', 't=Time.get_ticks_usec()\n\tvar captured: Dictionary').replace('if not captured.get','_trace_preview("capture_consequence",t)\n\tif not captured.get').replace('var gameplay :=', 't=Time.get_ticks_usec()\n\tvar gameplay :=').replace('if not _SCENE_EVENT._equal(_desktop_snapshot_view().get("consequence"), captured.value.state)', '''_trace_preview("gameplay_view",t)
	t=Time.get_ticks_usec()
	var desktop := _desktop_snapshot_view()
	_trace_preview("desktop_view",t)
	t=Time.get_ticks_usec()
	var same := _SCENE_EVENT._equal(desktop.get("consequence"),captured.value.state)
	_trace_preview("typed_equality",t)
	if not same''').replace('return _SCENE_SHOP_RULES.prepare_purchase(gameplay, raw, quantity, supportz_effect)','''t=Time.get_ticks_usec()
	var result := _SCENE_SHOP_RULES.prepare_purchase(gameplay, raw, quantity, supportz_effect)
	_trace_preview("rules",t)
	return result''')
body+='''\nfunc _trace_preview(label: String, start: int) -> void:
	var elapsed:=Time.get_ticks_usec()-start
	if Engine.has_meta("trace_shop_preview"):
		var trace: Dictionary=Engine.get_meta("trace_shop_preview")
		trace[label]=[1,elapsed]
\n'''
s=s[:a]+body+s[b:]
s=s.replace('var context := capture_scene_shop_context()\n\tif not context.ok: return context\n\tvar prepared :=', 'var t:=Time.get_ticks_usec()\n\tvar context := capture_scene_shop_context()\n\t_trace_preview("context",t)\n\tif not context.ok: return context\n\tvar prepared :=')
(p/'GameState-profile.txt').write_text(s)
s=(p.parent/'save.gd').read_text().replace('var start:=Time.get_ticks_usec()','var trace := {}\n\t\t\t\t\tEngine.set_meta("trace_shop_preview",trace)\n\t\t\t\t\tvar start:=Time.get_ticks_usec()').replace('var drawn:=Time.get_ticks_usec()','var drawn:=Time.get_ticks_usec()\n\t\t\t\t\tEngine.remove_meta("trace_shop_preview")\n\t\t\t\t\tprint("TRACE ",JSON.stringify([action,key,trace]))')
(p/'save.gd').write_text(s)
