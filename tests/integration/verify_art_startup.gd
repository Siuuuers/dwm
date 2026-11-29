extends "res://tests/integration/verify_playable_startup.gd"
## Runs the default real player journey with every optional narrative art slot populated by fixtures.

const ART := preload("res://scripts/data/ArtManifest.gd")
const FIXTURE_ROOT := "res://tests/fixtures/art/"

func _run() -> void:
	_install_art_overrides()
	await super._run()

func _install_art_overrides() -> void:
	ART.reload_placements()
	ART.set_overlay_info("", "ui.title", FIXTURE_ROOT + "ui-960x656.svg",
		Vector2i(960, 656), "startup")
	ART.set_overlay_info("", "ui.desktop", FIXTURE_ROOT + "ui-800x656.svg",
		Vector2i(800, 656), "startup")
	for asset_id: String in ART.get_expected_art_paths():
		if asset_id.begins_with("background."):
			ART.set_overlay_info("", asset_id, FIXTURE_ROOT + "placement-background.svg",
				Vector2i(1280, 448), "startup")
		elif asset_id.begins_with("character."):
			var portrait := "placement-portrait-right.svg" if asset_id.ends_with("lavinia") \
				else "placement-portrait-left.svg"
			ART.set_overlay_info("", asset_id, FIXTURE_ROOT + portrait,
				Vector2i(320, 448), "startup")
		elif asset_id.begins_with("cg."):
			ART.set_overlay_info("", asset_id, FIXTURE_ROOT + "placement-cg.svg",
				Vector2i(1280, 448), "startup")
