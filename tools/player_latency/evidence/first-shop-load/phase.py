from pathlib import Path
p=Path('scripts/ui/ComputerDesktop.gd'); s=p.read_text();a=s.index('func open_app(');b=s.index('\nfunc ',a+1);f=s[a:b]
markers=[('var app: Node','admitted'),('var scene := load','before_load'),('if scene == null','loaded'),('if app_id == &"settings":','instantiated'),('var configured: Dictionary','attached'),('if not configured.get','configured'),('if app.has_method("prepare_show_window")','before_prepare'),('if _host_state != null:\n\t\tvar opened','prepared'),('_active_id = app_id','navigated'),('app.show_window()','launcher_refreshed'),('return {"ok": true, "value": {"app": app}}','shown')]
for needle,label in markers:
 i=f.index(needle); start=f.rfind('\n',0,i)+1; indent=f[start:i];assert not indent.strip()
 f=f[:start]+indent+'if app_id == &"shop": print("SHOP_STAGE '+label+' ",Time.get_ticks_usec())\n'+f[start:]
p.write_text(s[:a]+f+s[b:])
