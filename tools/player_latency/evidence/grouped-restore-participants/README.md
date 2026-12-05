# Grouping required restore participant scripts at startup

Baseline 86604a57 requests eight required restore participant scripts separately in Godot's background loading queue. Each request can finish before the main loop observes completion. The candidate requests one script that references the same eight participants. ApplicationBootstrap instantiates them in the original order with the same service arguments. The group still loads after the first drawn title. No authored waits, animation speeds, save formats or restore transactions changed.

## First New Account click

The table shows milliseconds per process, summarized as medians. The last column counts pairs for which the candidate interval was shorter. Each host and build format uses its own baseline and candidate. A source checkout and exported Windows package have different script formats.

| Engine and data | Interval | Baseline | Grouped | Median paired change | Faster pairs |
|---|---|---:|---:|---:|---:|
| Linux checkout | Restore scripts active in loader | 105.7 | 52.6 | -58.3 | 12/12 |
| Linux checkout | Click to observed runtime readiness | 2,075.2 | 1,998.5 | -86.1 | 8/12 |
| Linux checkout | Click to drawn caption | 2,455.7 | 2,341.0 | -104.9 | 9/12 |
| Linux checkout | Engine uptime at drawn caption | 4,859.8 | 4,666.5 | -64.7 | 8/12 |
| Linux checkout | Longest interval between process frames | 310.3 | 291.2 | -21.5 | 8/12 |
| Linux checkout | 95th percentile process-frame interval | 18.5 | 18.6 | +0.4 | 3/12 |
| Windows checkout | Restore scripts active in loader | 144.2 | 64.0 | -80.2 | 12/12 |
| Windows checkout | Click to observed runtime readiness | 2,564.8 | 2,476.5 | -83.6 | 12/12 |
| Windows checkout | Click to drawn caption | 2,948.9 | 2,858.9 | -97.5 | 12/12 |
| Windows checkout | Engine uptime at drawn caption | 6,138.6 | 6,031.9 | -103.4 | 11/12 |
| Windows checkout | Longest interval between process frames | 327.5 | 323.3 | -2.0 | 8/12 |
| Windows checkout | 95th percentile process-frame interval | 16.4 | 16.4 | +0.1 | 4/12 |
| Windows release PCK | Restore scripts active in loader | 128.5 | 48.0 | -80.5 | 12/12 |
| Windows release PCK | Click to observed runtime readiness | 1,743.8 | 1,649.4 | -88.1 | 12/12 |
| Windows release PCK | Click to drawn caption | 2,046.2 | 1,966.1 | -92.0 | 12/12 |
| Windows release PCK | Engine uptime at drawn caption | 4,357.8 | 4,283.8 | -55.2 | 10/12 |
| Windows release PCK | Longest interval between process frames | 244.3 | 248.0 | +1.4 | 4/12 |
| Windows release PCK | 95th percentile process-frame interval | 16.5 | 24.7 | +1.7 | 4/12 |

## Existing Day 7 manual save

Log In is pressed on the first enabled title frame before runtime readiness. Once the save drawer draws, the driver selects the occupied slot and confirms Load, waits for the saved caption to fully reveal, then opens and closes the challenge three times.

| Engine and data | Interval | Baseline | Grouped | Median paired change | Faster pairs |
|---|---|---:|---:|---:|---:|
| Linux checkout | Log In to first drawn save drawer | 2,083.7 | 2,031.7 | +29.7 | 3/6 |
| Linux checkout | Log In to revealed saved caption | 2,439.7 | 2,373.9 | +12.7 | 3/6 |
| Linux checkout | Load to revealed saved caption | 328.4 | 309.4 | -7.6 | 3/6 |
| Linux checkout | First challenge draw | 147.0 | 126.2 | -17.9 | 4/6 |
| Windows checkout | Log In to first drawn save drawer | 1,966.1 | 1,869.2 | -88.3 | 6/6 |
| Windows checkout | Log In to revealed saved caption | 2,205.9 | 2,109.6 | -87.8 | 6/6 |
| Windows checkout | Load to revealed saved caption | 226.9 | 229.8 | +3.7 | 2/6 |
| Windows checkout | First challenge draw | 151.0 | 152.1 | +0.5 | 2/6 |

## Coverage and limitations

These runs use Godot 4.6.3 standard, compatibility rendering and dummy audio. Linux uses Xvfb and llvmpipe. Each Windows cohort uses one windows-2022 runner. Each launch has a private data directory. Disk caches remain under host management. For fresh New Account each of twelve pairs runs both revisions with the first position balanced and shuffled in advance. For Log In the first six pair orders give three starts to each variant. Results include every successful process in each cohort. Paired differences subtract baseline from candidate. Summary.csv includes descriptive bootstrap intervals from 10,000 resamples of the within-pair differences.

The driver samples the loader at the process-frame boundary, before and after an ordinary title click. The participant interval sums observed frames with one of the eight participant requests active or with the grouped request active. It includes dependency loading and time until completion is observed. These timings are wall-clock observations. Frame intervals cover the New Account click through the first post-draw after reading-history admission. The longest and 95th-percentile intervals omit the two partial frame intervals at the measurement boundaries. Physical input-to-display latency and native speech were outside this test.

The fresh route then opens Contacts, Shop and Minesweeper, returns Home after each, and closes and reopens the desktop. Logs check all six launcher controls, accessible labels, focus, app state, and the caption ID and text hash. The Day 7 route checks challenge state, focus, a rendered panel region and manual slot bytes. Additional restore checks compare four Save drawer presentations in English and Japanese/English against baseline.

The bootstrap, title, restore participant, run isolation and cold rollback suites passed 35 tests and 344 assertions on the candidate.

## Reproduction

Set HISTORY_GAME to a disposable imported checkout containing both commits in revisions. Set GODOT_BIN and XVFB_BIN, and point HISTORY_FIXTURE at tests/manual/issuer-title-profile from 95bb4f87. Run verify.sh, restore/verify.sh, check-tests.sh and check-save.sh using Bash. Run python3 restore-check/check.py and python3 report.py to validate the logs. The packaging workflow exports the Windows Desktop release preset for each revision and runs the same external driver against the PCK with the matching standard desktop engine. It records executable and PCK hashes. The Windows workflows and original source-file inputs are reachable from the evidence commit.

- [Fresh Windows checkout](https://github.com/Siuuuers/dwm/actions/runs/47454114234)
- [Restored Windows checkout](https://github.com/Siuuuers/dwm/actions/runs/47454181979)
- [Fresh Windows release PCK](https://github.com/Siuuuers/dwm/actions/runs/47454385774)

## Frame timing and shutdown

On Windows release data the first caption arrived sooner in all twelve pairs. The median of the per-process longest frame intervals moved from 244.3 to 248.0 ms. The 95th-percentile interval moved from 16.5 to 24.7 ms. Frame-counts.csv also records full frame counts and counts over fixed thresholds, since the number of frames within the timed startup changes between revisions.

Two Linux processes per revision quit through ApplicationBootstrap while Godot reported an active participant request. In all four processes the loader entered its closing phase, drained the active request and emptied the pending queue. The original manual slot bytes were verified after exit. See quit/verify.sh.

