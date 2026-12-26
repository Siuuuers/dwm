# Windows automated testing

The `Windows automated tests` GitHub Actions workflow runs on pull requests,
pushes to `master`, and manual dispatch. No local Godot installation
or cloud desktop is required to start these checks.

Each Windows Server 2022 job downloads the standard Godot 4.6.3 editor from the
official release, verifies its SHA256, imports the complete repository, and runs
one bounded GUT suite. The eleven groups cover Minesweeper, Shop, desktop
input/layout, Settings/display, New Account persistence and serialization,
reading/delivery, localization, dating, persistence, endings, and audio.
The current production project uses GDScript and does not include a C# project.
An additional `checkpoint_diagnostics` group repeats the four new diagnostic
tests in a separate process while they remain in Settings. This isolates their
fixture from the surrounding suite and its later storage-refusal checks; it does
not replace Settings acceptance. Count these as four repeated executions, not
four additional unique tests.
That group also runs six unique normalization regressions covering clean identity,
changed typed containers, sibling order, numeric types and unsupported leaves.
The seven-day job compares frozen eager normalization helpers with the current
candidate over its freshly generated Day7 payload. Four alternating pairs per
full/splice mode preserve exact bytes and all 66 bundles. Direct helper timings
and the port seam use separate metrics; this is not a full-save speedup claim.
The workflow also has six separate jobs for rendered desktop UI, rendered
playable journeys, public API contracts, paired checkpoint measurements,
seven-day retained-history measurements, and Windows release export/startup.
There are eighteen jobs in total; their individual results determine which
claims the run supports.

The isolated diagnostic group also exercises retained-history proof searches.
The seven-day lane compares the original full-text search with a cursor search
that falls back to the full text when necessary. Both variants use identical
Day7 bytes and cold or mixed retained-proof states, with all strict journal
checks preserved. Its report distinguishes proof-learning costs from complete
commit costs and identifies simulated file operations; these measurements do
not establish physical disk or player input-to-paint latency.

The public-surface job runs first and imports the project before checking its
contracts. The other seventeen jobs depend on its success, then run their own
platform imports and checks. The seven-day lane additionally waits for the paired
checkpoint lane's fresh localized payload artifact and verifies its exact checkout
and file hashes before using it. A failed prerequisite leaves downstream jobs
unvalidated; a skipped job is never a pass. This avoids repeating a shared import
failure across the entire matrix.

A supplementary job renders the computer panel on Ubuntu 24.04 using the same pinned
Godot release, Xvfb, and Mesa software OpenGL. The desktop scaling harness
captures 38 states covering the launcher, apps, scrolled content, menus, and
confirmations at baseline and enlarged widths. Geometry assertions, a successful
JSON report, and all 38 nonempty PNG files are required. Its screenshots and logs
are uploaded for visual review; a headless geometry run cannot satisfy this job.
This supplementary renderer does not replace the Windows test groups.
The desktop captures include Minesweeper Rules and Assignments overlays in
English, plus Japanese at 150% text size with large targets and high contrast.
The launcher samples also cover the seven procedural pixel icons, the separate
Contacts unread mark, English at 150% in both fonts, and Japanese Readable at
150% with and without high contrast. Icon apertures and complete caption bounds
are checked alongside the existing focus and navigation contracts.
Shop previews use the production procedural art for all 17 ordinary items, with
both catalog pages at 800 and 960 pixels, a sold-out item, and Readable at 150%
with large targets and high contrast. Native pixel checks verify the visible
card and inspector art, and pointer hover changes the right inspector without
a click. Public prices and stock remain controlled test fixtures.

A second rendered pass in the same job reuses Godot and the software display
with separate user data. It requires 21 screenshots and a successful report
from `tests/ui/render_delivery_dialogue.gd`, covering pending and delivered
notices, dialogue review and return to the current line, and dating captions.
The dating samples verify live and reviewed captions over production artwork
in English and both Chinese locales, including enlarged text. Paired portraits
are captured at default and enlarged panel widths. The
`delivery-dialogue-render` artifact contains its screenshots, report, and log.

