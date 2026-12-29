"""Run the unchanged game locally, without a Maker account, remote build or cloud writes."""
import functools
import http.server
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import threading

root=Path(__file__).resolve().parents[1]
maker=Path.home()/".taptap-maker"
tools=sorted((maker/"preview-tools").glob("*/project_builder.py"),key=lambda p:p.stat().st_mtime)
engines=[p for p in (maker/"runtime").glob("runtime-*/UrhoXRuntime.exe")
         if (p.parent/"build.json").is_file() and json.loads((p.parent/"build.json").read_text("utf-8")).get("version")=="1.42.5"]
if not tools or not engines:
    raise SystemExit("请先准备 TapTap Maker 本地预览工具和 UrhoX 1.42.5。")
check="--check" in sys.argv
work=root/".tmp"/("smoke" if check else "play")
project=work/"source"
cache=work/"cache" if check else root/".local-play"
project.mkdir(parents=True,exist_ok=True)
cache.mkdir(exist_ok=True)
if not check and not (cache/".gitignore").exists():
    (cache/".gitignore").write_text("*\n",encoding="ascii")
os.environ.update(PYTHONUTF8="1",TEMP=str(work),TMP=str(work))
class Host(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*args): pass
    def list_directory(self,path):
        self.send_error(404)
    def do_GET(self):
        if self.path=="/": self.path="/latest.json"
        super().do_GET()
try:
    # The engine namespaces saves by server address. Keep the play port stable across launches.
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0 if check else 17826),
        functools.partial(Host,directory=str(project/"dist")))
except OSError:
    raise SystemExit("试玩端口已被占用，请确认是否已经打开游戏。")
with server:
    print("正在准备开个核桃，请稍候…",flush=True)
    # First run can reuse only the public engine packages warmed by the production smoke check.
    public="tapcode-sce.spark.xd.com"
    warm=root/".tmp"/"smoke"/"cache"/public
    if not check and warm.is_dir() and not (cache/public).exists():
        shutil.copytree(warm,cache/public)
    for name in (".project","assets","scripts"):
        shutil.copytree(root/name,project/name,dirs_exist_ok=True)
    with (work/"prepare.log").open("w",encoding="utf-8") as log:
        subprocess.run([sys.executable,str(tools[-1]),"--project",str(project),"--force-enhanced-refs","--no-7z","--no-compress"],
                       stdout=log,stderr=subprocess.STDOUT,cwd=work,check=True)
    threading.Thread(target=server.serve_forever,daemon=True).start()
    command=[str(engines[0]),f"-game_url=http://127.0.0.1:{server.server_port}/",f"-game_path={cache}",
        "-skip_login","-walnut-offline","-p=Res","-log=info","-w","-width=390","-height=844"]
    if check:
        out=root/".qa-artifacts"/"startup"
        out.mkdir(parents=True,exist_ok=True)
        silent=Path.home()/".codex/skills/minigame-ui-spec/scripts/silent_preview_validate.py"
        command=[sys.executable,str(silent),"--wrapper-cwd",str(work),"--exec"]+command+[
            "-validate","-validate-frames=235","-validate-timeout=100",f"-validate-output={out/'validate.json'}",
            f"-screenshot={out/'screen.png'}","-screenshot-frame=205"]
    print("正在进入市集。本机试玩不连接云榜。请保留本窗口，退出游戏后会自动关闭。",flush=True)
    with (work/"runtime.log").open("w",encoding="utf-8") as log:
        result=subprocess.run(command,cwd=work,stdout=log,stderr=subprocess.STDOUT)
    server.shutdown()
    if result.returncode:
        raise SystemExit("试玩启动异常，日志保存在 "+str(work/"runtime.log"))