import sys
from pathlib import Path
path=Path(sys.argv[1])
s=path.read_text()
start=s.index('func present(accepted:')
end=s.index('func _valid(',start)
body=s[start:end]
anchors=['if not _valid(accepted)', 'var measured := _measure(', 'if measured.is_empty()', 'register.present(accepted.register)', 'if not worksheet.set_view_scope(', 'worksheet.present(accepted.board)', 'public_view = accepted','if assignments_changed and worksheet.information_sheet','_apply_availability()','presentation_changed.emit()', 'return true']
for i,a in enumerate(anchors):
    needle='\n\t'+a
    assert body.count(needle)==1
    marker='var t0:=Time.get_ticks_usec()' if i==0 else f'var t{i}:=Time.get_ticks_usec()'
    if i==len(anchors)-1:
        marker+='\n\tbench_parts=['+','.join(f't{n+1}-t{n}' for n in range(i))+']'
    body=body.replace(needle,'\n\t'+marker+needle)
path.write_text(s[:start]+'var bench_parts:Array=[]\n'+body+s[end:])
