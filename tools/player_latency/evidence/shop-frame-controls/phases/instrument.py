import re,sys
from pathlib import Path
p=Path(__file__).resolve().parent
root=Path(sys.argv[1])
s=(root/'scripts/ui/ShopApp.gd').read_text()
methods=['_select_item','_cancel_contacts','_render_selection','_refresh_balances','_provider_can_purchase','_wire_focus','_measure_information','_verify_dock_fit','_draw_plate']
for name in methods:
 m=re.search(r'^func '+name+r'\((.*?)\) -> (void|bool):$',s,re.M)
 assert m,name
 args=', '.join(x.split(':',1)[0].strip() for x in m[1].split(',') if x)
 call=f'_timed_original{name}({args})'
 code=m[0]+f'\n\tif not has_meta("trace_shop_frame"):'
 if m[2]=='void':code+=f'\n\t\t{call}\n\t\treturn'
 else:code+=f'\n\t\treturn {call}'
 code+='\n\tvar tick := Time.get_ticks_usec()\n\t'+('var answer := ' if m[2]=='bool' else '')+call
 code+=f'\n\tvar duration := Time.get_ticks_usec()-tick\n\tvar trace: Dictionary = get_meta("trace_shop_frame")\n\tvar row: Array = trace.get("{name}", [0,0])\n\trow[0]+=1\n\trow[1]+=duration\n\ttrace["{name}"]=row'
 if m[2]=='bool':code+='\n\treturn answer'
 code+='\n\n'+m[0].replace('func '+name,'func _timed_original'+name)
 s=s[:m.start()]+code+s[m.end():]
(p/'ShopApp-profile.txt').write_text(s)
s=(p.parent/'save.gd').read_text().replace('var start:=Time.get_ticks_usec()','var trace := {}\n\t\t\t\t\tshop.set_meta("trace_shop_frame",trace)\n\t\t\t\t\tvar start:=Time.get_ticks_usec()').replace('var drawn:=Time.get_ticks_usec()','var drawn:=Time.get_ticks_usec()\n\t\t\t\t\tshop.remove_meta("trace_shop_frame")\n\t\t\t\t\tprint("TRACE ",JSON.stringify([action,key,trace]))')
(p/'save.gd').write_text(s)