A third pass runs `tests/ui/render_angela_overlay.gd` with its own user data and
requires 10 screenshots plus a successful report. It checks Angela's stat
overlay at normal and narrow pane widths, enlarged text, long conditions,
English and Chinese locales, high contrast, and scrolled content. Its captures
and logs are uploaded as `angela-overlay-render`.

A fourth pass runs `tests/ui/render_japanese_korean_ui.gd`, again with separate
user data, and requires 30 Japanese and Korean UI previews plus a successful
report. Before rendering, `tools/localization/validate_ui_catalogs.py`
checks catalog IDs, placeholders, and Unicode NFC normalization. The previews
exercise the selectable UI drafts and their pixel fonts; story text continues
to use the English fallback. The `japanese-korean-ui-render` artifact contains
the screenshots, report, and log.

A fifth pass runs `tests/ui/render_font_choices.gd` and requires 30 previews
using the real saved font preference and Settings picker. It checks Pixel and
Readable in all five languages at enlarged text sizes, including the rightmost
footer clock, Minesweeper controls, readable Gallery text, and witnessed captions.
The `font-choices-render` artifact contains its screenshots, report, and log.
All five passes together require 133 nonempty PNG captures; headless geometry
checks cannot replace them.

`tools/testing/Invoke-CloudTests.ps1` lists the exact test scripts. It reuses the
existing isolated runner, which gives each run disposable user data and rejects
requested scripts that never execute. A missing or empty JUnit report also fails
the job. The twelve groups continue independently so one failure does not conceal
the other results. Each job has a 20-minute limit.

The `localization` group includes scripts covering Japanese and Korean UI,
catalog extraction, font preparation, Gallery typography, correspondence,
speech and transport, control bindings, Backup resizing, and desktop recovery. Font tests check explicit style selection, regional glyph
coverage, shared resource isolation, and text measurement. Settings tests cover
font migration, persistence, refused writes, and restoring a candidate font and
size. The script arrays in `Invoke-CloudTests.ps1` are the authoritative inventory
of requested tests; adding a path does not count as coverage until the isolated
runner proves that it executed.

The desktop group also covers Angela's stat overlay geometry, preserved stat
values, the existing week tint behavior, and artwork placement in the shell.

Settings → Accessibility → Font style selects Pixel (the default) or Readable
for all game text. The preference is saved independently of language and text
size. Pixel uses the existing regional Fusion masters; Readable uses Source
Sans 3 and the regional faces of one Source Han Sans collection for Chinese,
Japanese and Korean. Their OFL notices and asset provenance are retained.
The divider's enlarged vector grip keeps its original drag target and input
behavior. The footer clock stays visible in the final rightmost slot, even when
Minesweeper controls and large-target navigation share the bar. The largest
English Pixel header uses a second statistics row when complete labels cannot
fit on one row; it retains full text size and the original wording.

The `reading_delivery` group covers Minesweeper delivery notice lifecycle and
input behavior, witnessed caption input and transport, and the dating caption
style. It includes targeted pause, auto, skip, and speech regressions to verify
that reading controls retain their existing behavior, plus scene-art binding
checks for the shared artwork layout.
It also exercises an opt-in internal caption ledger through an explicitly
non-canon two-entry, three-beat Dialogic fixture. Registered semantic identity and opaque
publication identity are separate; duplicate delivery, session isolation, order
and detached snapshots are checked. This groundwork does not enable durable
History, Witnessed Save or Next, or establish that a player witnessed a caption.
Font changes are also exercised in late-game cards and Gallery replay while
preserving their current text, reading delay, and replay ownership.

