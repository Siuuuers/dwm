from pathlib import Path
p=Path('scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd')
s=p.read_text()
s=s.replace('static func verify(', 'static var candidate_pairs := 0\n\nstatic func verify(')
loop=next(l for l in s.splitlines() if l.startswith(('\t\tfor b: Variant in constraints:', '\t\tfor b_entry: Dictionary in constraints_by_cell')))
s=s.replace(loop,loop+'\n\t\t\tcandidate_pairs += 1')
p.write_text(s)
