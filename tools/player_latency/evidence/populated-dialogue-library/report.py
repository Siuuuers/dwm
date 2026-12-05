import csv,json
from pathlib import Path
p=Path(__file__).resolve().parent
def read(name):return list(csv.DictReader((p/name).open()))
s=read('summary.csv'); px=read('paper-comparisons.csv'); cache=read('font-cache.csv')
print('''# Browsing reached passages in the Dialogue Library

The baseline registration manifest at 86604a57 has no authored passages. This benchmark installs the project's two-passage DialogueLibraryFixture in a private process. It records two checkpoints through ProfileManager.stage_caption_history and flush_reading_history. Each passage has a reached caption. The longer one also has unreached entries, requirement text and an English/Traditional Chinese translation. This is a controlled workload for the unshipped populated Library.

Each process starts New Account on the first actionable title frame, visits the desktop apps, returns through Pause to title, installs the fixture and opens Gallery. At default 125% pixel typography, it either keeps English only or enables zh_HK as secondary. Using pointer input, it opens Dialogue, selects the other passage and the original passage twice, switches to Records, returns to Dialogue, then repeats the passage visits. It checks discovery before and after browsing, selection, visible copy and control geometry, accessibility names, language, scroll and focus. English and bilingual profiles each run six matched fresh-process pairs in alternating order. The OS file cache is uncontrolled.

Two independent cohorts compare builds within the same host and cohort. Linux uses the Godot 4.6.3 imported game, Xvfb, llvmpipe and dummy audio. Windows uses release PCKs on a windows-2022 runner with the matching Godot 4.6.3 console executable. Each Windows cohort has its own runner.

The layout variant temporarily detaches the passage container while rebuilding its labels and reattaches it once. The font cohort compares the original baseline with the existing [draft PR #695](https://github.com/Siuuuers/dwm/pull/695). That change disables compression of the four Godot readable CJK font imports and preserves their source fonts and fallback order. For Linux, the font comparison uses a separate project with identical baseline sources and the two already-generated Godot imports. The default imported bytes are checked against the original game cache. The Windows workflow imports and exports both variants.

Each time is a median in milliseconds. First and repeat openings are distinct. Each process contributes one median across its four selections of each passage length. The action sum covers eleven click-to-draw samples and excludes the gaps between actions and the diagnostic readbacks. Crop hashing occurs after timing in the font cohort only.
''')
for co in ['layout','font']:
 print('## '+('Passage label layout' if co=='layout' else 'CJK font import comparison')+'\n')
 print('| Host | Language | Action | Baseline | Candidate | Candidate faster |\n|---|---|---|---:|---:|---:|')
 for r in s:
  n={'first_dialogue_draw':'First Dialogue draw','repeat_dialogue_draw':'Repeat Dialogue draw','longer_passage_dispatch':'Longer passage input dispatch','longer_passage_draw':'Longer passage draw','all_actions_sum_draw':'Sum of eleven actions'}
  if r['cohort']==co and r['metric'] in n:
   print('| '+' | '.join([r['host'],r['language'],n[r['metric']],f"{float(r['baseline_ms']):.1f}",f"{float(r['candidate_ms']):.1f}",r['faster_pairs']+'/6'])+' |')
 print()
print('## Checks\n')
for h in ['linux','windows']:
 for lang in ['en','dual']:
  rs=[r for r in px if r['host']==h and r['language']==lang]
  print(f"- {h} {lang} had {sum(int(r['matching']) for r in rs)}/{sum(int(r['comparisons']) for r in rs)} identical passage-region pixel hashes across paired builds.")
for h in ['linux','windows']:
 for lang in ['en','dual']:
  rs=[r for r in cache if r['host']==h and r['language']==lang]
  print(f"- {h} {lang} had the Hong Kong Source Han font cached before the first Dialogue click in {sum(r['cached_before_first_dialogue']=='True' for r in rs)}/{len(rs)} processes and after the click in {sum(r['cached_after_first_dialogue']=='True' for r in rs)}/{len(rs)}.")
print('''
Baseline, layout and existing font revisions each passed six fixture-creation tests with 70 assertions, then 85 focused tests with 4,887 assertions. The rendered Library test covers reached and unread passages, language changes, bilingual text, focus, scrolling and discovery reset. All nine rendered test images per revision matched baseline. Day 7 restores in English and Japanese/English preserved the source save bytes, restored line and rendered drawer state. Linux reports an unavailable native speech synthesizer. Audible system speech is outside this comparison.

## Reproducing the measurements

Set HISTORY_GAME to a disposable imported checkout including the measured commits. Set GODOT_BIN, XVFB_BIN and HISTORY_FIXTURE (the Day 7 manual-save fixture). Run bash measure.sh for the layout comparison. For font/measure.sh, first extract git archive 86604a57 under font/game and set FONT_IMPORTS to the directory containing the Godot 4.6.3 compressed and plain imports of the four CJK faces. The imported filenames and SHA-256 hashes are recorded in font/linux-imports.csv. Each windows/ directory contains the corresponding clean-import release workflow. Run font/check-shadow.sh, analyze.py and verify.py to repeat the regression checks and generate all summary CSVs.
''')
for root,title in [(p,'Windows layout comparison'),(p/'font','Windows font comparison')]:print('['+title+']('+json.loads((root/'windows/run.json').read_text())['url']+')\n')