The dating group checks physical ownership, automatic pre-board/post-board
handoffs, capability admission, retained attempt evidence, and rehearsal. The
dating challenge has no Continue/Done interstitial or special-mine action: a
solved board enters its represented post-board timeline. Empty authored timelines
do not create invented Gallery witnesses. Observer endings use the current
non-interaction requirements; retired Observer interaction code remains available
in the dedicated archive branch.

The persistence group exercises Profile chronology and migration, dating/pair
evidence, retained checkpoints, restore compensation, and public SaveManager
boundaries. The endings group checks ordered playback, durable completion, and
Day 7 provenance. Audio tests distinguish an exact failed-restore rollback from
the accepted curated audio anchors used by a successful Load.

`run_cloud_journeys.py` runs five isolated rendered journeys with fresh user
directories, per-process timeouts, required completion markers, and screenshot
hashes. They cover a full week, normal and condition endings, dating/Load, and
Gallery/rehearsal. Explicit prior-ending and legacy-reached fixtures are labelled
in the report; they are navigation fixtures, not evidence of newly authored
story content. All five cases run even if an earlier case fails.

The public-surface job checks GameState and SaveManager against their required
contracts and scans production scenes/scripts and tests for the eight retired
GameState wrappers. Canonical inventories are generated by the existing Godot
tooling. A temporary regeneration step used when updating those committed
inventories must be replaced by a read-only check before acceptance; a generator
silently repairing stale output cannot establish a clean committed inventory.
An observational full-checkout fixture/version census logs every matching source
line and retains its JSON. Historical refusal fixtures and Profile versions are
classified during review rather than rejected merely for matching an old version.

The checkpoint jobs keep correctness separate from timing. The retained-history
journey writes through the real New Account and Slot 1 paths across seven days,
adds explicitly synthetic line/manual checkpoints, verifies retention, and then
checks the exact Day 7 continuation in a fresh process. Its paired microbenchmark
uses the same inputs and current checkpoint port with only its normalization
function selected as baseline or candidate. The paired schema probe derives its
baseline from current source by reversing exactly one proven-journal normalization
condition; all v7 validation remains in both variants. Each retained benchmark
bundle must pass strict current validation before timing. Historical measured
payloads remain unchanged; current localized inputs come from actual fresh
production journeys and cross jobs with a source/hash manifest. A failed-job retry
may reuse the successful producer's earlier attempt in the same run only when
that checkout and those bytes match. Both comparisons require identical output
and retention, and report individual phases. Do not sum overlapping profiler
scopes or infer an improvement from separate runners' wall-clock durations.
The retained-history lane requires version 2 checkpoint diagnostics that split
document construction, outgoing validation and journal proof work. Proof lookup
hits/misses and successful learning are counted separately; prepare lookup
stops at the first missing proof. Nested timers overlap their parent timers,
and measurement overhead prevents treating this instrumentation as a speedup.
The Settings suite compares profiling on/off persisted bytes, storage operations
and journal state, including refused commits and rejected proof learning.

The Windows export job downloads and verifies the official 4.6.3 templates,
exports the release preset, audits packed runtime data and excluded development
files, collects applicable licence notices, and starts the actual exported EXE
with clean isolated user data. A package is zipped only after these checks pass.
Its manifest records file hashes and the startup receipt. This validates a
headless package startup; it does not establish physical Windows window, GPU,
screen-reader, audible-output, or distribution-signing acceptance.

The validator keeps the four gd_libvgm and FamiStudio notices under
`licenses/` beside the executable. It checks each copy against the source
and excludes the duplicate files from the validated PCK. Distribute the
whole package, including `licenses/`. Direct Godot exports still embed
these notices.

The Windows validator temporarily places `.gdignore` markers in `tests`,
`tools`, `docs`, `addons/gut` and `addons/godot_state_charts` during export.
The preset already excludes those files. Skipping the editor scan keeps
their paths out of the UID cache and global script class list. Cleanup
removes only the markers created by the validator. Use a disposable
checkout because the editor updates its local indexes.

