from pathlib import Path
import subprocess
import sys

game=Path(sys.argv[1])
rev=sys.argv[2]
for file,method,anchors in [
 ('scripts/ui/MenuScene.gd','_close_gallery',[
 ('close_gallery','if is_instance_valid(_gallery_instance) and not _gallery_instance.close_for_title_host(): return false'),
 ('hide_host','_gallery_host.hide()'),('navigation','_update_title_destination()'),('focus','if not _title_transition: _gallery_button.grab_focus()')]),
 ('scripts/ui/GalleryScene.gd','close_for_title_host',[('reset','_set_replay_status("")'),('hide_gallery','hide()')])
]:
    s=subprocess.check_output(['git','-C',game,'show',f'{rev}:{file}'],text=True)
    i=s.index(f'func {method}(')
    j=s.index('\nfunc ',i)
    chunk=s[i:j]
    for label,anchor in anchors:
        key='\t'+anchor+'\n'
        assert chunk.count(key)==1,(file,label)
        chunk=chunk.replace(key,'\tvar trace_'+label+' := Time.get_ticks_usec()\n'+key+'\tprint("SECTION '+label+' ", Time.get_ticks_usec()-trace_'+label+')\n')
    (game/file).write_text(s[:i]+chunk+s[j:])
