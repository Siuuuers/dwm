## Decision

Keep both label-reuse changes on the measurement branch. In the three-build comparison, guarded reuse reduced short-passage input processing in all six paired runs for each language on each host. Baseline medians of 1.28–1.74 ms fell to 0.47–0.74 ms. Returning to Dialogue also required less input processing in every pair. On Linux, median time to the drawn tab fell from 15.60 to 11.64 ms in English and from 18.55 to 12.34 ms in bilingual mode. Windows median return-to-tab draws moved by less than 0.22 ms in either direction.

The first English draw on Linux rose from 18.83 to 23.36 ms and was slower in five of six pairs. The sum of eleven English draws on Linux was effectively unchanged at 159.3 ms. The Windows point estimates for the summed draws fell by about 3–4 ms, with four of six pairs faster in each language. With a first-visit cost, mixed visible improvements and an empty authored passage manifest on the baseline, this evidence supports retaining the experiment for future populated content. No gameplay change is proposed for master from this comparison.

The baseline bilingual save check logged a Godot ObjectDB warning at process exit after recording its four drawer frames. Its original slot byte check passed. The two candidate builds completed this restore without that warning.
