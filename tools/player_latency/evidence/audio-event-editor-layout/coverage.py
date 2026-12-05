from pathlib import Path
import fcntl,io,csv,gzip,os,sys
p=Path(__file__).resolve().parent;f=Path('/workspace/shared/dwm-runtime-coverage.csv')
url='https://github.com/Siuuuers/dwm/tree/'+(p/'published.sha').read_text().strip()+'/tools/player_latency/evidence/audio-event-editor-layout'
with f.open('r+b') as dest:
 fcntl.flock(dest,fcntl.LOCK_EX);original=dest.read()
 rd=csv.DictReader(io.StringIO(original.decode(),newline=''));rows=list(rd);fields=rd.fieldnames
 for row in rows:
  if row['runtime_system'] in ['Startup and title','New game and scene switching'] and url not in row['current_evidence']:
   row['current_evidence']+=' '+(p/'decision.txt').read_text().strip()+' '+url
 out=io.StringIO(newline='');w=csv.DictWriter(out,fieldnames=fields);w.writeheader();w.writerows(rows);updated=out.getvalue().encode()
 if updated!=original:
  journal=f.with_suffix('.audio-layout-original.csv.gz')
  with journal.open('xb') as backup:
   backup.write(gzip.compress(original));backup.flush();os.fsync(backup.fileno())
  assert gzip.decompress(journal.read_bytes())==original
  try:
   os.posix_fallocate(dest.fileno(),0,len(updated))
   dest.seek(0);dest.write(updated);dest.truncate();dest.flush();os.fsync(dest.fileno())
   dest.seek(0);assert dest.read()==updated
  except BaseException:
   dest.seek(0);dest.write(original);dest.truncate();dest.flush();os.fsync(dest.fileno());raise
  journal.unlink()
