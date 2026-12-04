# Day 1 photograph decision during normal play

Each process starts the production main scene with an empty profile, opens New Account, confirms, and advances through the English opening at the default reading speed. The test waits for each reveal, presentation acknowledgement, and native input delay. At line 30, Enter chooses the default branch or a pointer click chooses Yes. No authored timeline is compiled by the driver. The expected line IDs are literal strings. The driver checks the resulting GameState choice before requesting normal shutdown.

Godot 4.6.3 standard, compatibility renderer, dummy audio. Linux uses Xvfb and software rendering. Windows uses a single windows-2022 Actions job. Each platform runs baseline 86604a57 and draft 187e4aee in alternating order on its own host. Two independent fresh-profile processes per branch and revision per host provide descriptive comparisons. Timing starts before input dispatch. First visible is the first post-draw observation of the new visible caption with different, nonempty displayed content (a nonzero visible character count). Full reveal waits until the typewriter stops. Intentional timing is included. These are engine draw observations, not physical display measurements.

Separate instrumented baseline launches record the number, source, phase and duration of calls to the runtime adapter's source parser. This counts adapter parses only. Cache state at the choice records the selected entry, compiled runtime entry availability, strict compiler result availability and parsed Day 1 source availability, in that order. The test does not manipulate these caches. The normal new-game path populates the source cache before reading. The earlier regression test prepared Day 1 through the strict compiler before starting the scene and reached the choice with a different cache state.

Run analyze.py with the evidence directory and output directory as arguments to verify every action and regenerate the CSV files, including the ordinary caption advances in reading.csv. For Linux, point HISTORY_GAME at a disposable imported Git checkout containing the measured commits, set GODOT_BIN to the engine and XVFB_BIN to Xvfb, and invoke trials.sh with the trial IDs shown in the logs. The Windows workflow, PowerShell runner and exact diagnostic commit are under windows/. Results cover two photograph branches using fresh profiles, English captions and the tested inputs. Saved-game compatibility, other locales, assistive technology output and physical frame presentation require separate evidence.

## Results

Median input to first visible branch caption, in milliseconds. Each cell uses two independent processes.

| Host | Choice | Baseline | Draft #699 |
| --- | --- | ---: | ---: |
| Linux | pass | 59.49 | 64.22 |
| Linux | yes | 53.59 | 48.75 |
| Windows | pass | 69.04 | 64.65 |
| Windows | yes | 46.59 | 47.46 |

Each of the four instrumented launches parsed the Day 1 source exactly once after New Account and before reading. All twenty launches reached line 30 with the parsed source available. Caption hashes, transitions, control accessibility names and states, focus, and branch outcomes matched at all 30 advances within each choice. The samples do not establish a repeatable speedup for this action.

[Windows run and environment](https://github.com/Siuuuers/dwm/actions/runs/47444477606)
