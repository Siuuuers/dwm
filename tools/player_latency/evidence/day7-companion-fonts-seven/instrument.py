from pathlib import Path
import re
p=Path(__file__).resolve().parent
targets={
 'caption':['configure_presentation','_layout_stack','_measure_leaves','_apply_story_fonts','_layout_self_talk','_refresh_dating_overlay','_sync_transport','_ready'],
 'style':['_attach_layout','create_layout'],
 'rail':['configure_presentation','_apply_projection'],
 'bridge':['_prepare_witnessed_style','publish_scene_activation'],
 'art':['refresh_art']}
targets['bridge'] += ['capture_current_bilingual_presentation','get_scene_caption_memory','_scene_day_history','capture_self_talk_presentation','apply_scene_arrival_audio']
targets['caption'] += ['_project_scene_caption_memory','_refresh_bilingual_caption','_on_text_started']
targets['adapter'] = ['restore_scene_frontier']
for key,methods in targets.items():
 for version in ['only']:
  s=(p/'clean'/f'{key}.txt').read_text()
  for name in methods:
   marker='func '+name+'(';start=s.index('\n'+marker)+1
   end=s.index('\n',s.index(':',s.index(' -> ',start)))
   sig=s[start:end]
   part=s[end:s.find('\nfunc ',end) if '\nfunc ' in s[end:] else len(s)]
   assert 'await ' not in part,(key,name)
   args=sig[len(marker):sig.index(') -> ')]
   argnames=[re.match(r'\s*(\w+)',x)[1] for x in args.split(',') if x.strip()]
   returns=not sig.endswith('-> void:')
   call='bench_'+name+'('+', '.join(argnames)+')'
   timed=sig+'\n\tvar start_us := Time.get_ticks_usec()\n\t'+('var result = ' if returns else '')+call+'\n\tif Engine.has_meta("day7_span"): Engine.get_meta("day7_span").call("'+key+'.'+name+'",start_us,Time.get_ticks_usec())\n'
   if returns:timed+='\treturn result\n'
   s=s[:start]+timed+'\n'+sig.replace(marker,'func bench_'+name+'(')+s[end:]
  (p/'traced'/f'{key}.txt').write_text(s)
