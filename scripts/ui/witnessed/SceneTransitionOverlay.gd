extends TextureRect
const DISSOLVE := preload("res://scripts/ui/witnessed/SceneTransitionOverlay.gdshader")

var caret: Control
var _dissolve: ShaderMaterial

func _init() -> void:
	name = "SceneTransition"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dissolve = ShaderMaterial.new()
	_dissolve.shader = DISSOLVE
	material = _dissolve
	visible = false

func _copy_frame(viewport: Viewport) -> Texture2D:
	if not RenderingServer.is_on_render_thread() or viewport.transparent_bg or viewport.use_hdr_2d: return null
	var rd := RenderingServer.get_rendering_device()
	if rd == null: return null
	var source := RenderingServer.texture_get_rd_texture(viewport.get_texture().get_rid())
	if not source.is_valid(): return null
	var format := rd.texture_get_format(source)
	if format.format != RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM or format.array_layers != 1 \
			or not (format.usage_bits & RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT): return null
	var target := RDTextureFormat.new()
	target.format = format.format
	target.width = format.width
	target.height = format.height
	target.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	target.add_shareable_format(target.format)
	target.add_shareable_format(RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB)
	var frame := rd.texture_create(target, RDTextureView.new())
	if not frame.is_valid(): return null
	var extent := Vector3(target.width, target.height, 1)
	if rd.texture_copy(source, frame, Vector3.ZERO, Vector3.ZERO, extent, 0, 0, 0, 0) != OK:
		rd.free_rid(frame)
		return null
	var capture := Texture2DRD.new()
	capture.texture_rd_rid = frame
	return capture

func capture_source() -> bool:
	var viewport := get_viewport()
	var capture := _copy_frame(viewport)
	if capture == null:
		var source := viewport.get_texture().get_image()
		if source == null or source.is_empty(): return false
		capture = ImageTexture.create_from_image(source)
	_replace_capture(capture)
	_dissolve.set_shader_parameter("opaque", capture is Texture2DRD)
	size = viewport.get_visible_rect().size
	var final := viewport.get_final_transform()
	_dissolve.set_shader_parameter("source_size", capture.get_size())
	_dissolve.set_shader_parameter("rail_top", (final * Vector2(0, preload("res://scripts/ui/witnessed/WitnessedTransportRail.gd").CONTROL_TOP)).y)
	_dissolve.set_shader_parameter("caret_rect", Vector4.ZERO)
	_dissolve.set_shader_parameter("divider_rect", Vector4.ZERO)
	_dissolve.set_shader_parameter("preview_rect", Vector4.ZERO)
	if is_instance_valid(caret) and caret.is_visible_in_tree():
		var tag := Rect2(Vector2((caret.size.x - 32) * 0.5, caret.size.y - 24), Vector2(32, 24)).grow(3)
		var rect: Rect2 = final * caret.get_global_transform_with_canvas() * tag
		_dissolve.set_shader_parameter("caret_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	for surface: Node in get_tree().get_nodes_in_group("dating_split_surface"):
		if surface.get_viewport() != get_viewport(): continue
		var layer := surface.get_parent()
		if layer == null or layer.get_script() == null \
				or layer.get_script().resource_path != "res://scripts/ui/witnessed/WitnessedArtLayer.gd": continue
		var handle: Control = surface.get_split_handle()
		if handle == null or not handle.is_visible_in_tree(): continue
		var transform: Transform2D = final * handle.get_global_transform_with_canvas()
		var seam: float = handle.size.x - 1.0
		var line := Rect2(seam - 2.0 if handle.has_focus() else seam, 0,
			4.0 if handle.has_focus() else 2.0, handle.separator_height)
		var rect: Rect2 = transform * line
		_dissolve.set_shader_parameter("divider_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
		if handle.preview_visible:
			rect = transform * Rect2(seam + handle.preview_offset, 0, 2, handle.separator_height)
			_dissolve.set_shader_parameter("preview_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
		break
	set_progress(0.0)
	visible = true
	return true

func set_progress(progress: float) -> void:
	_dissolve.set_shader_parameter("progress", progress)

func _replace_capture(capture: Texture2D) -> void:
	var previous := texture as Texture2DRD
	texture = capture
	if previous != null:
		var frame := previous.texture_rd_rid
		previous.texture_rd_rid = RID()
		RenderingServer.get_rendering_device().free_rid(frame)

func clear_capture() -> void:
	visible = false
	_replace_capture(null)
	set_progress(1.0)

func _exit_tree() -> void:
	clear_capture()
