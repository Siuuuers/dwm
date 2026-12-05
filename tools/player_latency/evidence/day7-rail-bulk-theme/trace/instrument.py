from pathlib import Path
p=Path(__file__).resolve().parent
def instrument(s):
 a=s.index('func _apply_story_fonts()');b=s.index('\nfunc ',a+1);part=s[a:b]
 part=part.replace('var row :=','var started := Time.get_ticks_usec()\n\tvar overrides := 0\n\tvar row :=').replace('if item.leaf.get_theme_font(role) != font: item.leaf.add_theme_font_override(role, font)','if item.leaf.get_theme_font(role) != font:\n\t\t\t\toverrides += 1\n\t\t\t\titem.leaf.add_theme_font_override(role, font)')
 part=part.rstrip()+'\n\tif Engine.has_meta("restore_clock"):\n\t\tprint("FONT_WORK ",JSON.stringify([Time.get_ticks_usec()-started,overrides,_locale,_font_style,_text_percent]))\n\n'
 return s[:a]+part+s[b:]
if __name__=='__main__':(p/'base.txt').write_text(instrument((p.parent/'src/caption-base.txt').read_text()))
