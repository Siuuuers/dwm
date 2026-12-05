from pathlib import Path
import re
p=Path(__file__).resolve().parent;root=p.parent
def add_trace(s):
 return s+'''
func _record_launch(name: String, tick: int) -> void:
	var elapsed := Time.get_ticks_usec() - tick
	if Engine.has_meta("mine_launch_trace"):
		var trace: Dictionary=Engine.get_meta("mine_launch_trace")
		var row: Array=trace.get(name,[0,0])
		row[0]+=1
		row[1]+=elapsed
		trace[name]=row
'''
for v in ['base','three']:
 s=(root/f'src/desktop-{v}.txt').read_text()
 a=s.index('func open_app(');b=s.index('\nfunc prepare_scene_close',a);body=s[a:b]
 for label,before,after in [('scene_load','var scene := load(record.scene) as PackedScene','if scene == null:'),('instantiate','app = scene.instantiate()','if app_id == &"settings":'),('attach_ready','app_window_host.add_child(app)','app_window_host.add_child(app)'),('configure','var scene_prepared: Variant = _scene_app_prepare.call(app_id, app)','configured = scene_prepared if'),('footer','app.set_footer_host(app_footer_slot)','app.set_footer_host(app_footer_slot)'),('show','app.show_window()','app.show_window()')]:
  lines=body.splitlines();n=next(i for i,l in enumerate(lines) if l.strip()==before);m=next(i for i,l in enumerate(lines[n:],n) if l.strip().startswith(after));indent=lines[n][:len(lines[n])-len(lines[n].lstrip())];lines.insert(m+(before==after),indent+f'_record_launch("{label}", tick_{label})');lines.insert(n,indent+f'var tick_{label} := Time.get_ticks_usec()');body='\n'.join(lines)+'\n'
 (p/f'desktop-{v}.txt').write_text(add_trace(s[:a]+body+s[b:]))
s=(p/'panel-original.txt').read_text()
for name in ['_configure_context','_measure','_receive','set_layout_height']:
 m=re.search('^func '+name+r'\((.*?)\) -> (bool|Dictionary):$',s,re.M|re.S);assert m,name
 args=', '.join(x.split(':',1)[0].strip() for x in m[1].split(',') if x)
 body=f'{m[0]}\n\tvar tick:=Time.get_ticks_usec()\n\tvar measured_value:={name}_inner({args})\n\t_record_launch("panel{name}",tick)\n\treturn measured_value\n\n'+m[0].replace('func '+name+'(','func '+name+'_inner(')
 s=s[:m.start()]+body+s[m.end():]
(p/'panel-profile.txt').write_text(add_trace(s))
s=(root/'save.gd').read_text().replace('await timed_click(desktop.launcher_buttons[app_id], str(app_id))','''var trace: Dictionary={}
		if app_id==&"minesweeper": Engine.set_meta("mine_launch_trace",trace)
		await timed_click(desktop.launcher_buttons[app_id], str(app_id))
		if app_id==&"minesweeper":
			Engine.remove_meta("mine_launch_trace")
			print("TRACE ",JSON.stringify(trace))
			var pixels:=root.get_texture().get_image()
			var hashes: Array=[]
			for part: Control in [desktop.app_scroll,desktop.app_footer_slot]:
				var rect:=Rect2i(part.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,part.size))
				if not rect.has_area():quit(12);return
				var hash:=HashingContext.new()
				hash.start(HashingContext.HASH_SHA256)
				hash.update(pixels.get_region(rect).get_data())
				hashes.append([str(rect),hash.finish().hex_encode()])
			var panel: Control=desktop._cached_app_windows[app_id].panel
			var footer: Array=[]
			for button in desktop.app_footer_slot.find_children("*","BaseButton",true,false):
				if button.is_visible_in_tree():footer.append([button.text,button.accessibility_name,button.disabled,button.focus_mode])
			print("BOARD ",JSON.stringify([hashes,footer,panel.public_view]))''')
s=s.replace('print("CONTROLS ",JSON.stringify([app_id,controls]))', '''print("CONTROLS ",JSON.stringify([app_id,controls]))
		var owner:=root.gui_get_focus_owner()
		print("FOCUS ",JSON.stringify([app_id,owner.get_class(),owner.accessibility_name,owner.get_index(),str(owner.position)]))''')
(p/'save.gd').write_text(s)
