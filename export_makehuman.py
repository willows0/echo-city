"""Export a fully dressed MakeHuman/MPFB character with CharacterCreator's free exporter.
No Fal, no paid API or account. Source is pinned. Keep existing game asset if export fails.
"""
import json, os, shutil, struct, subprocess, tempfile, threading, functools, urllib.request
from pathlib import Path
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler

ROOT=Path(__file__).resolve().parent
DEST=ROOT/"assets/urban/hero_makehuman.glb"
PIN="e41b9b4368fe923ea2d83e4e635b898ce233d815"
DEST.parent.mkdir(parents=True,exist_ok=True)

def validate(path):
    data=path.read_bytes()
    if len(data)<24 or len(data)>30_000_000 or data[:4]!=b"glTF":
        raise ValueError("invalid or oversized GLB")
    v,total,n,kind=struct.unpack_from("<4I",data,4)
    if v!=2 or total!=len(data) or kind!=0x4E4F534A:
        raise ValueError("invalid GLB header")
    doc=json.loads(data[20:20+n])
    names={a.get("name","").lower() for a in doc.get("animations",[])}
    if not {"idle","walk","run"}.issubset(names) or not doc.get("skins"):
        raise ValueError("missing rig/locomotion: "+str(names))
    cc=doc.get("extras",{}).get("characterCreator",{})
    settings=cc.get("settings",{})
    if settings.get("sex")!="male" or not {"hoodie","jeans","shoes"}.issubset(set(settings.get("outfit",[]))):
        raise ValueError("incorrect exported character/outfit")
    meshes=" ".join(x.get("name","") for x in doc.get("meshes",[])).lower()
    if not all(x in meshes for x in ("hoodie","jeans","shoes")):
        raise ValueError("clothing meshes not found")
    if len(doc.get("images",[]))<3:
        raise ValueError("missing surface textures")
    detail=doc.get("extras",{}).get("echoDetail",{})
    if detail.get("cordPixels",0)<40 or detail.get("normalMaps",0)<1 or detail.get("hoodGeometryVertices",0)<10:
        raise ValueError("missing hoodie detail texture")
    print("MAKEHUMAN_DETAIL_OK",detail,flush=True)
    # Use the authored in-place velocity, not a guessed stride distance.
    speeds={}
    for a in doc.get("animations",[]):
        name=a.get("name","").lower()
        if name in ("walk","run"):
            speed=float(a.get("extras",{}).get("rootMotion",{}).get("speed",0))
            if not 0.3<=speed<=8.0:
                raise ValueError("invalid rootMotion speed "+name+": "+str(speed))
            speeds[name]=speed
    if set(speeds)!={"walk","run"} or speeds["run"]<=speeds["walk"]:
        raise ValueError("missing locomotion metadata")
    (ROOT/"scripts/hero_motion_data.gd").write_text("extends RefCounted\nconst WALK_SPEED:float="+str(speeds["walk"])+"\nconst RUN_SPEED:float="+str(speeds["run"])+"\n")
    print("MAKEHUMAN_MOTION_SPEEDS",speeds,flush=True)
    print("MAKEHUMAN_EXPORT_OK",len(data),"clips",sorted(names),"outfit",settings["outfit"],"images",len(doc.get("images",[])),flush=True)

class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self,*args): pass

