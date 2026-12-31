"""Run isolated, silent local UrhoX QA. No Maker remote, account or cloud game writes."""
import argparse, uuid, functools, http.server, json, os, pathlib, shutil, subprocess, sys, threading
from pathlib import Path
p = argparse.ArgumentParser()
p.add_argument("mode", nargs="?", default="market")
p.add_argument("--size", default="390x844")
p.add_argument("--frames", type=int)
p.add_argument("--prepare",action="store_true")
p.add_argument("--runtime",type=Path,required=True)
p.add_argument("--silent",type=Path,required=True)
p.add_argument("--tools",type=Path,required=True)
a=p.parse_args()
if a.frames is None: a.frames=1940 if a.mode=="play" else 295
root=Path(__file__).resolve().parents[1]
folder=root/".tmp"/"validation"
folder.mkdir(parents=True, exist_ok=True)
os.environ.update(PYTHONUTF8="1",TEMP=str(root/".tmp"),TMP=str(root/".tmp"))
if a.prepare:
    for n in (".project","assets","scripts"):
        shutil.copytree(root/n, folder/n, dirs_exist_ok=True)
    # Every staged boot has its own filename prefix, even if the runtime cache is reused.
    store=folder/"scripts"/"Walnut"/"Store.lua"
    source=store.read_text("utf-8").replace('"walnut_run_v2_"','qaPrefix')
    store.write_text('local qaPrefix=assert(table.concat(GetArguments()," "):match("%-qaid=(%w+)")).."_"\n'+source,"utf-8")
    flow=root/"tests"/"scene.lua"
    if flow.exists():
        with (folder/"scripts"/"main.lua").open("a",encoding="utf-8") as fp:
            fp.write("\n"+flow.read_text(encoding="utf-8")+"\n"+(root/"tests"/"flow.lua").read_text(encoding="utf-8")+"\n")
    with (root/".tmp"/"prepare.log").open("w",encoding="utf-8") as fp:
        subprocess.run([sys.executable,str(a.tools/"project_builder.py"),"--project",str(folder),"--force-enhanced-refs","--no-7z","--no-compress"],stdout=fp,stderr=subprocess.STDOUT,check=True)
class Handler(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*args):pass
    def end_headers(self):
        self.send_header("Cache-Control","no-cache")
        super().end_headers()
    def do_GET(self):
        if self.path.endswith("/"):self.path+="latest.json"
        super().do_GET()
host=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(Handler,directory=str(folder/"dist")))
threading.Thread(target=host.serve_forever,daemon=True).start()
w,h=a.size.split("x")
out=root/".qa-artifacts"/(a.mode+"-"+a.size)
out.mkdir(parents=True,exist_ok=True)
cache=root/".tmp"/("runtime-360x667" if a.size=="360x667" else "runtime-390x844")
cache.mkdir(exist_ok=True)
cmd=[sys.executable,str(a.silent),"--wrapper-cwd",str(folder),"--wrapper-timeout","115","--exec",str(a.runtime),f"-game_url=http://127.0.0.1:{host.server_port}/",f"-game_path={cache}","-skip_login","-walnut-offline","-p=Res","-log=info","-w","-width="+w,"-height="+h,"-nosound","-validate",f"-validate-frames={a.frames+12}","-validate-timeout=90",f"-validate-output={out/'validate.json'}",f"-screenshot={out/'screen.png'}",f"-screenshot-frame={a.frames}","-walnut="+a.mode,"-qaid=qa"+uuid.uuid4().hex[:12]]
with (out/"runtime.log").open("w",encoding="utf-8") as log:
    rc=subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT).returncode
host.shutdown()
print(a.mode,rc)
rep=out/"validate.json"
if rep.exists():
    q=json.loads(rep.read_text(encoding="utf-8"))
    print(q.get("result"),q.get("frames_completed"),str(q.get("phases"))[:500],q.get("max_frame_time_ms"))
log=(out/"runtime.log").read_text(encoding="utf-8",errors="replace")
if a.mode=="carePairVerify5":
    assert "[CarePairTest] PASSED" in log, "pair interaction did not finish"
if a.mode in ("stallTouch","stallOffer"):
    assert "[StallTest] PASSED" in log, "stall interaction did not finish"
if a.mode=="streetFlow":
    assert "[StreetTest] PASSED" in log, "street interactions incomplete"
if a.mode=="stallTouch":
    assert "[StallTest] RECOVERED" in log, "pending edits did not survive switching"
if a.mode=="mixTouch":
    assert "[MixTest] PASSED 63 stages" in log, "guide interaction did not finish"
if a.mode=="play":
    assert "[WalnutTest] PASSED" in log, "flow did not finish"
    print("Interaction sequence complete")
sys.exit(rc)