The pack normalizer also removes global classes whose scripts have neither
a source file nor a remap in the player. It retains class order and compacts
the generated GDScript records. The audit checks both indexes for excluded
folders and asks Godot to resolve every retained class path. Recheck the UID
record layout and global class cache format when upgrading from Godot 4.6.3.

The Windows validator runs `stage_export_inputs.py` with three arguments.
Supply the staging directory, the UI table output path and the presentation
index output path, in that order. The pinned Godot editor runs
`pack_catalogs.gd` once for those two tables and the authored art placements.
Each file contains a 32-bit decoded length and one Zstandard-compressed
Variant. The player limits decoding to 8 MiB per file and disables object
decoding. Rebuild the pack when changing Godot versions.

- `localization/ui.bin` contains the ordered UI messages by locale.
- `data/manifests/art_placements.bin` contains the art catalog.
- `data/manifests/presentations.bin` indexes presentation records by entry ID
  and schemas by role. Rows store day and role, followed by ending ID and
  allowed forms when either differs from the default pair of null and an
  empty list. The player copies each schema on first use. The historical
  `ending.alone.normal` record stays intact in the index and in the staged
  `dialogic_entries.json` so scene registration can check it independently.

The audit verifies all three file hashes, checks that the individual art
and UI source files are absent and compares decoded records with source,
including message order. Direct editor runs use the authored JSON.

For repeatable scene conversion, the Windows validator temporarily fills missing
node IDs in the exported scenes and addons. Godot 4.6.3 otherwise assigns random
IDs as it packs scenes. The staging tool derives positive 31-bit IDs from the
project-relative path, parent and node name, reserves authored IDs first and
leaves inherited property overrides alone. The validator restores the original
scene bytes in the same cleanup step as `project.godot`. Run
`python -m unittest discover -s tools/packaging` for the staging tests. Compare
the PCK hashes between clean exports using the same editor, platform and shader
settings. Before startup and pack verification, the Windows validator clears
four unused alignment bytes per nonempty D3D12 shader variant and updates the
affected PCK checksums. This layout is specific to Godot 4.6.3 on x86-64.
Recheck `RenderingShaderContainer::to_bytes` and the D3D12 container layout
before upgrading. In the same pass, `normalize_windows_pack.py` validates
all entry checksums and the 16-byte zero-padded layout. It groups payloads by
file extension and then path to improve archive compression and make the
physical order independent of the editor scan. The normalizer omits the D3D12 caches for
the pinned Forward+ advanced 3D shader group (group 1 of
`SceneForwardClusteredShaderRD`). The current 2D game loads the base group.
The normalizer also skips eight exact FSR2 caches and two optional 3D sky
caches in Godot 4.6.3. The procedural sky key starts with `e105b1e0`.
All six variants of `6b847b83` use a 112-byte material buffer and a texture
in descriptor set 1. The retained default sky (`de678811`) needs no material
bindings. The clear-color fog shader (`03e3b11c`) needs just one 16-byte
buffer. The normalizer preserves unknown group hashes and writes the
directory in path order with updated offsets.
Windowed startup fails validation on a clustered, FSR2 or sky
shader cache miss. Recheck the selection if the game gains 3D scenes,
upscaling, motion vectors, lightmaps or advanced lighting. Receipts and
shaders baked on different platforms can still vary.

The compact Windows download includes the validated files, licences and
`validation.json`. The exporter writes the receipt fields in a fixed order
and asks 7-Zip to omit file timestamps from both the validation ZIP and
the compact 7z file. The ZIP uses seven Deflate passes. The compact archive
stores data and licences together with a 16 MiB LZMA2 dictionary and
appends the executable and DLLs with a 24 MiB dictionary. Verification
extracts with one thread to reduce peak memory on the build runner.
When tuning compression, compare the same extracted package with the same
7-Zip version and verify every extracted file. To check repeatability, use
the same checkout and CI event commit, tool versions and Windows file attributes
in two fresh exports with `-CompactArchive`. Compare the SHA-256 values in
`SHA256SUMS.txt` and `compact/SHA256SUMS.txt` for the inner ZIP and 7z
files. The .NET ZIP fallback fixes timestamps at 1 January 1980. The GitHub
artifact wrapper can still carry timestamps. Each compact export extracts
the archive and checks every file against the original package.

