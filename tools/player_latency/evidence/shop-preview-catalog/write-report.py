from pathlib import Path
import csv,json
p=Path(__file__).resolve().parent
def table(f,heading):
 lines=list(csv.reader((p/f).open()));print('\n'+heading+'\n');print('| '+' | '.join(lines[0])+' |');print('|'+'---|'*len(lines[0]))
 for r in lines[1:]:print('| '+' | '.join(r)+' |')
print('''# Purchase eligibility while browsing the Day 1 Shop

Baseline is 86604a57. Six independent baseline Godot 4.6.3 Linux sessions traced seven parts of GameState purchase preparation while browsing all eight public items at the first story line. The trace added wall-clock probes around calls. Each trace session interleaved a different selection, a repeat click and an idle frame in one of six orders. Each condition covered two circuits of the eight products. The report uses a median per process followed by a median across six processes. Local catalog lookup, typed consequence equality and context capture were each small contributors to the previous aggregate purchase check.''')
table('phases.csv','## Baseline Linux timings in microseconds')
print('''
## Candidate

DataCatalog caches the six items with fixed currency, price and effect rows on their first detail lookup. It duplicates the dictionary and nested effects before handing details to another caller. Unknown IDs and the three entries backed by the Minesweeper registry follow the original lookup path. The candidate uses the original purchase rules, commit logic, rendering, saves and timing settings.

In a separate comparison, each host ran six fresh baseline/candidate pairs in alternating order. The driver creates a new account, visits Contacts, opens the Shop, and inspects all eight items twice by pointer before returning to the same story line. The lookup loop follows the last timed selection, using a new catalog in the same process, warmed once for each item. Each family was queried 200 times per member. Each process checked that a caller can change its returned price and clear its effects without altering the following result. Full records, checksums and missing-item behavior matched the baseline. Windows release PCKs ran with the same console binary on a single runner. Linux used an imported project, Xvfb and llvmpipe.''')
table('lookup-summary.csv','### Isolated detail lookup in microseconds per call')
table('comparison/summary.csv','### Selection input and first completed draw in milliseconds')
print('''
A separate six-pair Linux comparison called the mounted Shop provider for quantities one and two, covering fixed items, registered items, Supportz and a missing item. It repeated each combination 32 times. The result dictionary for every call matched its original baseline equivalent. The entire captured run snapshot compared equal before and after each batch. The starting balances made these preview cases refusals. The isolated transaction test funded an accepted purchase, retried the command, saved and loaded it. The first baseline transaction run logged a native speech error on opening Settings during the test. With a test-only unavailable speech backend, the same baseline and candidate both completed the transaction suite. This second benchmark measures the purchase eligibility API, including session admission, lookup and purchase rules. The registry-and-unknown group includes the cheaper unknown-ID rejection.''')
table('eligibility-summary.csv','### Mounted purchase eligibility in microseconds per call')
table('comparison/tests.csv','## Linux Shop regressions')
table('purchase-checks.csv','### Isolated purchase, duplicate, save and load')
print('''
Each of the 128 Linux card pixel comparisons matched. All timed browsing sessions matched captured product details, accessible copy, quantity, focus and scroll. Synthetic input and software rendering cannot establish physical display or screen-reader timing.
''')
print('[Windows job]('+json.loads((p/'windows/run.json').read_text())['url']+')')
print('''\n## Reproduction\n
Use separate disposable imported checkouts of the baseline. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN. Run phases/measure.sh, comparison/measure.sh, comparison/compare-checks.sh and eligibility/measure.sh sequentially. windows/ contains the release benchmark workflow and trial driver. With the logs present, run analyze.py phases, comparison/analyze.py, lookup.py, verify-eligibility.py and verify-windows.py.''')
