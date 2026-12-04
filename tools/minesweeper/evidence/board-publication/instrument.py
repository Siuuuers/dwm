from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def measure(start,end,markers,var):
    global s
    a=s.index('func '+start+'(');b=s.index('\nfunc '+end+'(',a)
    body=s[a:b]
    for i,mark in enumerate(markers):
        key='\n\t'+mark
        assert body.count(key)==1, mark
        insert=f'\n\tvar clock{i}:=Time.get_ticks_usec()'
        if i==len(markers)-1:
            insert+='\n\t'+var+'=['+','.join(f'clock{j+1}-clock{j}' for j in range(i))+']'
        body=body.replace(key,insert+key)
    s=s[:a]+body+s[b:]
measure('dispatch','has_pending_settlement',['_accepted_routine_context = {}','var issued: Dictionary','var issued_value: Dictionary','if not result.get("ok", false):','var after_commit :=','_adopt(after_commit.value)','var settled :=','return _published_projection()'],'bench_dispatch')
measure('_read_owner','_derive_routine_context',['var active_board_token:','if not state_result.get(','var projected: Dictionary','var configuration :=','var terminal_foresight:','if identity is Dictionary:','return {"ok": true, "value": {'],'bench_read')
s=s.replace('func dispatch(', 'var bench_dispatch:Array=[]\nvar bench_read:Array=[]\n\nfunc dispatch(',1)
p.write_text(s)
