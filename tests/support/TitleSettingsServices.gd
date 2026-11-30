extends RefCounted

static func configure(menu: Control, services: Dictionary) -> void:
	menu._profile = services.profile
	menu._localization = services.localization
	if not menu.is_node_ready():
		for child: Node in menu.get_children():
			if child.name == &"LocalePresentationRoot" or String(child.name).begins_with("L10n"):
				child.set("_localization", services.localization)
	menu.get_node("%SettingHost").child_entered_tree.connect(func(host: Node):
		var content := host.get_node_or_null("SettingsContent")
		if content != null: content.configure_services(services))
