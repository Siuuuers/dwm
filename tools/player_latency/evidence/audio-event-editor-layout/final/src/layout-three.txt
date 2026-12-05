@tool
extends RefCounted


static func build(event: DialogicAudioEvent) -> void:
	event.add_header_edit('file_path', DialogicEvent.ValueType.FILE, {
			'left_text'		: 'Play',
			'file_filter' 	: "*.mp3, *.ogg, *.wav; Supported Audio Files",
			'placeholder' 	: "Nothing",
			'editor_icon' 	: ["AudioStreamMP3", "EditorIcons"]})
	event.add_header_edit('file_path', DialogicEvent.ValueType.AUDIO_PREVIEW)

	event.add_header_edit('channel_name', DialogicEvent.ValueType.DYNAMIC_OPTIONS, {
		'left_text'			:"on",
		"right_text"		: "channel.",
		'placeholder'		: '(One-Shot SFX)',
		'mode'				: 3,
		'suggestions_func' 	: event.get_audio_channel_suggestions,
		'validation_func'	: DialogicUtil.validate_audio_channel_name,
		'tooltip'			: 'Use an existing channel or type the name for a new channel.',
	})

	event.add_header_button('', event._open_audio_settings, 'Edit Audio Channels',
		event.editor_node.get_theme_icon("ExternalLink", "EditorIcons"))

	event.add_body_edit("set_fade_length", DialogicEvent.ValueType.BOOL_BUTTON,{
			"editor_icon"	: ["FadeCross", "EditorIcons"],
			"tooltip"		: "Overwrite Fade Length"
			},"!channel_name.is_empty() and has_channel_defaults()")
	event.add_body_edit('fade_length', DialogicEvent.ValueType.NUMBER, {'left_text':'Fade Time:'},
	'!channel_name.is_empty() and (not has_channel_defaults() or set_fade_length)')

	event.add_body_edit("set_volume", DialogicEvent.ValueType.BOOL_BUTTON,{
			"editor_icon"	: ["AudioStreamPlayer", "EditorIcons"],
			"tooltip"		: "Overwrite Volume"
			},"!file_path.is_empty() and has_channel_defaults()")
	event.add_body_edit('volume', DialogicEvent.ValueType.NUMBER, {'left_text':'Volume:', 'mode':2},
		'!file_path.is_empty() and (not has_channel_defaults() or set_volume)')
	event.add_body_edit("set_audio_bus", DialogicEvent.ValueType.BOOL_BUTTON,{
			"editor_icon"	: ["AudioBusBypass", "EditorIcons"],
			"tooltip"		: "Overwrite Audio Bus"
			},"!file_path.is_empty() and has_channel_defaults()")
	event.add_body_edit('audio_bus', DialogicEvent.ValueType.DYNAMIC_OPTIONS, {
		'left_text':'Audio Bus:',
		'placeholder'		: 'Master',
		'mode'				: 2,
		'suggestions_func' 	: DialogicUtil.get_audio_bus_suggestions,
	}, '!file_path.is_empty() and (not has_channel_defaults() or set_audio_bus)')
	event.add_body_edit("set_loop", DialogicEvent.ValueType.BOOL_BUTTON,{
			"editor_icon"	: ["Loop", "EditorIcons"],
			"tooltip"		: "Overwrite Loop"
			},"!channel_name.is_empty() and !file_path.is_empty() and has_channel_defaults()")
	event.add_body_edit('loop', DialogicEvent.ValueType.BOOL, {'left_text':'Loop:'},
		'!channel_name.is_empty() and !file_path.is_empty() and (not has_channel_defaults() or set_loop)')
	event.add_body_line_break("!channel_name.is_empty() and !file_path.is_empty()")
	event.add_body_edit("set_sync_channel", DialogicEvent.ValueType.BOOL_BUTTON,{
			"editor_icon"	: ["TransitionSync", "EditorIcons"],
			"tooltip"		: "Enable Syncing"
			},"!channel_name.is_empty() and !file_path.is_empty()")

	event.add_body_edit('sync_channel', DialogicEvent.ValueType.DYNAMIC_OPTIONS, {
		'left_text'			:'Sync with:',
		'placeholder'		: '(No Sync)',
		'mode'				: 3,
		'suggestions_func' 	: event.get_sync_audio_channel_suggestions,
		'validation_func'	: DialogicUtil.validate_audio_channel_name,
		'tooltip'			: "Use an existing channel or type the name for a new channel. If channel doesn't exist, this setting will be ignored.",
	}, '!channel_name.is_empty() and !file_path.is_empty() and set_sync_channel')
