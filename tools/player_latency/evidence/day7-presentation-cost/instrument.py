from pathlib import Path
p=Path('caption.txt').read_text()
a=p.index('func configure_presentation(')
b=p.index('\nfunc ',a+5)
s=p[a:b]
s=s.replace('\n\tvar next_theme', '\n\tvar stamps := [Time.get_ticks_usec()]\n\tvar next_theme')
for marker in ['if is_instance_valid(transport_rail)', 'var metrics_changed', '_layout_self_talk()', '_apply_story_fonts()', '_configure_speech_status()', '_configure_history_presentation()', 'if is_instance_valid(canvas):']:
    assert s.count('\n\t'+marker)==1,marker
    s=s.replace('\n\t'+marker,'\n\tstamps.append(Time.get_ticks_usec())\n\t'+marker)
for marker in ['canvas.theme = next_theme','if metrics_changed or first_mount:', 'canvas.queue_redraw()']:
    s=s.replace('\n\t\t'+marker,'\n\t\tstamps.append(Time.get_ticks_usec())\n\t\t'+marker)
s=s.replace('\n\treturn true','''
		stamps.append(Time.get_ticks_usec())
		if Engine.has_meta("caption_costs"):
			Engine.get_meta("caption_costs").call([locale,text_percent,palette,high_contrast,colour_preset,large_targets,day,font_style,_dating_overlay,metrics_changed,first_mount],stamps)
	return true''')
Path('timed.txt').write_text(p[:a]+s+p[b:])
