from pathlib import Path
import re
root=Path.cwd()
items={'scripts/ui/ContactListApp.gd': ['_apply_typography','_present','_ready'],
       'scripts/application/contact/ContactsPresentationPort.gd': ['get_projection']}
for file, methods in items.items():
    path=root/file
    src=path.read_text()
    for name in methods:
        match=re.search(r'^func '+name+r'\((.*?)\) -> (\w+):',src,re.M)
        args=[part.split(':')[0].strip() for part in match[1].split(',') if part]
        call='_trace_original'+name+'('+', '.join(args)+')'
        ret=match[2]
        lines=['var started := Time.get_ticks_usec()', ('var trace_result: '+ret+' = ' if ret!='void' else '')+call,
               'if Engine.has_meta(&"contacts_trace_action"):',
               '\tprint("CONTACT_PHASE ", Engine.get_meta(&"contacts_trace_action"), " '+name+' ", Time.get_ticks_usec() - started)']
        if ret!='void': lines.append('return trace_result')
        wrapped=match[0]+'\n\t'+'\n\t'.join(lines)+'\n\n'+match[0].replace('func '+name,'func _trace_original'+name)
        src=src[:match.start()]+wrapped+src[match.end():]
    path.write_text(src)
