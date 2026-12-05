from pathlib import Path
p=Path(__file__).resolve().parent
def instrument(file,method,end,marks):
 s=(p/(file+'.txt')).read_text();a=s.index(method);b=s.index(end,a);part=s[a:b]
 for needle,expr in marks:
  i=part.index(needle);start=part.rfind('\n',0,i)+1;indent=part[start:i];assert not indent.strip()
  part=part[:start]+indent+'if Engine.has_meta("restore_clock"): Engine.get_meta("restore_clock").call('+expr+')\n'+part[start:]
 (p/(file+'-trace.txt')).write_text(s[:a]+part+s[b:])
instrument('style','func create_layout','func _attach_layout',[
 ('var base_layer_info','"base.layout.begin"'),('base_scene.name =','"base.layout.created"'),('var layer :=','"layer."+str(layer_id)+".begin"'),('base_scene.add_layer','"layer."+str(layer_id)+".created"'),('base_scene.set_meta','"layers.end"')])
instrument('art','static func get_texture','static func uses_split_panels',[
 ('if not ResourceLoader.exists','"texture."+asset_id+".begin"'),('if texture == null or (expected','"texture."+asset_id+".ready"')])