The **Focused Windows release smoke** workflow has an optional `small_engine`
input. Changes to that workflow or the template builder also exercise this path
on pull requests. Its Linux job builds Godot 4.6.3 from pinned sources with
LLVM-MinGW and static AccessKit, retaining Direct3D 12, Vulkan, OpenGL, advanced
text shaping and the native audio extension interface. It omits 3D,
navigation and unused modules. Music uses the native VGM extension and
the packaged NSF scores. The 2D template omits MP3, Ogg, Vorbis and interactive
music. Restore the corresponding modules before adding those formats or
interactive streams to the game. The Ogg source recordings under `art_source`
are excluded from the export.

The optional template keeps 2D rendering, GUI input and fixed-step timers.
The game uses no 2D collision objects or simulation. Restore
`module_godot_physics_2d_enabled=yes` and remove `disable_physics_2d=yes`
before using those features. The player reads its PCK directly. ZIP creation
and extraction run in external packaging tools, and Dialogic's updater runs
in the editor. Remove `minizip=no` and restore `module_zip_enabled=yes` before
using ZIP files in the player. Keep SVG decoding for the window icon.

Desktop identity needs mbedTLS for random bytes. The offline player keeps
that module and uses the Windows certificate store for trust roots. Remove
`builtin_certs=no` to restore Godot's fallback bundle if future HTTPS features
must work when Windows supplies no roots.

Windows export keeps the six background paintings as the original JPEG files.
ArtManifest decodes them with the `jpg` module and reuses live textures by path.
The editor keeps its normal texture imports. Keep both `jpg` and `webp` enabled
in the optional template. To compare painting loads, run Godot 4.6.3 with
`--headless --main-pack <pack> -s <absolute path to tests/manual/benchmark_paintings.gd>`.
Compare the RGB digests and dimensions before comparing the ten uncached samples.

The pixel UI uses one five-face collection per size. The individual WOFF2
and FontFile inputs in `assets/ui/gallery/fonts/sources.json` stay in the
checkout for rebuilding and comparison. Windows validation checks each
packed collection against its registered digest and excludes the inputs.
Use Godot 4.6.3, `zstandard==0.25.0` and `fonttools[woff]==4.61.1` with
`python tools/packaging/repack_pixel_fonts.py --build-collection` to rebuild
and compare OpenType tables. The collection changes the checksum adjustment
in the head table. The builder checks all other table bytes.

To compare first use at 125% and 150%, run in a fresh process per pack
with `godot --headless --main-pack <pack> -s <absolute path to tests/manual/benchmark_multilingual_font.gd> -- --pixel-sizes`.
The probe loads the Japanese theme and four fallback faces before measuring
sample text across all five. The shaping time includes loading. The byte
delta measures Godot static memory in that process.

The optional template omits the multichannel signed distance field (MSDF)
generator. Restore `msdfgen` before enabling MSDF rendering on any font.
Regular glyph rasterization and advanced text shaping remain enabled.

The Windows job checks the template digest,
substitutes only the release executable in a private copy of the official templates,
and records both inputs in the export receipt. The packaged opening and fresh
process save/load checks run against that executable. The default release and
Steam validation paths continue to use the official templates.

To reproduce just the experimental template on a Linux x86-64 Cloud runner with
Python 3.12, pip, curl, tar and unzip, run
`bash tools/packaging/build_windows_template.sh "$RUNNER_TEMP/template.exe"`
with a fresh destination. Compilation and ThinLTO linking use four threads.
The linker drops unused sections and folds identical code where safe. The
compiler maps the temporary directory to `.` so that ThinLTO sees the same
paths on independent runners. To check reproducibility, build twice in separate
temporary directories and compare the printed SHA-256 values.

