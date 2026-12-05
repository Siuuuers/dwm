from pathlib import Path
p=Path(__file__).resolve().parent
s=(p/'base.txt').read_text()
for func,entries in {
 '_start_scene_restore_native':[('var styled :=','style.begin'),('if not styled.get','style.end'),('var arrival_audio:','audio.begin'),('if not arrival_audio.ok','audio.end'),('var installed:','frontier.begin'),('_scene_restore.in_call = false','frontier.end')],
 'publish_scene_activation':[('var checked :=','validate.begin'),('if not checked.ok','validate.end'),('READ_ONLY.freeze(_scene_restore)','freeze.begin'),('scene_art_changed.emit()','art.begin'),('reading_session_changed.emit()','reading.begin'),('return {"ok": true}\n','reading.end')],
}.items():
 a=s.index('\nfunc '+func+'(');b=s.index('\nfunc ',a+1);section=s[a:b]
 for needle,label in entries:
  i=section.index('\n\t'+needle)+1
  section=section[:i]+'\tif Engine.has_meta("restore_clock"): Engine.get_meta("restore_clock").call("'+label+'")\n'+section[i:]
 s=s[:a]+section+s[b:]
(p/'trace.txt').write_text(s)
