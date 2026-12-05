from pathlib import Path
p=Path(__file__).resolve().parent
def instrument(s):
 a=s.index('func configure_presentation(locale:');b=s.index('\nfunc ',a+1);part=s[a:b]
 needle='\tvar next_theme :=';part=part.replace(needle,'\tvar marks := [Time.get_ticks_usec()]\n'+needle)
 for label in ['if next_theme == null:', 'var metrics_changed :=','_apply_story_fonts()','_configure_speech_status()','_configure_history_presentation()','if is_instance_valid(canvas):','return true']:
  needle='\n\t'+label;assert needle in part;part=part.replace(needle,'\n\tmarks.append(Time.get_ticks_usec())'+needle)
 part=part.replace('\n\treturn true','\n\tif Engine.has_meta("restore_clock"): print("THEME_WORK ",JSON.stringify(marks))\n\treturn true')
 return s[:a]+part+s[b:]
if __name__=='__main__':(p/'theme.txt').write_text(instrument((p.parent/'src/caption-base.txt').read_text()))
