# DWM local patches

The bundled version is Dialogic 2.0-Alpha-19 (see `plugin.cfg`). Check this local
patch when updating the addon.

## Subsystem lifetime — dwm-380

`Core/DialogicGameHandler.gd` exposes the subsystem children installed during
`_ready()` through typed getters. Their old inferred-type initializers also
constructed unused nodes: one handler construction/free cycle leaked 24 nodes.

Use private script constants as explicit property types, without constructing a
second subsystem graph. `Core/DialogicUtil.gd` must generate the same declarations
when the editor reloads extensions. Custom subsystem names and anonymous script
types remain supported; installation, getters, and playback are unchanged.
The editor refreshes the saved script with `EditorFileSystem.update_file()`;
sending a `.gd` file through asset reimport produced an importer-not-found error.

Regression coverage: `tests/unit/test_dialogic_subsystem_lifecycle.gd` checks bare
construction, real tree ownership/cleanup, and executable editor-generated code.
`tools/dialogic/DialogicApiAudit.gd` follows the explicit property declarations.
Historical sealed API evidence remains historical; run the audit on current
source when collecting new evidence.

Godot supports preloaded script constants as types:
[Static typing in GDScript](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html).

## Stable resource directory order in exports

`Core/DialogicResourceUtil.gd` sorts a copy of the identifier-to-path dictionary
before the editor saves it in project settings. This gives clean and incremental
exports the same timeline ordering while preserving live registrations. The Windows
package audit checks the order in the compiled settings.

During playback, `get_directory` builds the metadata key once and fetches the
current directory on each call. A missing key initializes a detached copy of
the project paths. An empty live directory is valid. The forced text tests
check that replacing the character directory takes effect on the next line.

## Editor undo history ownership

The timeline visual editor and variable tree each create an independent
`UndoRedo` object. Godot does not reference-count these objects. Each control
frees its history on `NOTIFICATION_PREDELETE` so removing and reattaching the
control preserves its history. The lifecycle test in
`tests/unit/test_dialogic_subsystem_lifecycle.gd` checks both owners.

## Forced text event construction

In player timelines, a leading backslash selects the text prototype directly.
For the built-in text script with default resource properties and no metadata,
construct a new event to avoid copying the resource for every caption. The
timeline still loads custom defaults, prose and translation IDs on each event.
The editor and customized prototypes retain the duplicate path.

When updating Dialogic, check the storage properties of DialogicTextEvent.
`tests/unit/test_dialogic_forced_text.gd` checks that list, customized prototypes,
native parsing and independent caption state.

## Windows timeline storage

The Windows pack normalizer compresses authored week timelines when doing so
saves space. The original paths and editor UTF-8 files stay unchanged.
`Resources/TimelineResourceLoader.gd` and the scene compiler share
`source_text` to decode either plain text or a zlib stream prefixed by
`FF 44 54 4C` and a little-endian 32-bit source length capped at 8 MiB.
Keep the decoder in sync with `tools/packaging/normalize_windows_pack.py`.
The Windows audit compares decoded text with source hashes. The compiler
cache tests cover native loading, equivalent programmes and source edits.

## Timeline labels

`Modules/Jump/event_label.gd` compiles the label pattern once. Keep the match
local to each call so names and optional display text remain independent.
The forced text suite covers spacing, translated names, missing parentheses
and inputs that must leave the previous label intact.

## Quoted prose

In `Modules/Text/event_text.gd`, U+201C (left double quotation mark) is a
common first character in the authored week. Like visible ASCII it cannot
match leading whitespace. Without a colon there is no possible speaker,
so the text can skip the speaker regex. Keep colon and multiline coverage
in `tests/unit/test_dialogic_forced_text.gd` when updating Dialogic.

## Memory retained between passages

`Resources/event.gd` starts with the owning script path and derives the
folder on first use. A caller can still assign a folder, including an empty
one, before or after the first read. Events start with an immutable empty
field list. Reading the list for the first time gives each event a private
writable array. An explicitly assigned array keeps its identity.

The private scene compiler index passes `retain_source = false` to
`DialogicTimeline._process_lines`. It records event-to-line numbers directly and
can omit the reverse editor map and the raw source of built-in text events.
Keep raw input for custom event scripts. Ordinary timelines, authoring tools
and playback keep the default source data. See the forced text and scene
compiler cache tests for the two paths.

The compiler indexes the events that Dialogic parsed. In that private index,
a null slot in `source_events` means the caption's ID and prose occupy the
same slot in `line_ids` and `captions`. Keeping the slot preserves native
positions for playback and diagnostics. The compiler keeps the event itself
for custom text, speaker validation and translation-enabled reads. If the
built-in text event gains new behavior, check that the two strings still
capture everything needed to compile a speakerless untranslated caption.

The compiler callback copies both strings during parsing. It must never
retain the event. Only an unmodified built-in text resource with no speaker,
portrait or custom defaults can be reused for the next escaped text line.
Reset its text, translation ID and ready flag before loading. If Dialogic
adds mutable fields to the parser, review their lifetime here. Playback
calls `process` without a callback and always gets independent events.

Within one compiler index, built-in comments with equal text share a single
object, as do built-in return instructions. The compiler reads only comment
text and the return type. Source line and native position belong to the slot.
Never execute these shared objects or use the compiler index for playback.

Module discovery reuses loaded scripts and falls back to loading uncached
extensions. A forced refresh still creates fresh indexers. Keep the built-in
modules before custom ones and preserve event precedence.

Use sorted public resource names for Dialogic special resources. The Windows
pack relocates compiled scripts, so scanning physical filenames loses the
background transitions and portrait animations. Compare the names, variations
and loadable paths in the exported game with the source registry.