Before enabling new engine features, check the module list in that script.
The bundled Dialogic text bubble style uses Node3D and NoiseTexture2D.
The selected witnessed caption layout uses neither. Restore 3D and
`module_noise_enabled=yes` before using that bubble style.

The `new_account` group also runs `tests/integration/verify_new_acc_latency.gd`
in a separate isolated process. It exercises the real New Account button for a
fresh account, then Logout and confirmed account replacement, and verifies that
both reach the active Day 1 desktop. The job requires its correctness marker
and records button-to-desktop time and maximum frame gap in microseconds for both
cases. `new-account-latency.json` and the probe log are uploaded with the test
results. Timings are diagnostic evidence; there is no fixed latency threshold
that could fail merely because a shared runner is slower.

The New Account encoding change was measured against its predecessor with Godot
4.6.3 headless on the same Linux host, using three separate processes per case
and identical isolated starting data. Median button-to-visible-desktop time fell
from 653.830 to 522.322 ms for fresh accounts and from 806.935 to 652.466 ms for
replacement accounts (about 20% and 19%). Replacement confirmation was automatic,
so these numbers exclude human decision time. They do not predict another
computer's loading time. The optimization keeps persisted bytes and transaction
validation unchanged; newline-terminated retained JSON uses native escaping for
the five standard JSON short control escapes, while other controls retain the
checked encoder. Compatibility tests pin the original 1,177-case byte/refusal
signature and exercise nested save text beside floating-point preferences.

Open the run under the repository's **Actions** tab to see its outcome. Each Windows job
uploads import logs, GUT logs, an execution record, and JUnit XML for seven days,
including when a test fails. Downloads/checkout failures may occur before logs
exist; their cause remains in the job log. Private-repository Actions usage is
subject to the account's configured allowance and spending settings.

To run an identical group from PowerShell on Windows after importing the project:

```powershell
$env:GODOT_CONSOLE_PATH = 'C:\Godot\Godot_v4.6.3-stable_win64_console.exe'
& $env:GODOT_CONSOLE_PATH --headless --path . --import
./tools/testing/Invoke-CloudTests.ps1 -Suite minesweeper
```

The runner invokes GUT with `-gconfig=`, an explicit comma-separated `-gtest` list,
`-gexit`, `-glog=2`, and `-gjunit_xml_file`. Add regression scripts to the relevant
group when behavior changes. This is focused regression coverage, not the full
repository suite or its separate narrative/evidence release gates.

Checkout currently needs a narrow workaround for two legacy `.claude/skills`
gitlinks that have no `.gitmodules` URLs. After checkout, the workflow removes
only those two entries from the disposable runner's index; it leaves the source
commit and working files intact, and verifies that Git can enumerate submodules.
This permits checkout's normal post-job credential cleanup to complete. The
temporary credential has only `contents: read` permission. No index change is
committed or pushed, and this workaround can be removed when those repository
gitlinks are repaired.

Headless tests can verify scene geometry, focus, commands, preserved game state,
and display transactions through test ports. The supplementary Linux screenshots
provide rendered layout evidence, but do not establish Windows GPU behavior,
audible output, or real monitor/DPI behavior. Release packaging has its own export
job and must be assessed from that job's results. The existing
`tests/manual/verify_window_mode_native.gd` needs an
isolated, non-headless Windows desktop to test the physical window. Do not label
headless success as completion of that native check.

