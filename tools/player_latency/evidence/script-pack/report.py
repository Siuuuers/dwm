from pathlib import Path
import csv
p=Path(__file__).resolve().parent
rows=list(csv.DictReader((p/'summary.csv').open()))
print("""# Windows script packaging and player latency

This benchmark changes only the Windows Desktop preset from compressed GDScript binary tokens (mode 2) to uncompressed binary tokens (mode 1). Both packs contain the desktop draft changes #685, #686, #691 and #741 over 86604a57. One Windows 2022 cloud runner and Godot 4.6.3 ran both packs with the compatibility renderer. Each of six app-opening orders ran twice with each pack, reversing the pair order on the second pass. Each of the 24 processes used fresh app data. The engine console loaded each Windows release pack. The comparison covers the first visit to each app on Day 1.

| Median elapsed time (ms) | Compressed | Uncompressed | Pairs faster uncompressed |
|---|---:|---:|---:|""")
for label, key in [('Engine start to usable title','engine_to_title'),('New Account to dialogue','new_account'),('Open desktop','desktop'),('Contacts first opening','contacts'),('Shop first opening','shop'),('Minesweeper first opening','minesweeper'),('Sum of three first openings','app_draw_sum'),('Sum of measured actions from New Account through desktop close','account_through_close_sum')]:
    row,=[r for r in rows if r['scope']=='all' and r['metric']==key]
    print(f"| {label} | {float(row['baseline_ms']):.2f} | {float(row['candidate_ms']):.2f} | {row['faster_pairs']}/{row['pairs']} |")
print("""
App openings include input dispatch through the measured drawn frame. The route sum excludes time between actions, process launch, and the separately recorded desktop reopen. Engine-to-title begins at Godot's time origin. The paired differences and separate dispatch samples are available in the CSV files. These measurements include frame scheduling and any concurrent background resource work.""")
packages=[line.split() for line in (p/'windows/packages.txt').read_text().splitlines()]
sizes={v:int(size) for v,name,size,_ in packages if name=='DWM.pck'}
print(f"\nThe compressed-token PCK was {sizes['base']:,} bytes and the uncompressed-token PCK was {sizes['three']:,} bytes. The Windows executable hash was identical.")
print("""
Every pair matched for launcher controls, app controls, semantic keyboard focus, final dialogue ID, caption digest and focus restoration. A separate clean export of the Windows preset on Linux compared every archive member and decoded each GDScript token stream with Zstandard. See token-audit.txt for the counts and digest. This covers script content and the measured desktop route. Existing saves, other story days, board outcomes and accessibility outside the route were not separately exercised here.

Run `python3 analyze.py` and `python3 verify-windows.py` to recheck the Windows records. The run receipt and raw logs are under windows/. To repeat the token audit, set AUDIT_GAME to a disposable checkout of 86604a57, set GODOT_BIN to Godot 4.6.3 and run `bash export-audit.sh`. The local audit uses ZIP containers so every exported member can be read directly. Timing measurements use Windows PCKs.""")
