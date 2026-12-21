@tool
class_name DialogicPortraitAnimationUtil

enum AnimationType {ALL=-1, IN=1, OUT=2, ACTION=3, CROSSFADE=4}


const _EMPTY := {}
const _FILTERS := {
	AnimationType.IN: {"type":AnimationType.IN},
	AnimationType.OUT: {"type":AnimationType.OUT},
	AnimationType.ACTION: {"type":AnimationType.ACTION},
	AnimationType.CROSSFADE: {"type":AnimationType.CROSSFADE},
}
const _IN: PackedStringArray = ["in"]
const _OUT: PackedStringArray = ["out"]
const _CROSS: PackedStringArray = ["cross"]
const _NONE: PackedStringArray = []
const _IGNORES := {AnimationType.IN:_IN, AnimationType.OUT:_OUT, AnimationType.CROSSFADE:_CROSS}


static func guess_animation(string:String, type := AnimationType.ALL) -> String:
	return DialogicResourceUtil.guess_special_resource(&"PortraitAnimation", string, _EMPTY,
		_FILTERS.get(type, _EMPTY), _IGNORES.get(type, _NONE)).get("path", "")


static func get_portrait_animations_filtered(type := AnimationType.ALL) -> Dictionary:
	var filter := {"type":type}
	if type == AnimationType.ALL:
		filter["type"] = [AnimationType.IN, AnimationType.OUT, AnimationType.ACTION]
	return DialogicResourceUtil.list_special_resources("PortraitAnimation", filter)


static func get_suggestions(_search_text := "", current_value:= "", empty_text := "Default", action := AnimationType.ALL) -> Dictionary:
	var suggestions := {}

	if empty_text and current_value:
		suggestions[empty_text] = {'value':"", 'editor_icon':["GuiRadioUnchecked", "EditorIcons"]}

	for anim_name in get_portrait_animations_filtered(action):
		suggestions[DialogicUtil.pretty_name(anim_name)] = {
			'value'			: DialogicUtil.pretty_name(anim_name),
			'editor_icon'	: ["Animation", "EditorIcons"]
			}

	return suggestions
