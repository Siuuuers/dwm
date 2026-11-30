extends GutTest

const PORT := preload("res://scripts/application/run/DatingPresentationPort.gd")
const OWNER := preload("res://scripts/application/run/DatingPhysicalOwner.gd")

func test_scene_port_requires_an_owner_and_keeps_the_one_configured() -> void:
	var port := PORT.new()
	assert_false(port.is_ready())
	assert_eq(port.begin({}).code, &"dating_physical_owner_unconfigured")
	var owner := OWNER.new()
	assert_true(port.configure(owner).ok)
	assert_true(port.is_ready())
	assert_true(port.configure(owner).value.already_configured)
	assert_eq(port.configure(OWNER.new()).code, &"presentation_port_already_configured")