try:
    if DEST.exists():
        validate(DEST)
    else:
        with tempfile.TemporaryDirectory(prefix="echo-mpfb-") as td:
            work=Path(td)
            src=work/"src"
            subprocess.run(["git","init",str(src)],check=True,timeout=30)
            subprocess.run(["git","-C",str(src),"fetch","--depth=1","https://github.com/kblood/CharacterCreator.git",PIN],check=True,timeout=120)
            subprocess.run(["git","-C",str(src),"checkout","--detach","FETCH_HEAD"],check=True,timeout=60)
            if subprocess.check_output(["git","-C",str(src),"rev-parse","HEAD"],text=True).strip()!=PIN:
                raise ValueError("unexpected source revision")
            site=src/"web"
            # One specific recording, not a bulk crawl.
            url="https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/09a07f54f3bbb58797325f009282d0b2048a2871/data/035/35_17.bvh"
            with urllib.request.urlopen(url,timeout=40) as response:
                capture=response.read(12_000_000)
            if not capture.startswith(b"HIERARCHY") or b"MOTION" not in capture:
                raise ValueError("invalid CMU BVH")
            (site/"echo_run.bvh").write_bytes(capture)
            shutil.copyfile(ROOT/"hero_mocap.js",site/"hero_mocap.js")
            exporter=site/"export/exporter.js"
            export_source=exporter.read_text()
            old_pose="const pose = clip.sample(i * T / n, ctx);"
            if export_source.count(old_pose)!=1:
                raise ValueError("mocap exporter hook mismatch")
            exporter.write_text(export_source.replace(old_pose,"let pose = clip.sample(i * T / n, ctx); if (name === 'run') pose = window.echoMocapPose(pose, rig, i / n);"))
            # Tune the original analytic leg IK before baking the animation.
            clips=site/"animation/clips.js"
            source=clips.read_text()
            def replace_once(old,new):
                global source
                if source.count(old)!=1:
                    raise ValueError("Upstream animation patch did not match: "+old[:70])
                source=source.replace(old,new,1)
            replace_once(
                'function ankleFor(rig, side, toes, pitch) {',
                '''// Echo City: preserve pitch and toe-off while reducing rest-pose toe-out.
function echoFootYaw(rig, side) {
  const H = rig.heads, v = vSub(H[`${side}Toes`], H[`${side}Foot`]);
  const yaw = Math.atan2(v[0], v[2]);
  return clamp(clamp(yaw, -4 * DEG, 4 * DEG) - yaw, -25 * DEG, 25 * DEG);
}
function echoFootRotation(rig, side, pitch) {
  return qMul(ry(echoFootYaw(rig, side)), rx(pitch));
}
function ankleFor(rig, side, toes, pitch) {''')
            replace_once('qRotate(rx(pitch), vSub(H[`${side}Toes`], H[`${side}Foot`]))',
                         'qRotate(echoFootRotation(rig, side, pitch), vSub(H[`${side}Toes`], H[`${side}Foot`]))')
            replace_once('[ft]: rx(pitch), [to]: rx(toePitch)',
                         '[ft]: echoFootRotation(rig, side, pitch), [to]: echoFootRotation(rig, side, toePitch)')
            replace_once('narrow: 0.55, zOffset: -0.09,','narrow: 0.90, zOffset: -0.09,')
            replace_once('narrow: 0.75, ankleSwing: true,','narrow: 0.96, ankleSwing: true,')
            replace_once('const legs = SIDES.map(side => ({\n      side, contact: 1, maxD: maxReach(rig, side, 1),\n      tgt: { toes: rig.heads[`${side}Toes`], pitch: 0, toePitch: 0, contact: 1 },\n    }));',
                         '''const center = (rig.heads.leftToes[0] + rig.heads.rightToes[0]) * 0.5;
    const stance = clamp(rig.hipWidth * 1.10, 0.18, 0.23);
    const legs = SIDES.map(side => {
      const t = rig.heads[`${side}Toes`];
      const x = center + Math.sign(t[0] - center) * stance * 0.5;
      return { side, contact: 1, maxD: maxReach(rig, side, 1),
        tgt: { toes: [x, t[1], t[2]], pitch: 0, toePitch: 0, contact: 1 } };
    });''')
            replace_once('bend: (16 + 2 * breath) * DEG, shrug: 1 * DEG * breath,',
                         'bend: (11 + 2 * breath) * DEG, shrug: 1 * DEG * breath,')
            # Relax hands using measured finger axes, then mirror with the source solver.
            replace_once('    leftHand: rx(wrist),', '    leftHand: rx(wrist),\n    ...echoRelaxedFingers(rig, bend),')
            replace_once('function leftArm(rig,', '''function echoRelaxedFingers(rig, bend) {
  const result = {}, H = rig.heads;
  const across = vSub(H.leftIndexProximal, H.leftLittleProximal);
  const along = vSub(H.leftMiddleProximal, H.leftHand);
  let inward = vNorm(vCross(across, along));
  if (inward[0] > 0) inward = vScale(inward, -1);
  const running = clamp((bend / DEG - 25) / 55, 0, 1);
  for (const finger of ['Index','Middle','Ring','Little']) {
    const scale = finger === 'Little' ? 1.12 : finger === 'Index' ? 0.88 : 1;
    for (const [part, angle] of [['Proximal', 10 + 22*running], ['Intermediate', 15 + 30*running], ['Distal', 8 + 14*running]]) {
      const key = 'left'+finger+part;
      const dir = rig.dir[key] || rig.dir['left'+finger+'Intermediate'];
      if (!dir) continue;
      const axis = vCross(dir, inward);
      if (vLen(axis) > 1e-6) result[key] = qAxisAngle(vNorm(axis), angle*scale*DEG);
    }
  }
  return result;
}
function leftArm(rig,''')
            replace_once('counterYaw: 1.6, armLag: 0.03, armOut: 10 * DEG, shoulder: 4 * DEG,',
                         'counterYaw: 1.20, armLag: 0.055, armOut: 8 * DEG, shoulder: 3 * DEG,')
            replace_once('k1u: 0.3, k1z: -0.08, k1y: 0.42, k2u: 0.6, k2z: 0.55, k2y: 0.34,',
                         'k1u: 0.31, k1z: -0.08, k1y: 0.32, k2u: 0.61, k2z: 0.55, k2y: 0.26,')
            replace_once('yaw: 8 * DEG, roll: 4 * DEG, lean: 9 * DEG,',
                         'yaw: 6 * DEG, roll: 2.5 * DEG, lean: 10 * DEG,')
            replace_once('armSwing: 32 * DEG, armBack: 10 * DEG, armAcross: 6 * DEG, elbow: 82 * DEG, elbowSwing: 18 * DEG',
                         'armSwing: 25 * DEG, armBack: 5 * DEG, armAcross: 3 * DEG, elbow: 76 * DEG, elbowSwing: 12 * DEG')
            print("MAKEHUMAN_RELAXED_RUN_PATCH_OK",flush=True)
            replace_once('const ankle = [A0[0], hermite(yk, u), hermite(zk, u)];',
                         'let ankle = [A0[0], hermite(yk, u), hermite(zk, u)]; if (window.echoCaptureSwing && P.name === "run") ankle = window.echoCaptureSwing(ctx, side, u, B, A0, A1, ankle);')
            clips.write_text(source)
            print("MAKEHUMAN_STANCE_SOURCE_PATCH_OK",flush=True)
            for p in (src/"output").iterdir():
                if p.is_file():
                    dest=site/p.name
                    if not dest.exists(): shutil.copyfile(p,dest)
            for name in ("base_body.glb","clothing_hoodie.glb","clothing_jeans.glb","clothing_shoes.glb","hair_short04.glb"):
                if not (site/name).is_file() or (site/name).stat().st_size<10000:
                    raise ValueError("missing build asset "+name)
            # Pinned open-source build dependencies, used only in this temporary directory.
            subprocess.run(["npm","install","--prefix",str(work),"--no-audit","--no-fund","--ignore-scripts","playwright-core@1.49.0","@sparticuz/chromium@131.0.1","three@0.170.0"],check=True,timeout=180)
            (site/"vendor").mkdir(exist_ok=True)
            (site/"vendor"/"three").symlink_to(work/"node_modules/three",target_is_directory=True)
            index=site/"index.html"
            index.write_text(index.read_text().replace("https://cdn.jsdelivr.net/npm/three@0.170.0/","./vendor/three/"))
            shutil.copyfile(ROOT/"export_makehuman.cjs",work/"export.cjs")
            shutil.copyfile(ROOT/"hero_detail.js",work/"hero_detail.js")
            server=ThreadingHTTPServer(("127.0.0.1",0),functools.partial(QuietHandler,directory=str(site)))
            threading.Thread(target=server.serve_forever,daemon=True).start()
            target=work/"hero.glb"
            try:
                # The isolated renderer receives only a minimal environment, not app credentials.
                safe_env={k:v for k,v in os.environ.items() if k in ("PATH","HOME","TMPDIR","LANG","LC_ALL","LD_LIBRARY_PATH")}
                subprocess.run(["node",str(work/"export.cjs"),f"http://127.0.0.1:{server.server_port}",str(target)],check=True,timeout=180,env=safe_env)
                validate(target)
                shutil.copyfile(target,DEST)
            finally:
                server.shutdown()
                server.server_close()
except Exception as exc:
    DEST.unlink(missing_ok=True)
    print("MAKEHUMAN_EXPORT_FAILED",repr(exc),flush=True)
    raise SystemExit("Required MakeHuman export failed; leave previous deployment live")
