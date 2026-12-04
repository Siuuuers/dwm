import pathlib,subprocess
p=pathlib.Path(__file__).parent
paths={
'menu':('scripts/ui/MenuScene.gd',{
'_on_new_acc_pressed':[('if not await _prepare_title_destination','menu_enter'),('if not _title_source_alive','destination_ready'),('var prepared:','prepare_action'),('if not _finish_new_acc_transition','action_prepared')],
'_commit_new_acc':[('if not await _present_new_acc_busy','busy_enter'),('var result :=','busy_finished'),('_cancel_new_acc()\n\tif _finish','commit_returned')],
}),
'save':('autoload/SaveManager.gd',{
'_start_scene_new_run_in_memory':[('var issued:', 'issue_identity'),('var allocated:', 'allocate'),('var committed:', 'commit_allocation'),('var input:', 'snapshot_input'),('var reading:', 'initial_checkpoint'),('var built :=','build_snapshot'),('var plans :=','prepare_plans'),('return _run_scene_restore_transaction','transaction')],
'_prepare_scene_new_run_plans':[('var profile:', 'profile_plan'),('var narrative:', 'narrative_plan'),('var audio_context', 'audio_context'),('var inputs', 'other_plans')],
'_drive_scene_restore_activation_owned':[('var begun:', 'begin_"+phase+"'),('live_session_ready.emit()', 'session_ready')],
}),
'adapter':('scripts/narrative/DialogicRuntimeAdapter.gd',{'_parse_scene_programme_source':[('var timeline :=','parse_enter'),('return timeline','parse_exit')]}),
'host':('scripts/ui/SceneHost.gd',{'_ready':[('var transition_layer','host_enter'),('_update_controls()','host_last_setup')]}),
}
for key,(path,funcs) in paths.items():
    s=subprocess.check_output(['git','show','86604a57:'+path]).decode()
    (p/'src'/f'{key}-base.txt').write_text(s)
    for func,marks in funcs.items():
        i=s.index('func '+func+'(')
        end=s.find('\nfunc ',i)
        body=s[i:end if end!=-1 else len(s)]
        for needle,label in marks:
            j=body.index(needle)
            line=body.rfind('\n',0,j)+1
            indent=body[line:j]
            assert indent.strip()=='', (func,needle,indent)
            body=body[:line]+indent+'if Engine.has_meta("opening_marks"): Engine.get_meta("opening_marks").append(["'+label+'", Time.get_ticks_usec()])\n'+body[line:]
        s=s[:i]+body+(s[end:] if end!=-1 else '')
    (p/'src'/f'{key}-trace.txt').write_text(s)
(p/'paths.txt').write_text(''.join(k+' '+v[0]+'\n' for k,v in paths.items()))
