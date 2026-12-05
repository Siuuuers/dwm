from pathlib import Path
import re
p=Path(__file__).resolve().parent
import sys
v=sys.argv[1];s=(p/'src'/f'profile-{v}.txt').read_text()
for name in ('prepare_preferences','_validate_preference_groups','_check_candidate','_guard','_profile_text_validator','_persist_candidate','_build_publication','_publish','set_preference','_commit_profile_candidate','_with_profile_snapshot'):
    m=re.search(r'^func '+name+r'\((.*?)\) -> (\w+):$',s,re.M)
    assert m,name
    args=', '.join(x.strip().split(':')[0] for x in m[1].split(','))
    header=m[0];void=m[2]=='void'
    call='bench_'+name+'('+args+')'
    body='\n\tvar started := Time.get_ticks_usec()\n\t'+(call if void else 'var result = '+call)
    body+='\n\tif Engine.has_meta("auto_trace"): Engine.get_meta("auto_trace").call("'+name+'",started,Time.get_ticks_usec())'
    if not void:body+='\n\treturn result'
    s=s[:m.start()]+header+body+'\n\n'+header.replace('func '+name,'func bench_'+name)+s[m.end():]
for line,label in [('var disk := PROFILE_FILE._encode_validated(candidate)','encode'),('var emitted: Dictionary = WRITER.stringify(disk.value)','stringify'),('var written: Dictionary = _storage.call(&"write_atomic", "profile.json", emitted["value"], validator)','atomic_write')]:
    assert s.count(line)==1
    s=s.replace(line,'var '+label+'_start := Time.get_ticks_usec()\n\t'+line+'\n\tif Engine.has_meta("auto_trace"): Engine.get_meta("auto_trace").call("'+label+'",'+label+'_start,Time.get_ticks_usec())')
(p/'traced'/('profile-'+v+'.txt')).write_text(s)
