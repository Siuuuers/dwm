from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
if p.name=='coordinator.gd':
    a=s.index('func _routine_command(');b=s.index('func _visibility_command(',a);f=s[a:b]
    keys=['var keys:','var ledger_hit :=','var verify :=','var captured:','var reduced:','if not reduced.get(','return _board_state.apply_board_command(']
    for i,k in enumerate(keys):
        key='\n\t'+k;assert f.count(key)==1,k
        f=f.replace(key,f'\n\tvar t{i}:=Time.get_ticks_usec()'+key)
    f=f.replace('return _board_state.apply_board_command(', 'var answer:=_board_state.apply_board_command(').rstrip()
    f+='\n\tbench_routine=['+','.join(f't{i+1}-t{i}' for i in range(6))+',Time.get_ticks_usec()-t6]\n\treturn answer\n\n\n'
    s=s[:a]+'var bench_routine:Array=[]\n\n'+f+s[b:]
else:
    a=s.index('func apply_board_command(');b=s.index('func prepare_board_command(',a);f=s[a:b]
    f=f.replace('\tvar prepared :=','\tvar t0:=Time.get_ticks_usec()\n\tvar prepared :=').replace('\treturn _commit(', '\tvar t1:=Time.get_ticks_usec()\n\tvar result:=_commit(').rstrip()
    f+='\n\tbench_commit=[t1-t0,Time.get_ticks_usec()-t1]\n\treturn result\n\n\n';s=s[:a]+'var bench_commit:Array=[]\n\n'+f+s[b:]
p.write_text(s)
