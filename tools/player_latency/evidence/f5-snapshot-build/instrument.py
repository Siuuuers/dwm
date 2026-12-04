from pathlib import Path
import subprocess,sys
root=Path(__file__).resolve().parent
rev, label=sys.argv[1:]
def source(path):return subprocess.check_output(["git","show",f"{rev}:{path}"],text=True)
p="autoload/SaveManager.gd"
t=source(p);a=t.index("func _prepare_backup_capture()");b=t.index("\nfunc ",a+5);section=t[a:b]
needle='var built: Dictionary = RUN_SNAPSHOT_SCHEMA.build(_compose_live_checkpoint_input(inputs["snapshot_input"]),'
assert section.count(needle)==1
section=section.replace(needle,'''var trace:=OS.get_environment("DWM_SAVE_LOAD_PROFILE")=="1"
	var ticks:=Time.get_ticks_usec()
	var normalized:=_compose_live_checkpoint_input(inputs["snapshot_input"])
	var norm_us:=Time.get_ticks_usec()-ticks
	if trace: Engine.set_meta("f5_build_timings",{})
	ticks=Time.get_ticks_usec()
	var built: Dictionary = RUN_SNAPSHOT_SCHEMA.build(normalized,''')
section=section.replace('if not built.get("ok", false):','''if trace:
		var entry:Dictionary=Engine.get_meta("f5_build_timings")
		entry["build"]=Time.get_ticks_usec()-ticks
		entry["normalize"]=norm_us
		print("BUILD ",JSON.stringify(entry))
		Engine.remove_meta("f5_build_timings")
	if not built.get("ok", false):''')
(root/f'{label}-SaveManager.gd').write_text(t[:a]+section+t[b:])
p='scripts/domain/run/RunSnapshotSchema.gd';t=source(p)
regions=[('build_scene','var live := validate_scene_input_fields','live'),('build_scene','var player_board: Dictionary','board'),('build_scene','var player_reading: Dictionary','reading'),('build_scene','var checked := validate(snapshot)','output'),('validate_scene_input_fields','var primitive := validate_primitive_tree','input_primitives'),('_validate_scene_observed_body','var primitive := validate_primitive_tree','output_primitives')]
for method,needle,key in regions:
 a=t.index('static func '+method+'('); b=t.index('\nstatic func ',a+10);part=t[a:b];lines=part.splitlines(True)
 i=next(i for i,line in enumerate(lines) if line.startswith('\t'+needle))
 lines[i:i+1]=[f'\tvar tick_{key}:=Time.get_ticks_usec()\n',lines[i],f'\tif Engine.has_meta("f5_build_timings"): Engine.get_meta("f5_build_timings")["{key}"]=Time.get_ticks_usec()-tick_{key}\n']
 t=t[:a]+''.join(lines)+t[b:]
(root/f'{label}-RunSnapshotSchema.gd').write_text(t)
