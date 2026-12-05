from pathlib import Path
import re
p=Path(__file__).resolve().parent
targets={
 'caption':['configure_presentation','_layout_stack','_measure_leaves','_apply_story_fonts','_layout_self_talk','_refresh_dating_overlay','_sync_transport','_ready'],
 'style':['_attach_layout','create_layout'],
 'rail':['configure_presentation','_apply_projection'],
 'bridge':['_prepare_witnessed_style','publish_scene_activation'],
 'art':['refresh_art']}
for key,methods in targets.items():
 for version in ['base','three']:
  s=(p/'original'/f'{key}-{version}.txt').read_text()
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
  (p/'src'/f'{key}-{version}.txt').write_text(s)
