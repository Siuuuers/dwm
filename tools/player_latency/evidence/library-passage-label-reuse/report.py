from pathlib import Path
import csv,json
p=Path(__file__).resolve().parent
rows=list(csv.DictReader((p/'summary.csv').open()))
print('''# Reusing populated Dialogue Library passage labels

The [prior populated-Library comparison](https://github.com/Siuuuers/dwm/tree/09cfff92139dae4c851e1198d25661b54357f69b/tools/player_latency/evidence/populated-dialogue-library) measured repeat passage dispatch after the first font load. This study keeps the original 86604a57 build, fixture, fonts, gameplay and player actions as the control.

Baseline discards every passage label and constructs a fresh label for each title, dialogue line, translation, requirement or unread placeholder on selection or refresh. The reuse variant updates labels already occupying a position, creates missing labels and removes surplus children before returning. It clears an old story font when that position now needs inherited UI typography. The guard variant also checks existing font and ink overrides before setting them again. Neither candidate keeps a detached label pool.

## Workload

The baseline registration manifest has no authored passages. Every process opens New Account, visits the three desktop applications, returns to title and uses ProfileManager to register the project's two reached-passage test fixture. Gallery then receives the same pointer actions as a player. At 125% text size the driver visits Dialogue, selects the shorter and longer passage twice, goes to Records, and returns to Dialogue and alternates between the two passages twice again. English and English/Traditional Chinese are separate fresh-process workloads.

The first cohort pairs baseline and reuse six times per language, alternating the order. The second compares baseline, reuse and guarded reuse under all six orders per language on each host. Linux uses a Godot 4.6.3 imported project with Xvfb, llvmpipe and dummy audio. Windows uses matched clean-import release PCKs and the standard Godot 4.6.3 console executable on a single windows-2022 runner per cohort. Compare within a host, language and cohort.

Dispatch includes delivery of the pointer input to the game. Draw includes the wait for the first completed frame after input. A per-process shorter or longer passage value is the median of four visits. Each table entry is the median of six process values for that build. The sum of eleven draws excludes gaps between actions. Raw and paired results for both cohorts are in samples.csv and summary.csv.
''')
print('## Three-build results\n')
keys=['shorter_passage_dispatch','shorter_passage_draw','longer_passage_dispatch','longer_passage_draw','repeat_dialogue_dispatch','repeat_dialogue_draw','first_dialogue_draw','all_actions_sum_draw']
for h in ['linux','windows']:
 print('### '+h.capitalize()+'\n')
 print('| Language | Action (ms) | Baseline | Reuse | Guarded reuse | Guarded faster than baseline |\n|---|---|---:|---:|---:|---:|')
 for lang in ['en','dual']:
  for k in keys:
   a,b=[next(r for r in rows if (r['cohort'],r['candidate'],r['host'],r['language'],r['metric'])==('three',v,h,lang,k)) for v in ['reuse','guard']]
   print('| '+' | '.join([lang,k.replace('_',' '),a['baseline_ms'],a['candidate_ms'],b['candidate_ms'],b['faster_pairs']+'/6'])+' |')
 print()
print('## Regression coverage\n')
for row in csv.DictReader((p/'tests.csv').open()):
 print(f"- {row['variant']} {row['suite']} passed {row['tests']} tests with {row['assertions']} assertions.")
print('''
Every paired timing trial checked all eleven action states, including the actual passage copy, accessibility names, selected row, content languages, text geometry, scroll offset and keyboard focus. Browsing preserved the saved discovery state. In the independent Linux rendered regression suite, all nine captures per build matched baseline across English, Traditional Chinese, bilingual layout, sizing and focus. A specific regression assertion checks that the secondary text position switches back to inherited typography when it becomes unread UI copy. Day 7 restores matched the baseline line, focus, translated labels and drawer pixels in English and Japanese/English. The original manual slots retained their bytes. Audible system speech remained unverified on the Linux runner.

## Reproduction

Use an isolated cloud checkout with these revisions, Godot 4.6.3 and Xvfb. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN and run bash measure.sh and bash overrides/measure.sh sequentially. For the regression run, set CHECKOUT_FOR_TESTS to a separate, disposable, imported baseline checkout and HISTORY_FIXTURE to the existing Day 7 manual-save fixture. bash checks.sh substitutes the individually measured library script and captures the results. analyze.py and verify.py verify the logs and generate the CSVs. The windows/ directories contain the package comparison drivers and release workflow definitions.
''')
for root,name in [(p,'Windows paired run'),(p/'overrides','Windows three-build run')]:
 print('['+name+']('+json.loads((root/'windows/run.json').read_text())['url']+')\n')
