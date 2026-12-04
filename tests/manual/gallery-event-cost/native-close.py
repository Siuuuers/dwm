"""Launch the regular main scene, open Gallery with X11 keys, then use the confirmed Shut down action."""
import argparse
import ctypes as C
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time

parser = argparse.ArgumentParser()
for arg in ("game", "engine", "output"):
    parser.add_argument("--" + arg, type=Path, required=True)
parser.add_argument("--label", required=True)
args = parser.parse_args()
args.output.mkdir(parents=True, exist_ok=True)
manual = Path(__file__).resolve().parents[1]
x = C.CDLL("libX11.so.6")
xt = C.CDLL("libXtst.so.6")
ptr = C.c_void_p
win = C.c_ulong
x.XOpenDisplay.argtypes = [C.c_char_p]
x.XOpenDisplay.restype = ptr
display = x.XOpenDisplay(None)
assert display
x.XStringToKeysym.argtypes = [C.c_char_p]
x.XStringToKeysym.restype = win
x.XKeysymToKeycode.argtypes = [ptr,win]
x.XKeysymToKeycode.restype = C.c_uint
x.XSetInputFocus.argtypes = [ptr,win,C.c_int,win]
x.XFlush.argtypes = [ptr]
xt.XTestFakeKeyEvent.argtypes = [ptr,C.c_uint,C.c_int,win]

def key(name):
    code=x.XKeysymToKeycode(display,x.XStringToKeysym(name.encode()))
    for pressed in [1,0]:
        xt.XTestFakeKeyEvent(display,code,pressed,0)
        x.XFlush(display)
        time.sleep(0.08)

def crop(window):
    return subprocess.check_output(["import","-window",hex(window),"-crop","760x480+410+65","+repage","-depth","8","rgb:-"])

for name in ["one","two","three"]:
    label=args.label+"-"+name
    log=args.output/("player-"+label+".log")
    with tempfile.TemporaryDirectory() as home, log.open("w") as out:
        user=Path(home)/"godot/app_userdata/DWM"
        user.mkdir(parents=True)
        original=(manual/"empty-gallery-profile/en.json").read_bytes()
        for f in ["profile.json","profile.json.bak"]:(user/f).write_bytes(original)
        with subprocess.Popen([args.engine,"--path",args.game,"--verbose",
                               "--windowed","--rendering-method","gl_compatibility","--audio-driver","Dummy"],
                              stdout=out,stderr=subprocess.STDOUT,env=dict(os.environ,XDG_DATA_HOME=home,LIBGL_ALWAYS_SOFTWARE="1")) as child:
            try:
                time.sleep(7)
                tree=subprocess.check_output(["xwininfo","-root","-tree"],text=True)
                match=re.search(r'(0x[0-9a-f]+) "DWM[^"]*"',tree)
                if not match:raise RuntimeError(tree)
                window=int(match[1],16)
                before=crop(window)
                x.XSetInputFocus(display,window,1,0)
                for button in ("Down","Down","Return"):key(button)
                time.sleep(2)
                after=crop(window)
                assert len(after)==len(before) and sum(a!=b for a,b in zip(before,after))>10000
                if name=="one":
                    subprocess.run(["import","-window",hex(window),str(args.output/("player-"+label+".png"))],check=True)
                for button in ("Return","Down","Down","Return"):
                    key(button)
                time.sleep(0.4)
                key("Tab")
                key("Return")
                assert child.wait(timeout=15)==0
            finally:
                if child.poll() is None:child.kill()
        for f in ("profile.json","profile.json.bak"):assert (user/f).read_bytes()==original
        out.flush()
        print(json.dumps(dict(label=label,title_hash=hashlib.sha256(before).hexdigest(),gallery_hash=hashlib.sha256(after).hexdigest(),
                              warning="ObjectDB instances leaked" in log.read_text())),flush=True)
