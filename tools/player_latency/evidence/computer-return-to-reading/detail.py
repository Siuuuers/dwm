import pathlib,subprocess
root=pathlib.Path(__file__).parent
def git(*args,input=None):
 return subprocess.check_output(['git',*args],input=input).decode().strip()
def trace(path,plans):
 t=subprocess.check_output(['git','show','86604a57:'+path]).decode()
 for fn,ops in plans.items():
  start=t.index('func '+fn+'(');end=t.find('\nfunc ',start+1);end=len(t) if end<0 else end
  part=t[start:end]
  for i,(label,needle) in enumerate(ops):
   lines=part.splitlines(keepends=True);idx,=[idx for idx,l in enumerate(lines) if l.strip()==needle]
   line=lines[idx]; indent=line[:len(line)-len(line.lstrip())]
   lines[idx]=indent+f'var close_tick_{i} := Time.get_ticks_usec()\n'+line+indent+f'if Engine.has_meta("close_spans"): Engine.get_meta("close_spans").append(["{label}",Time.get_ticks_usec()-close_tick_{i}])\n'
   part=''.join(lines)
  t=t[:start]+part+t[end:]
 blob=git('hash-object','-w','--stdin',input=t.encode());git('update-index','--cacheinfo',f'100644,{blob},{path}')
git('read-tree','86604a57')
trace('autoload/ApplicationBootstrap.gd',{'close_scene_computer':[
 ('Prepare launcher close','var home: Dictionary = desktop.prepare_scene_close()'),('Release caption hold (inclusive)','var released: Dictionary = _target(&"DialogicBridge").release_computer_captions(host)'),('Return launcher home','var home: Dictionary = desktop.return_home()'),('Close Challenge panel','if panel != null: panel.close_panel()'),('Hide Computer (inclusive)','host.set_computer_open(false)')]})
trace('autoload/DialogicBridge.gd',{'release_computer_captions':[('Resume presentation','var released: Dictionary = _set_presentation_paused(prior_paused)'),('Verify resumed frontier','var exact := _computer_frontier_matches(prior_paused)'),('Notify caption listeners','computer_hold_changed.emit()')]})
trace('scripts/ui/SceneHost.gd',{'set_computer_open':[('Update mount visibility','_update_computer_visibility()'),('Refresh host presentation','_refresh_presentation()'),('Update scene controls','_update_controls()')]})
trace("scripts/ui/witnessed/WitnessedCaptionLayer.gd",{"_on_computer_hold_changed":[("Retire caption input","accept_input.retire_input()"),("Synchronize caption processing","_sync_native_processing()"),("Synchronize caption controls (inclusive)","_sync_transport()")]})
path="scripts/ui/witnessed/WitnessedCaptionLayer.gd"
t=subprocess.check_output(["git","show",":"+path]).decode()
a=t.index("func _sync_transport()"); b=t.index("\nfunc ",a+1)
fn=t[a:b]
for method in ("_transport_admitted","_presented_line_admitted","_load_admitted","_history_admitted","_save_admitted","_settings_admitted","_can_request_next_on_current_line"):
 fn=fn.replace(method+"()", '_time_close_guard("'+method+'", '+method+')')
t=t[:a]+fn+"""
func _time_close_guard(label: String, predicate: Callable) -> bool:
	if not Engine.has_meta("close_spans"): return predicate.call()
	var tick := Time.get_ticks_usec()
	var value: bool = predicate.call()
	Engine.get_meta("close_spans").append([label, Time.get_ticks_usec()-tick])
	return value
"""+t[b:]
blob=git("hash-object","-w","--stdin",input=t.encode());git("update-index","--cacheinfo",f"100644,{blob},{path}")
sha=git('commit-tree',git('write-tree'),'-p','86604a57','-m','Instrument Computer close phases for timing only');(root/'detail.sha').write_text(sha+'\n')
