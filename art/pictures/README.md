# Replace the seven-day artwork and music

All paths below are relative to the folder containing `project.godot`.
Replace a picture with a PNG at the same path. Reimport it in Godot, then
restart the game. The placement manifest and the Gallery share these five IDs.

| File | Panel | Scene preset |
|---|---|---|
| `art/pictures/picture1.png` | Left, Days 1–7 before the ending | `draft.reading.early` and `draft.reading.late` |
| `art/pictures/picture2.png` | Right, Days 1–3 | `draft.reading.early` |
| `art/pictures/picture3.png` | Right, Days 4–7 before the ending | `draft.reading.late` |
| `art/pictures/picture4.png` | Left, ending | `draft.ending` |
| `art/pictures/picture5.png` | Right, ending | `draft.ending` |

There is no fixed image resolution. Scene panels fit/crop to their available area;
Gallery previews and fullscreen views preserve the whole image's proportions.
The placement owner is `data/manifests/art_placements.json`. The left/right divider
uses the existing scene split preference.

Open Gallery → Artwork, select a thumbnail, then click the right preview.
Fullscreen shows only the artwork and `H — Hide · Esc — Exit`.
H toggles those words; Esc returns to the preview. Records remains the default tab.
A picture unlocks when the game displays it during story playback. Hidden
views, transitions and rehearsals do not unlock pictures. Clearing visited
dialogue leaves these discoveries intact. Reset Gallery clears them.

## Music

| Shipped track | Source score | Use |
|---|---|---|
| `audio/bgm/menu_theme.nsf` | `tools/audio_prototype/fixtures/loop_a.txt` | Title, with a pulse intro and a rest in the loop |
| `audio/bgm/story_theme.nsf` | `tools/audio_prototype/fixtures/loop_b.txt` | Story, with a pulse-and-saw loop |

Both use the Music volume control. After changing the story track, regenerate the
story registration so its digest matches the shipped bytes. See
[DTL audio authoring](../../docs/agent/dtl-audio-authoring.md) for the export commands.
