from pathlib import Path
def mark(filename,method,markers):
 p=Path(filename);s=p.read_text();a=s.index('func '+method+'(');b=s.index('\nfunc ',a+1);part=s[a:b]
 for needle,label in markers:
  needle='\t'+needle
  assert part.count(needle)==1,(method,needle)
  prefix='\tvar tick := Time.get_ticks_usec()\n' if label is None else '\tif Engine.has_meta("computer_trace"):\n\t\tEngine.get_meta("computer_trace").append(["'+label+'",Time.get_ticks_usec()-tick])\n\ttick=Time.get_ticks_usec()\n'
  part=part.replace(needle,prefix+needle,1)
 p.write_text(s[:a]+part+s[b:])
mark('autoload/ApplicationBootstrap.gd','_ensure_scene_desktop',[('var game :=',None),('var admitted:', 'Capture live session'),('var contacts:', 'Validate live session'),('desktop = load(', 'Configure ports'),('desktop.name =','Load and instantiate Computer scene'),('mount.add_child(desktop)','Configure navigation and shell'),('mount.resized.connect','Mount desktop'),('return {"ok": true, "value": desktop}','Layout mounted desktop')])
mark('scripts/ui/ComputerDesktop.gd','_ready',[('custom_minimum_size =',None),('if desktop_art != null:', 'Read desktop art'),('_build_shell()', 'Bind shell input'),('resized.connect(queue_redraw)','Construct shell'),('_refresh_launcher()','Layout and scrolling'),('_foreground_eligible =','Refresh launcher'),('var saves :=','Clock and bootstrap')])
mark('autoload/ApplicationBootstrap.gd','open_scene_apps',[('if not _scene_host_admitted',None),('var prepared :=','Desktop admission'),('var held :=','Ensure desktop (inclusive)'),('if not held.get','Hold captions for launcher'),('var home:','Show desktop'),('var panel:','Return home'),('return {"ok": true}', 'Reveal and focus launcher')])
mark('autoload/ApplicationBootstrap.gd','open_scene_computer',[('if not _scene_host_admitted',None),('var cue:','Configure challenge runtime'),('var captured:', 'Admit caption challenge'),('if not captured.get','Capture challenge command'),('var mount:', 'Begin challenge presentation'),('var held :=','Build and bind challenge panel'),('if not held.get','Hold captions for challenge'),('panel.configure_scene(', 'Show challenge host'),('if not panel.open_panel():','Configure challenge view'),('return {"ok": true}', 'Open challenge panel')])
mark('scripts/ui/SceneChallengePanel.gd','refresh',[('if not is_instance_valid(_port)',None),('var value:','Read challenge owner'),('if _host != value.host:','Validate challenge view'),('if not worksheet.present','Configure challenge controls'),('public_view = value','Present worksheet'),('return true','Publish challenge view')])
