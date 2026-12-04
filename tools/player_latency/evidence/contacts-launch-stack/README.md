# Launching Contacts with replay and typography drafts together

This cloud study compares original baseline 86604a57b7b52f82a42046539766ea36ff4fe3f6, replay draft 712 at a7599a2b18ff2ddf885eace42220eed408c6bf2b, and the same replay draft with the Contacts changes from drafts 686 and 694 at 26e9b80a6f2c6dd014f2da172ac8419f972899fe. The combined revision applies the existing implementation and associated tests from those two typography drafts. All three remain under review. The integration branch is for measurement.

Draft 686 defers font configuration for hidden, unconfigured Contacts windows. Draft 694 resolves a language's font when that language is displayed. Draft 712 builds on drafts 687 and 688 and reuses encoded immutable receipts during long-history verification. The original-to-combined comparison includes all five drafts. The replay-to-combined comparison isolates the two typography drafts together. A per-draft split would need additional runs.

Each English trial seeds 65 synthetic incoming messages through the production command owner. It opens Computer, clicks Contacts, clicks Lavinia's unread thread, scrolls to the ordinary reply and sends it. Input dispatch and the first post-draw signal are recorded separately from test setup. The reply probe also records pending-line draw and the first post-draw observation of adoption. It checks selected friend, unread status, accessible transcript and reply labels, registered facts, receipt count, unchanged gameplay and scene, and absence of autosaves. The driver uses a fresh profile, English pixel font and 125% text size. Each platform used four runs per revision in interleaved blocks on the same host with Godot 4.6.3 standard. Linux used Xvfb and Mesa llvmpipe. Windows used a windows-2022 runner with separately imported projects. First launches are fresh game processes, with OS file caches uncontrolled.

The Linux traces use the same English game actions in two additional fresh processes per revision. Trace times are inclusive. Do not add nested methods together. Screenshots were read back after a further post-draw signal, outside the main timing samples. Each log records the pixel digest for the Contacts panel, its rectangle, and the accessible name of the focused control. The stable panel region excludes the desktop clock. None of these measurements includes monitor scanout or speech delivery.

The separate zh directory measures readable Traditional Chinese with one registered synthetic incoming message. The probe selects zh_HK and readable style through the localization service before clicking Contacts. It verifies the localized title, selected font style, projected incoming and outgoing text, and reply accessibility name. Locale activation and profile changes take place before the click. This workload has a different history length and profile from the English run. It measures the effect of the two typography drafts within that profile.

For reproduction, use imported disposable game checkouts, matching native extensions and Godot 4.6.3. The scripts retain the paths used in the cloud run. Adapt the game, binary, results and Xvfb paths before rerunning them. Copy the matching probe.gd to tests/manual/probe_contacts_len65.gd before each series. The trace procedure adds temporary method timers to two scripts in the disposable checkout. windows.yml contains the Windows comparison. To recompute tables and inspect trace identities, run python3 report.py with linux, windows, zh and trace beside it. Medians are milliseconds per action and each ratio divides the earlier revision's median by the combined median.

[Combined revision](https://github.com/Siuuuers/dwm/commit/26e9b80a6f2c6dd014f2da172ac8419f972899fe) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47329212490)

The English panel pixels, panel rectangle and focused accessible name agreed across all six Linux trace processes at both capture points. The settled checks cover the captured frame at each point. It does not measure application startup, the time spent selecting a new locale, or time to speech from a native assistive technology.

## Median click to first drawn frame

| Profile | Action | Original | Replay draft | Combined |
|---|---|---:|---:|---:|
| Windows English | Open Contacts | 254.1 ms | 201.8 ms | 99.6 ms |
| Windows English | Read thread | 620.8 ms | 222.8 ms | 219.4 ms |
| Windows English | Send reply | 787.8 ms | 282.0 ms | 279.9 ms |
| Linux English | Open Contacts | 392.5 ms | 370.0 ms | 106.8 ms |
| Linux English | Read thread | 599.2 ms | 280.4 ms | 245.5 ms |
| Linux English | Send reply | 771.7 ms | 320.2 ms | 352.0 ms |
| Linux Traditional Chinese | Open Contacts | — | 421.8 ms | 94.0 ms |
| Linux Traditional Chinese | Read thread | — | 142.4 ms | 124.8 ms |
| Linux Traditional Chinese | Send reply | — | 43.8 ms | 54.4 ms |

In the English Linux traces, the two measured first-launch totals for _apply_typography on each revision were as follows.
- base: 248.9 ms, 234.7 ms
- parent: 251.4 ms, 231.6 ms
- draft: 0.9 ms, 1.1 ms

The six focused test processes passed 1,653 assertions and the standalone Contacts panel passed its geometry, localization, focus and scroll checks. Both directions of long cross-version saves passed 586 assertions in four fresh processes. These save checks compare raw slot hashes, receipt provenance, board, scene, and the reading checkpoint.

Traditional Chinese open panel pixels, geometry and accessible focus matched between the replay and combined revisions. See zh-visual for both hashes.

Traditional Chinese read panel pixels, geometry and accessible focus matched between the replay and combined revisions. See zh-visual for both hashes.
