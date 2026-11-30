# Presentation fixtures

For current production authoring, use the
[DTL-first story guide](../../../docs/agent/dtl-story-authoring.md).
Entries, artwork placement, checkpoint arrival and Gallery membership are authored
in DTL; export generates registrations. Reusable image/layout records stay in
`data/manifests/art_placements.json`.

`named_checkpoints.json` supplies named checkpoints and overlays for tests that
resolve the saved `{checkpoint_id, overlays}` shape. New story placements use
the DTL commands in the authoring guide.

Reusable `overlay_labels` use an existing `asset_id` and `rect` of
`[x, y, width, height]`, relative to the full scene art aperture. Values 0 and 1
name its edges; width and height must be positive. The image keeps its aspect
ratio inside the rectangle. Current DTL `show` commands select these presets by
named slot, preserving slot order when replacing an image.
