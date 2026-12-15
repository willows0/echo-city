"""Isolated preview of a real CC BY human scan. Never replaces the main game's model."""
import hashlib, json, shutil, struct, subprocess, sys, tempfile, threading, functools
from pathlib import Path
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler

ROOT=Path(__file__).resolve().parent
OUT=ROOT/"web-build"/"review"
OUT.mkdir(parents=True,exist_ok=True)
PIN="07509b4b98f9c0ed3fac729672ffdc6beba62d9a"
BASE="https://raw.githubusercontent.com/Eibriel/RobotAnomaly/"+PIN+"/objects/"
CMU="https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/09a07f54f3bbb58797325f009282d0b2048a2871/data/035/"
def fetch(url,p,expected=None,max_size=8_000_000):
    subprocess.run(["curl","-fL","--retry","2","--connect-timeout","15","--max-time","60","--output",str(p),url],check=True)
    b=p.read_bytes()
    if not b or len(b)>max_size: raise ValueError("Invalid source size: "+str(p))
    if expected and hashlib.sha1(("blob "+str(len(b))+"\0").encode()+b).hexdigest()!=expected:
        raise ValueError("Source Git blob hash differs: "+str(p))
    return b
with tempfile.TemporaryDirectory(prefix="echo-scan-") as td:
    work=Path(td)
    doc=json.loads(fetch(BASE+"CEO.gltf",work/"CEO.gltf",None))
    binary=bytearray(fetch(BASE+"CEO.bin",work/"CEO.bin"))
    img=fetch(BASE+"ceo_textures/MikeAlger_Texture.jpg",work/"texture.jpg","d3e95b0efbc8345dc141125627aa8e03419d9d30")
    if len(doc["buffers"])!=1 or doc["buffers"][0]["byteLength"]!=len(binary) or not img.startswith(b"\xff\xd8"):
        raise ValueError("Scan buffer or photograph invalid")
    if len(doc["skins"])!=1 or len(doc["skins"][0]["joints"])<45 or len(doc["meshes"])!=3:
        raise ValueError("Missing complete scan rig")
    if any(n.get("name","").startswith("mixamorig_") for n in doc["nodes"]) is False:
        raise ValueError("Expected Mixamo skeleton")
    if len(doc["images"])!=1 or doc["images"][0].get("uri")!="ceo_textures/MikeAlger_Texture.jpg":
        raise ValueError("Unexpected texture")
    binary.extend(b"\0"*((-len(binary))%4))
    view=len(doc["bufferViews"])
    doc["bufferViews"].append({"buffer":0,"byteOffset":len(binary),"byteLength":len(img)})
    doc["images"][0].pop("uri")
    doc["images"][0]["bufferView"]=view
    binary.extend(img);binary.extend(b"\0"*((-len(binary))%4))
    doc["buffers"]=[{"byteLength":len(binary)}]
    # Keep only the standing source pose; not the source game's unrelated actions.
    doc["animations"]=[a for a in doc.get("animations",[]) if a.get("name")=="Standing"]
    if len(doc["animations"])!=1: raise ValueError("Source standing pose missing")
    j=json.dumps(doc,separators=(",",":")).encode()
    j+=b" "*((-len(j))%4)
    glb=struct.pack("<5I",0x46546c67,2,28+len(j)+len(binary),len(j),0x4e4f534a)+j+struct.pack("<2I",len(binary),0x004e4942)+binary
    (OUT/"candidate.glb").write_bytes(glb)
    for name,file in (("walk","35_01.bvh"),("run","35_17.bvh")):
        data=fetch(CMU+file,OUT/(name+".bvh"),max_size=2_000_000)
        if not data.startswith(b"HIERARCHY") or b"MOTION" not in data: raise ValueError("Invalid capture")
    for name in ("review.html","review.js"):
        shutil.copyfile(ROOT/name,OUT/("index.html" if name=="review.html" else name))
    subprocess.run(["npm","install","--prefix",str(work),"--no-audit","--no-fund","--ignore-scripts","three@0.170.0","playwright-core@1.49.0","@sparticuz/chromium@131.0.1"],check=True,timeout=150)
    three=work/"node_modules/three"
    shutil.copytree(three/"build",OUT/"vendor/three/build",dirs_exist_ok=True)
    shutil.copytree(three/"examples/jsm",OUT/"vendor/three/examples/jsm",dirs_exist_ok=True)
    shutil.copyfile(ROOT/"ASSET_CREDITS.md",OUT/"CREDITS.txt")
    class Quiet(SimpleHTTPRequestHandler):
        def log_message(self,*a): pass
    server=ThreadingHTTPServer(("127.0.0.1",0),functools.partial(Quiet,directory=str(OUT)))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        # Test the actual candidate in WebGL, not only the presence of a file.
        test=work/"test.cjs"
        test.write_text("""const {chromium:p}=require('playwright-core');const chromium=require('@sparticuz/chromium');
(async()=>{const b=await p.launch({executablePath:await chromium.executablePath(),headless:true,args:chromium.args});try{const page=await b.newPage({viewport:{width:720,height:900}});page.on('pageerror',e=>console.log('SCAN_PAGE_ERROR',String(e)));await page.goto(process.argv[2]);await page.waitForFunction(()=>window.reviewReady===true,{},{timeout:45000});const face=await page.evaluate(()=>window.reviewFaceProbe());if(face.eyes!==2||face.lidVertices<80||face.maxBlink<.6||face.maxGaze<.015)throw Error('Face deformation probe failed '+JSON.stringify(face));console.log('ECHO_FACE_PROBE_OK',JSON.stringify(face));const motion=await page.evaluate(()=>window.reviewMotionProbe());if(motion.length!==32||motion.some(m=>m.hands!==2||m.fingers<24||!Number.isFinite(m.leanDeg)||!Number.isFinite(m.maxWristDeg)||m.feet!==2||!Number.isFinite(m.maxToeLiftDeg)||m.maxToeLiftDeg>(m.mode==='run'?6:9)||m.minToePitchDeg< -37||!Number.isFinite(m.soleClearance)||Math.abs(m.soleClearance-.003)>.003))throw Error('Motion correction probe failed '+JSON.stringify(motion));console.log('ECHO_FEET_PROBE_OK',JSON.stringify({samples:motion.length,maxWalk:Math.max(...motion.filter(m=>m.mode==='walk').map(m=>m.maxToeLiftDeg)),maxRun:Math.max(...motion.filter(m=>m.mode==='run').map(m=>m.maxToeLiftDeg)),maxSoleError:Math.max(...motion.map(m=>Math.abs(m.soleClearance-.003)))}));console.log('ECHO_SCAN_REVIEW_OK',JSON.stringify(await page.evaluate(()=>window.reviewStats)));await page.screenshot({path:process.argv[3]});}finally{await b.close()}})().catch(e=>{console.error(e);process.exit(1)});""")
        subprocess.run(["node",str(test),f"http://127.0.0.1:{server.server_port}/",str(OUT/"preview.png")],check=True,timeout=100)
    finally:
        server.shutdown();server.server_close()
    print("ECHO_SCAN_PACK_OK",len(glb),"bytes",len(doc["skins"][0]["joints"]),"bones",flush=True)