References: [Godot 4.6 command line](https://docs.godotengine.org/en/4.6/tutorials/editor/command_line_tutorial.html),
[official 4.6.3 release assets](https://github.com/godotengine/godot-builds/releases/expanded_assets/4.6.3-stable),
and [GitHub Actions](https://docs.github.com/en/actions).


## Rendered caption latency

Use Godot 4.6.3 on an unobstructed Linux display. Import two disposable
checkouts and use the same version of `tests/manual/benchmark_idle_rendering.gd`
in both. From each project root, run the following in Bash. For each speed,
alternate baseline, candidate, candidate, baseline. Keep the display, renderer
and thread count fixed. For Vulkan llvmpipe use `LP_NUM_THREADS=4`.

```bash
mkdir -p .godot/phase2r_tests
unset DWM_TEST_ROOT
export XDG_DATA_HOME="$(mktemp -d "$PWD/.godot/phase2r_tests/render-XXXXXX")"
DWM_REVEAL_SPEED=normal godot --audio-driver Dummy --windowed -s tests/manual/benchmark_idle_rendering.gd
```

Repeat with `DWM_REVEAL_SPEED=instant` and a fresh data directory each time.
Check all 32 ordered ADVANCE IDs and REVEALED text hashes across runs before
comparing results. For each speed and revision, report the median and 61st
smallest of the 64 ADVANCE times for p95. Divide CPU ticks by `getconf CLK_TCK`
to get seconds across threads. Compare ACTIVE draws and the two IDLE samples
separately.

FIRST_DRAW records the fraction of the caption visible at the first pre-draw
callback after Enter. A hidden label counts as zero. For the instant setting
check that all 32 samples show 1.0 and that the ordered text hashes match.
Normal reveal can legitimately begin at zero. This measures label state
before drawing and does not sample pixels.

TIMING offsets are microseconds from the start of synthetic Enter dispatch.
They record the end of dispatch, the last pre-draw and post-draw callbacks
before observation, and when the probe sees a drawn, acknowledged new line
outside a transition. The draw count covers that interval. ADVANCE includes
the wait for the probe to resume after drawing. These callbacks cannot
measure physical input or when a monitor presents a frame.

## Warm proof, restoration and reading evidence

The isolated checkpoint diagnostic group also runs five complete-commit integration cases.
They cover warm proof identity/order, typed containers and caller isolation, cold/partial/text-only
fallback, proof lifetime resets, numeric refusals, failed splices and physical write failures.
The retained-history job compares cold 0/66, mixed 51/66 and warm 66/66 proof states in four
alternating pairs each: 24 isolated processes, five retained fresh-state samples per metric
after two warmups. Direct schema composition and complete port commit are separate measurements.

The reference freezes accepted port commit/splice and journal proof-learning methods.
Both variants retain the real journal and storage protocol with FakeFileOps. Historical Git
blobs and method hashes plus whole-source reconstruction guards bind the comparison.
Exact source and payload hashes bind the comparison. Normalized type shapes, exact proofs,
journal state, physical byte manifests and ordered operation traces must match across variants
before any timing claim. No timing threshold, physical
disk, public preparation, live capture or input-to-paint claim is implied.

A passing performance job establishes its measured invariants, not that an optimization is
worth retaining. Run69 illustrates this: warm commits improved while every cold/mixed pair
regressed. Retain both favorable and unfavorable pairs and review the complete measured boundary.

Persistence includes five nested restore-participant cases and three active rollback cases with
frozen controls reproducing aliases. Reading/delivery includes nine unit and nine mounted
Dialogic caption-ledger cases. Those internal sequence tests do not enable production History,
Witnessed Save or exact-variant Next. Requested scripts that fail to load remain failures even
when other cases pass. No assertion or timeout is removed to turn a red fixture green.

See the [live handoff](agent/2026-09-23-next-session-handoff.md) for exact accepted source,
tested merge and subsequent records-only commits. Evidence receipts retain failed attempts
separately from accepted runs. Exact synthetic warm-benchmark inputs, source/run bindings
and [cloud replay instructions](../evidence/beads_cloud_review/performance/README-warm-proof-replay.md)
are retained with the raw pairs so the comparison can be replayed after the original
seven-day Actions archives expire.
