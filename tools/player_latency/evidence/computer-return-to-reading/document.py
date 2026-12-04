from pathlib import Path
import csv,json
root=Path(__file__).resolve().parent
def rows(f):return list(csv.DictReader((root/f).open()))
base=rows("baseline.csv");ab=rows("comparison.csv");ph=rows("phases.csv")
doc=["# Return from Computer to the story caption","","A mouse click closed the Day 1 six-button launcher or the restored Day 7 Challenge board. The probe timed synchronous input dispatch and the first subsequent post-draw callback. At that callback the Computer was closed, the caption hold was released, the scene tree was unpaused, the full caption text and line ID matched the pre-open values, and keyboard focus had returned to CheckComputer. The original Day 7 manual slot retained its byte digest. This measures the return to reading. Advancing to a subsequent line and physical scan-out are outside the interval.","","## Baseline","","Original commit `86604a57`, Godot 4.6.3. Each fresh process reads one profile, performs three openings and closings, and exits. Four Linux processes and six Windows processes covered each day. Repeat values use the median of the second and third observations in each process, then the median across processes. Windows used the verified baseline release PCK with the checksum-pinned standard Godot executable. Linux used the imported project with Xvfb and Mesa software rendering. Both used dummy audio.","","| Platform | Day | Close | Dispatch, ms | Drawn, ms |","| --- | ---: | --- | ---: | ---: |"]
for i in range(0,len(base),2):
 a,b=base[i:i+2];doc.append(f"| {a['platform']} | {a['day']} | {a['closing']} | {a['median_ms']} | {b['median_ms']} |")
doc+=["","## Draft caption lookup","","The existing draft changes how the pause controller finds a witnessed caption. Its head is `"+(root/'candidate.sha').read_text().strip()+"`. Baseline and draft were run on the same host within each paired series, alternating build and day order. The separate baseline-only and diagnostic series were excluded from these comparisons. All times are medians in milliseconds.","","| Platform | Day | Close | Baseline draw | Draft draw | Paired change | Faster pairs |","| --- | ---: | --- | ---: | ---: | ---: | ---: |"]
for r in ab:
 if r['metric']=='draw':doc.append(f"| {r['platform']} | {r['day']} | {r['closing']} | {r['baseline_ms']} | {r['draft_ms']} | {r['matched_change_ms']} | {r['faster_pairs']}/{r['pairs']} |")
doc+=["","## Synchronous work","","The two diagnostic builds add monotonic clock reads around calls in the original Linux revision. Each ran four processes per day. Child timings are nested within their callers. The detailed series also sums each caption control predicate across every rail update during a click. The uninstrumented builds supply the end-to-end timings.","","| Day 7 first close | Median ms |","| --- | ---: |"]
for r in ph:
 if r['series']=='detail' and r['day']=='7' and r['closing']=='first' and (r['phase'].startswith('_') or r['phase'] in ('Synchronize caption controls (inclusive)','Synchronize caption processing','Retire caption input','Resume presentation','Refresh host presentation','Notify caption listeners','Close Challenge panel')):
  doc.append(f"| {r['phase'].strip('_')} | {r['median_ms']} |")
doc+=["","Focus, board data, accessibility labels on the opened surface and caption digest were checked for both revisions. Native screen reader speech and physical input devices were unmeasured. Godot ObjectDB shutdown warnings appeared in some Linux processes, including the unmodified baseline. The reports reject engine errors and missing draws.","","Run `python3 report.py` beside the included logs to verify the records and regenerate the three CSVs. The Windows receipts and normalized records are in the evidence archive. The Linux instrument patches are diagnostic only.","","[Draft PR #728](https://github.com/Siuuuers/dwm/pull/728) · [Windows baseline]("+json.loads((root/'job.json').read_text())['url']+") · [Windows comparison]("+json.loads((root/'matched/job.json').read_text())['url']+")"]
(root/'README.md').write_text('\n'.join(doc)+'\n')
page=root/'README.md'
r=rows('extra.csv');wc=rows('rail-windows.csv');component=rows('rail-component.csv')
more=["","## Keeping reading-control button styles","","A separate candidate changes the reading-control rail after the instrumentation identified the cost of updating it. The rail keeps the existing per-button style boxes when only availability changes. A changed Skip or Auto selection rebuilds that button’s styles. Theme and localization configuration still rebuild all styles.","","| Platform | Day | Close | Baseline draw, ms | Candidate draw, ms | Faster pairs |","| --- | ---: | --- | ---: | ---: | ---: |"]
for item in r:
 if item['variant']=='Rail styles' and item['metric']=='draw':
    more.append(f"| Linux | {item['day']} | {item['stage']} | {item['base_ms']} | {item['candidate_ms']} | {item['faster_pairs']}/{item['pairs']} |")
for item in wc:
 if item['metric']=='draw':
    more.append(f"| Windows | {item['day']} | {item['closing']} | {item['baseline_ms']} | {item['candidate_ms']} | {item['faster_pairs']}/{item['pairs']} |")
more+=["","Each component process applied 64 changes per block, with 12 blocks per case and four matched pairs. Availability-only projections took "+component[0]['base_us']+" → "+component[0]['candidate_us']+" µs each ("+component[0]['speedup']+"×). Alternating Skip and Auto selection as well took "+component[1]['base_us']+" → "+component[1]['candidate_us']+" µs ("+component[1]['speedup']+"×).","","The close harness captured the full control rail image and all seven buttons’ text, accessible name, tooltip, disabled state, focus mode, geometry and vertical style margins. See the parity CSVs for all paired comparisons. The rail suite exercised five locales, 100%, 125% and 150% text sizes, palette and input changes. The seven-day journey passed all 3,456 assertions.","","## Bilingual caption lookup","","In a separate Linux Day 7 run, #728 was compared with the original under Japanese-primary and English-secondary settings. Each close returned the original bilingual caption and keyboard focus. Board digest and Japanese Home, Flag and Rules labels matched. The first and repeat draw medians are recorded in extra.csv.","","[Rail draft]("+ (root/'rail/pr.url').read_text().strip()+") · [Rail Windows comparison]("+json.loads((root/'rail/job.json').read_text())['url']+")"]
assert '3456' in (root/'rail/week.log').read_text() and 'All tests passed!' in (root/'rail/week.log').read_text()
page.write_text(page.read_text()+'\n'.join(more)+'\n')
s=page.read_text().replace("regenerate the three CSVs","regenerate the CSVs").replace("The Windows receipts and normalized records are in the evidence archive.","The Windows run records and normalized benchmark output are in the evidence archive. The first #728 Windows comparison rejected an export from an earlier revision before sampling. The completed comparison used a fresh export of the measured PR head.")
for row in r:
 if row['variant']=='Bilingual rail 150%' and row['metric']=='draw':
    s+=f"\nJapanese-primary and English-secondary Day 7, 150% text, high contrast, large targets. The {row['stage']} close took {row['base_ms']} → {row['candidate_ms']} ms, with {row['faster_pairs']}/{row['pairs']} pairs faster.\n"
page.write_text(s)
ci=json.loads((root/'rail/ci.json').read_text())
assert ci['headRefOid']==(root/'rail/candidate.sha').read_text().strip()
counts={}
for check in ci['statusCheckRollup']:counts[check['conclusion']]=counts.get(check['conclusion'],0)+1
assert counts.keys()<={'SUCCESS','SKIPPED'}
with page.open("a") as f:f.write(f"\nAt this revision, PR checks reported {counts['SUCCESS']} successes and {counts.get('SKIPPED',0)} skips.\n")
