import re,sys,subprocess,os
from pathlib import Path
targets={
 'autoload/GameState.gd':['capture_run_snapshot_input','_scene_runtime_event_context','_admit_scene_target_owned','_commit_scene_target_owned','_advance_scene_registered_marker','prepare_scene_presentation_arrival','_scene_entry_node','prepare_scene_audio_arrival','validate_scene_entry_staging_source'],
 'autoload/DialogicBridge.gd':['dispatch_scene_event','prepare_day_entry','hold_scene_entry_source'],
 'scripts/application/narrative/SaveManagerNarrativeCheckpointPort.gd':['commit_scene_event'],
 'scripts/narrative/DialogicEntryManifest.gd':['scene_contract_tables'],
 'scripts/narrative/DialogicRuntimeAdapter.gd':['compile_runtime_scene_programme','_compile_scene_programme_observed_body'],
 'autoload/AudioManager.gd':['prepare_scene_admission'],
 'scripts/application/desktop/DesktopIdentityNonceIssuer.gd':['issue_deferred'],
 'scripts/domain/narrative/SceneEventContract.gd':['_sha']}
def git(*args,input=None):
    return subprocess.check_output(['git',*args],input=input,text=True).strip()
p=Path(__file__).resolve().parent
os.environ['GIT_INDEX_FILE']=str(p/'index')
git('read-tree','86604a57')
for path,names in targets.items():
    s=subprocess.check_output(['git','show','86604a57:'+path],text=True)
    for name in names:
        m=re.search(r'^(static )?func '+name+r'\(([^)]*)\) -> (\w+):',s,re.M);assert m,(name,path)
        prefix=m[1] or '';params=m[2];ret=m[3];call_args=', '.join(a.strip().split(':')[0].split('=')[0].strip() for a in params.split(',') if a.strip())
        timed='_bench_original'+name if name.startswith('_') else '_bench_original_'+name
        call=f'{timed}({call_args})'
        wrapper=f'''{m[0]}
	if not Engine.has_meta(&"story_choice_costs"):return {call}
	var start:=Time.get_ticks_usec()
	var result:{ret}={call}
	var elapsed:=Time.get_ticks_usec()-start
	var costs:Dictionary=Engine.get_meta(&"story_choice_costs")
	var row:Array=costs.get("{name}",[0,0])
	row[0]+=1
	row[1]+=elapsed
	costs["{name}"]=row
	return result

{prefix}func {timed}({params}) -> {ret}:'''
        s=s[:m.start()]+wrapper+s[m.end():]
    blob=git('hash-object','-w','--stdin',input=s);git('update-index','--add','--cacheinfo',f'100644,{blob},{path}')
sha=git('commit-tree',git('write-tree'),'-p','86604a57','-m','Trace inclusive story decision and checkpoint costs')
(p/'base.sha').write_text(sha+'\n')
