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
paths['bridge']=('autoload/DialogicBridge.gd',{
    '_start_scene_restore_native':[('var styled :=','style_enter'),('if not styled.get','style_exit'),('var arrival_audio:', 'arrival_audio'),('if not arrival_audio.ok','audio_done'),('var installed:', 'frontier_enter'),('_scene_restore.in_call = false','frontier_returned')],
    '_confirm_scene_activation':[('var captured :=','confirm_enter'),('scene_activation_confirmed.emit','confirmed')],
    'publish_scene_activation':[('var checked :=','publish_enter'),('READ_ONLY.freeze','freeze'),('scene_art_changed.emit','art_changed'),('reading_session_changed.emit','reading_changed'),('return {"ok": true}\n','published')]
})
# The early published return is inline. Use the final two-line sequence instead.
paths['bridge'][1]['publish_scene_activation']=paths['bridge'][1]['publish_scene_activation'][:-1]
paths['native']=('addons/dialogic/Core/DialogicGameHandler.gd',{
    'start_timeline':[('(timeline as DialogicTimeline).process()', 'native_parse'),('_timeline_generation += 1','native_parsed'),('handle_next_event()', 'first_event')]
})
paths['adapter'][1]['start_timeline']=[('_dialogic.clear','clear_native'),('preference_reapply_requested.emit','reapply'),('var layout:', 'native_start'),('if _activity_phase == "starting"','native_returned')]
paths['style']=('addons/dialogic/Modules/Style/subsystem_styles.gd',{
    'load_style':[('var style :=','style_resolve'),('var signal_info','style_resolved'),('var new_layout','create_layout'),('if state_reload','layout_created')],
    'create_layout':[('var base_layer_info','base_info'),('if base_layer_info.path','base_instantiate'),('base_scene.name','base_instantiated'),('var layer :=','layer_"+layer_id+"'),('var layer_scene:', 'instantiate_"+layer_id+"'),('base_scene.add_layer','add_"+layer_id+"'),('base_scene.set_meta','layers_done')]
})
paths['art']=('scripts/data/ArtManifest.gd',{'get_texture':[('texture = load(path)', 'load_"+asset_id+"'),('if texture == null or (expected_size','loaded_"+asset_id+"')]})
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
