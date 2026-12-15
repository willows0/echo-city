import * as THREE from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {BVHLoader} from 'three/addons/loaders/BVHLoader.js';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';
const stage=document.getElementById('stage'),status=document.getElementById('status');
const V=(...x)=>new THREE.Vector3(...x),Q=()=>new THREE.Quaternion();
const scene=new THREE.Scene();scene.background=new THREE.Color(0x323840);
const camera=new THREE.PerspectiveCamera(36,1,.01,100);
const renderer=new THREE.WebGLRenderer({antialias:true});renderer.setPixelRatio(Math.min(2,devicePixelRatio));renderer.outputColorSpace=THREE.SRGBColorSpace;renderer.toneMapping=THREE.ACESFilmicToneMapping;renderer.toneMappingExposure=1.05;renderer.shadowMap.enabled=true;renderer.shadowMap.type=THREE.PCFSoftShadowMap;stage.append(renderer.domElement);
const controls=new OrbitControls(camera,renderer.domElement);controls.enableDamping=true;controls.minDistance=.36;controls.maxDistance=7;
scene.add(new THREE.HemisphereLight(0xe4ecf7,0x776451,1.5));
const light=new THREE.DirectionalLight(0xfff0de,2.1);light.position.set(3,5,4);light.castShadow=true;light.shadow.mapSize.set(1024,1024);light.shadow.camera.left=-3;light.shadow.camera.right=3;light.shadow.camera.top=3;light.shadow.camera.bottom=-3;light.shadow.bias=-.0002;scene.add(light);
const rim=new THREE.DirectionalLight(0xc3d7ff,.85);rim.position.set(-3,2,-3);scene.add(rim);
const floor=new THREE.Mesh(new THREE.CircleGeometry(5,64),new THREE.MeshStandardMaterial({color:0x454a52,roughness:.96}));floor.rotation.x=-Math.PI/2;floor.receiveShadow=true;scene.add(floor);
function resize(){const w=stage.clientWidth,h=stage.clientHeight;renderer.setSize(w,h,false);camera.aspect=w/Math.max(1,h);camera.updateProjectionMatrix();}
new ResizeObserver(resize).observe(stage);resize();
const wrapper=new THREE.Group(), offset=new THREE.Group();wrapper.add(offset);scene.add(wrapper);
const keys={hips:'Hips',spine:'Spine',chest:'Spine1',upperChest:'Spine2',neck:'Neck',head:'Head'};
for(const side of ['Left','Right'])for(const n of ['Shoulder','Arm','ForeArm','Hand','UpLeg','Leg','Foot','ToeBase'])keys[side+n]=side+n;
const pair=[['Spine','Spine1','LowerBack','Spine'],['Spine1','Spine2','Spine','Spine1'],['Spine2','Neck','Spine1','Neck1'],['Neck','Head','Neck1','Head']];
for(const s of ['Left','Right'])for(const [a,b] of [['Shoulder','Arm'],['Arm','ForeArm'],['ForeArm','Hand'],['UpLeg','Leg'],['Leg','Foot'],['Foot','ToeBase']])pair.push([s+a,s+b,s+a,s+b]);
let model, bones={}, rest=new Map(), mixer, standing, mode='stand', current=null, start=0, floorY=0, height=1.78;
const pos=b=>b.getWorldPosition(V());
function bounds(){wrapper.updateMatrixWorld(true);const box=new THREE.Box3();model.traverse(o=>{if(o.isSkinnedMesh){o.computeBoundingBox();box.union(o.boundingBox.clone().applyMatrix4(o.matrixWorld));}else if(o.isMesh){o.geometry.computeBoundingBox();box.union(o.geometry.boundingBox.clone().applyMatrix4(o.matrixWorld));}});return box;}
function restore(){for(const [b,r] of rest){b.position.copy(r.p);b.quaternion.copy(r.q);b.scale.copy(r.s);}wrapper.updateMatrixWorld(true);}
function selectUI(name){for(const x of ['stand','walk','run'])document.getElementById(x).classList.toggle('selected',x===name);}
function setMode(name){if(!model)return;mixer.stopAllAction();restore();offset.position.y=0;mode=name;selectUI(name);
 if(name==='stand'){standing.reset().play();mixer.setTime(.02);standing.paused=true;rememberStandFace();rememberFeet();const b=bounds();offset.position.y-=b.min.y;status.textContent='Scansione · sguardo naturale';}
 else {current=captures[name];start=performance.now();status.textContent=(name==='walk'?'Camminata':'Corsa')+' · motion capture, retarget sperimentale';}
}

// Local eye/lid animation for this pinned scan. Eye spheres have their own
// skin weights; lid deformation is restricted to head-weighted eyelid vertices.
// This adaptation has no source facial morphs, so do not edit the whole face.
const faceLife={lids:[],eyes:[],headBase:null,headWorldBase:null,eyeBase:new Map(),start:performance.now(),
  nextBlink:2.6,blinkStart:-1,blinkCount:0,nextLook:0,gaze:V(),target:V(),last:0,stats:null};
const smooth=(a,b,v)=>{const u=THREE.MathUtils.clamp((v-a)/(b-a),0,1);return u*u*(3-2*u);};
function prepareFace(){
  const stats={eyes:0,eyeVertices:0,lidVertices:0,blinkCount:0,maxBlink:0,maxGaze:0};
  for(const name of ['LeftEye','RightEye'])if(bones[name])faceLife.eyes.push(bones[name]);
  stats.eyes=faceLife.eyes.length;
  model.traverse(o=>{
    if(!o.isSkinnedMesh||!/Skin/i.test(o.name))return;
    const g=o.geometry, p=g.getAttribute('position'),si=g.getAttribute('skinIndex'),sw=g.getAttribute('skinWeight');
    if(!p||!si||!sw)return;
    const ids=o.skeleton.bones.map(b=>b.name.replace(/^mixamorig_?/,''));
    const head=ids.indexOf('Head');
    if(head<0)return;
    const centers=[];
    for(const eye of ['RightEye','LeftEye']){
      const id=ids.indexOf(eye),mn=V(Infinity,Infinity,Infinity),mx=V(-Infinity,-Infinity,-Infinity);let n=0;
      for(let i=0;i<p.count;i++){
        const w=[sw.getX(i),sw.getY(i),sw.getZ(i),sw.getW(i)],j=[si.getX(i),si.getY(i),si.getZ(i),si.getW(i)];
        if(!j.some((v,k)=>v===id&&w[k]>.8))continue;
        const v=V().fromBufferAttribute(p,i);mn.min(v);mx.max(v);n++;
      }
      if(n>50){centers.push(mn.add(mx).multiplyScalar(.5));stats.eyeVertices+=n;}
    }
    const original=p.array.slice(), entries=[];
    for(let i=0;i<p.count;i++){
      const w=[sw.getX(i),sw.getY(i),sw.getZ(i),sw.getW(i)],j=[si.getX(i),si.getY(i),si.getZ(i),si.getW(i)];
      if(!j.some((v,k)=>v===head&&w[k]>.8))continue;
      const x=p.getX(i),y=p.getY(i),z=p.getZ(i);
      for(const c of centers){
        const dx=x-c.x,dy=y-c.y,dz=z-c.z;
        // Front-facing lids only, with feathered lateral boundaries.
        const lateral=1-smooth(.008,.017,Math.abs(dx)),front=smooth(.008,.018,dz);
        if(lateral*front<.015)continue;
        const upper=smooth(-.001,.0015,dy)*(1-smooth(.0055,.014,dy))*lateral*front;
        const lower=(1-smooth(-.004,-.001,dy))*smooth(-.015,-.007,dy)*lateral*front;
        if(upper+lower<.01)continue;
        entries.push({i,upper,lower});break;
      }
    }
    if(entries.length){p.setUsage(THREE.DynamicDrawUsage);faceLife.lids.push({p,original,entries});stats.lidVertices+=entries.length;}
  });
  if(stats.eyes!==2||stats.eyeVertices<200||stats.lidVertices<80)throw Error('Local facial rig unavailable '+JSON.stringify(stats));
  faceLife.stats=stats;
}
function rememberStandFace(){
  if(!bones.Head)return;
  faceLife.headBase=bones.Head.quaternion.clone();
  wrapper.updateMatrixWorld(true);
  faceLife.headWorldBase=wrapper.getWorldQuaternion(Q()).invert().multiply(bones.Head.getWorldQuaternion(Q()));
  for(const eye of faceLife.eyes)faceLife.eyeBase.set(eye,eye.quaternion.clone());
}
function updateFace(now,probe=false){
  if(!faceLife.stats)return;
  const t=(now-faceLife.start)/1000,dt=Math.min(.05,Math.max(0,t-faceLife.last));faceLife.last=t;
  if(probe){faceLife.target.set(.035,-.035,0);faceLife.gaze.copy(faceLife.target);}
  if(!probe&&t>=faceLife.nextLook){
    // Shared fixation target, not independent wandering eyes.
    faceLife.target.set((Math.random()-.5)*.11,-.035+(Math.random()-.5)*.05,0);
    faceLife.nextLook=t+1.6+Math.random()*2.2;
  }
  faceLife.gaze.lerp(faceLife.target,1-Math.exp(-13*dt));
  if(!probe&&faceLife.blinkStart<0&&t>=faceLife.nextBlink){faceLife.blinkStart=t;faceLife.blinkCount++;}
  let blink=0;
  if(faceLife.blinkStart>=0){
    const u=(t-faceLife.blinkStart)/.19;
    if(u>=1){faceLife.blinkStart=-1;faceLife.nextBlink=t+2.7+Math.random()*2.4;}
    else blink=smooth(0,1,u<.36?u/.36:(1-u)/.64);
  }
  if(probe)blink=.92;
  // Soften the open expression by ~1.4 mm, then add a short local blink.
  for(const lid of faceLife.lids){
    for(const {i,upper,lower} of lid.entries){
      const o=i*3;
      lid.p.array[o+1]=lid.original[o+1]-(.0014+.0070*blink)*upper+(.00035+.0024*blink)*lower;
      lid.p.array[o+2]=lid.original[o+2]+.0012*blink*(upper+lower);
    }
    lid.p.needsUpdate=true;
  }
  if(mode==='stand'&&faceLife.headBase){
    bones.Head.quaternion.copy(faceLife.headBase).multiply(Q().setFromEuler(new THREE.Euler(.012*Math.sin(t*1.1),.027*Math.sin(t*.6),.012*Math.sin(t*.85))));
  }
  if(mode!=='stand'&&faceLife.headWorldBase){
    // Use the approved neutral head orientation as reference rather than
    // inheriting the BVH neck's upward-looking rest offset.
    wrapper.updateMatrixWorld(true);
    const parent=bones.Head.parent.getWorldQuaternion(Q());
    const desired=wrapper.getWorldQuaternion(Q()).multiply(faceLife.headWorldBase);
    desired.premultiply(Q().setFromAxisAngle(V(1,0,0),.035+.018*Math.sin(t*(mode==='run'?8:4))));
    bones.Head.quaternion.slerp(parent.invert().multiply(desired),.87);
  }
  for(const eye of faceLife.eyes){
    const base=mode==='stand'?faceLife.eyeBase.get(eye):rest.get(eye)?.q;
    if(!base)continue;
    eye.quaternion.copy(base).multiply(Q().setFromEuler(new THREE.Euler(-faceLife.gaze.y,faceLife.gaze.x,0)));
  }
  faceLife.stats.blinkCount=faceLife.blinkCount;
  faceLife.stats.maxBlink=Math.max(faceLife.stats.maxBlink,blink);
  faceLife.stats.maxGaze=Math.max(faceLife.stats.maxGaze,faceLife.gaze.length());
}

const captures={};
async function capture(file,name){const response=await fetch(file);if(!response.ok)throw Error('capture unavailable');const {skeleton,clip}=new BVHLoader().parse(await response.text());
 const b=new Map(skeleton.bones.map(b=>[b.name,b]));const root=skeleton.bones[0];
 const tracks=clip.tracks.map(t=>{const m=t.name.match(/(?:\[([^\]]+)\]|^([^\.]+))\.(position|quaternion)$/);if(!m||!b.has(m[1]||m[2]))throw Error('BVH mapping');return {b:b.get(m[1]||m[2]),field:m[3],v:t.createInterpolant()};});
 const p=n=>pos(b.get(n));
 const sample=t=>{for(const r of tracks)r.b[r.field].fromArray(r.v.evaluate(t));root.updateMatrixWorld(true);
 const lh=p('LeftUpLeg'),rh=p('RightUpLeg'),side=lh.clone().sub(rh);side.y=0;side.normalize();const forward=side.clone().cross(V(0,1,0)).normalize();
 const dir=(x,y)=>{const d=p(y).sub(p(x)).normalize();return V(d.dot(side),d.y,d.dot(forward));};
 const dirs={};for(const [a,c,x,y] of pair){if(b.has(x)&&b.has(y)&&x!==y)dirs[a]=dir(x,y);}
 const delta=p('LeftFoot').sub(p('RightFoot')).dot(forward);
 return {dirs,delta,t};
 };
 const neutral=sample(0).dirs;
 const frames=[];for(let t=.035;t<clip.duration-.025;t+=1/60)frames.push(sample(t));
 const peaks=[];for(let i=3;i<frames.length-3;i++){const v=frames[i].delta;if(v>0&&[1,2,3].every(k=>v>=frames[i-k].delta&&v>frames[i+k].delta)&&(!peaks.length||i-peaks[peaks.length-1]>19))peaks.push(i);}
 let best=null;for(let i=0;i<peaks.length-1;i++){const a=peaks[i],b=peaks[i+1],dur=frames[b].t-frames[a].t;if(dur<.45||dur>1.8||!frames.slice(a,b).some(f=>f.delta<0))continue;const score=Math.abs(dur-(name==='run'?.74:1.05));if(!best||score<best.score)best={a,b,dur,score};}
 if(!best)throw Error('No complete '+name+' cycle');
 return {frames:frames.slice(best.a,best.b+1),duration:best.dur,neutral};
}
// Anatomical wrist and finger adjustments on the scan's actual Mixamo skeleton.
const motionStats={hands:0,fingers:0,leanDeg:0,maxWristDeg:0};
function rotateWorld(b,delta){
 const world=b.getWorldQuaternion(Q());
 b.quaternion.copy(b.parent.getWorldQuaternion(Q()).invert().multiply(delta).multiply(world)).normalize();
 b.updateMatrixWorld(true);
}
function handFrame(s){
 const hand=bones[s+'Hand'],index=bones[s+'HandIndex1'],pinky=bones[s+'HandPinky1'],middle=bones[s+'HandMiddle1'];
 if(!hand||!index||!pinky||!middle)return null;
 const along=pos(middle).sub(pos(hand)).normalize();
 const across=pos(index).sub(pos(pinky)).normalize();
 const palm=along.clone().cross(across).normalize().multiplyScalar(s==='Left'?1:-1);
 return {hand,along,palm};
}
function relaxHands(side){
 motionStats.hands=0;motionStats.fingers=0;motionStats.maxWristDeg=0;
 for(const s of ['Left','Right']){
  let frame=handFrame(s);if(!frame)continue;
  const inward=side.clone().multiplyScalar(s==='Left'?-1:1);
  const desired=inward.addScaledVector(frame.along,-inward.dot(frame.along));
  if(desired.lengthSq()>.04){
   desired.normalize();
   const angle=Math.atan2(frame.along.dot(frame.palm.clone().cross(desired)),frame.palm.dot(desired));
   const turn=THREE.MathUtils.clamp(angle,-1.35,1.35)*.85;
   rotateWorld(frame.hand,Q().setFromAxisAngle(frame.along,turn));
   motionStats.maxWristDeg=Math.max(motionStats.maxWristDeg,Math.abs(THREE.MathUtils.radToDeg(turn)));
  }
  frame=handFrame(s);motionStats.hands++;
  const angles=mode==='run'?[24,34,14]:[9,15,7];
  for(const name of ['Index','Middle','Ring','Pinky']){
   for(let j=1;j<=3;j++){
    const bone=bones[s+'Hand'+name+j],child=bones[s+'Hand'+name+(j+1)];
    if(!bone||!child)continue;
    const dir=pos(child).sub(pos(bone)).normalize();
    const axis=dir.clone().cross(frame.palm);
    if(axis.lengthSq()<.0001)continue;
    const scale=name==='Index'?.85:name==='Pinky'?1.1:1;
    rotateWorld(bone,Q().setFromAxisAngle(axis.normalize(),THREE.MathUtils.degToRad(angles[j-1]*scale)));
    motionStats.fingers++;
   }
  }
 }
}
function correctTorso(side,forward){
 const lower=bones.Spine,neck=bones.Neck;
 if(!lower||!neck)return;
 const direction=pos(neck).sub(pos(lower)).normalize();
 const angle=Math.atan2(direction.dot(forward),direction.y);
 const target=THREE.MathUtils.degToRad(mode==='run'?8:2.5);
 const delta=THREE.MathUtils.clamp(target-angle,-.28,.28);
 rotateWorld(lower,Q().setFromAxisAngle(side,delta));
 const actual=pos(neck).sub(pos(lower)).normalize();
 motionStats.leanDeg=THREE.MathUtils.radToDeg(Math.atan2(actual.dot(forward),actual.y));
}

// Calibrate the actual shoe orientation in the original standing pose.
// Preserve shoe pitch relative to that pose, not the differently shaped BVH foot.
const feet=new Map(),soleSamples=[];
function rememberFeet(){
 wrapper.updateMatrixWorld(true);
 const inv=wrapper.getWorldQuaternion(Q()).invert();
 for(const s of ['Left','Right']){
  const foot=bones[s+'Foot'],toe=bones[s+'ToeBase'];
  if(!foot||!toe)continue;
  const dir=pos(toe).sub(pos(foot)).normalize().applyQuaternion(inv);
  feet.set(s,{q:inv.clone().multiply(foot.getWorldQuaternion(Q())),toe:toe.quaternion.clone(),dir});
 }
}
function prepareSoles(){
 // The lowest shoe vertices of the pinned photographic mesh are genuine
 // sole geometry. Sample both shoes without processing the entire skin each frame.
 const choices={Left:[],Right:[]};
 model.traverse(o=>{
  if(!o.isSkinnedMesh||!/Clothes/i.test(o.name))return;
  const p=o.geometry.getAttribute('position'),si=o.geometry.getAttribute('skinIndex'),sw=o.geometry.getAttribute('skinWeight');
  if(!p||!si||!sw)return;
  const names=o.skeleton.bones.map(b=>b.name.replace(/^mixamorig_?/,''));
  for(let i=0;i<p.count;i++){
   if(p.getY(i)>.055)continue;
   const ids=[si.getX(i),si.getY(i),si.getZ(i),si.getW(i)],w=[sw.getX(i),sw.getY(i),sw.getZ(i),sw.getW(i)];
   for(const s of ['Left','Right']){
    const weight=ids.reduce((sum,id,k)=>sum+((names[id]===s+'Foot'||names[id]===s+'ToeBase')?w[k]:0),0);
    if(weight>.5)choices[s].push({mesh:o,i,y:p.getY(i),z:p.getZ(i),x:p.getX(i)});
   }
  }
 });
 for(const s of ['Left','Right']){
  const candidates=choices[s].sort((a,b)=>a.y-b.y);
  if(candidates.length<12)throw Error('Missing shoe sole geometry '+s+' '+candidates.length);
  const seen=new Set(), unique=candidates.filter(v=>{const key=[v.x,v.y,v.z].map(x=>Math.round(x*10000)).join(',');if(seen.has(key))return false;seen.add(key);return true;});
  // Retain lowest and extremal front/back points, then evenly sample the rest.
  const sorted=unique.slice().sort((a,b)=>a.z-b.z);
  const sample=[...unique.slice(0,32),...sorted.slice(0,12),...sorted.slice(-12)];
  const step=Math.max(1,Math.ceil(unique.length/100));
  for(let i=0;i<unique.length;i+=step)sample.push(unique[i]);
  soleSamples.push(...sample.map(v=>({...v,side:s})));
 }
}
function lowestSole(){
 let low=Infinity;const p=V();
 for(const s of soleSamples){s.mesh.getVertexPosition(s.i,p);p.applyMatrix4(s.mesh.matrixWorld);low=Math.min(low,p.y);}
 return low;
}
function correctFeet(f,i,u,phase,side,forward){
 motionStats.feet=0;motionStats.maxToeLiftDeg=-90;motionStats.minToePitchDeg=90;
 const wq=wrapper.getWorldQuaternion(Q());
 for(const s of ['Left','Right']){
  const foot=bones[s+'Foot'],toe=bones[s+'ToeBase'],ref=feet.get(s),key=s+'Foot';
  if(!foot||!toe||!ref||!current.neutral[key]||!f[i].dirs[key]||!f[i+1].dirs[key])continue;
  const raw=f[i].dirs[key].clone().lerp(f[i+1].dirs[key],u);
  if(phase>.88)raw.lerp(f[0].dirs[key],(phase-.88)/.12);
  const src0=current.neutral[key];
  const pitch=THREE.MathUtils.radToDeg(Math.atan2(raw.y,raw.z)-Math.atan2(src0.y,src0.z));
  const relative=THREE.MathUtils.clamp(pitch*.8,mode==='run'?-35:-28,mode==='run'?5:8);
  const neutralQ=wq.clone().multiply(ref.q);
  // Positive dorsiflexion points toes up; use the opposite rotation about
  // the lateral axis. Keep the standing foot's natural toe-out and sole roll.
  const desired=Q().setFromAxisAngle(side,-THREE.MathUtils.degToRad(relative)).multiply(neutralQ);
  foot.quaternion.copy(foot.parent.getWorldQuaternion(Q()).invert().multiply(desired)).normalize();
  toe.quaternion.copy(ref.toe);
  foot.updateMatrixWorld(true);
  const baseline=ref.dir.clone().applyQuaternion(wq);
  const actual=pos(toe).sub(pos(foot)).normalize();
  const measured=THREE.MathUtils.radToDeg(Math.atan2(actual.y,actual.dot(forward))-Math.atan2(baseline.y,baseline.dot(forward)));
  motionStats.feet++;
  motionStats.maxToeLiftDeg=Math.max(motionStats.maxToeLiftDeg,measured);
  motionStats.minToePitchDeg=Math.min(motionStats.minToePitchDeg,measured);
 }
}

function retarget(phase){
 restore();offset.position.y=0;wrapper.updateMatrixWorld(true);
 const f=current.frames,t=phase*(f.length-1),i=Math.min(f.length-2,Math.floor(t)),u=t-i;
 const side=pos(bones.LeftUpLeg).sub(pos(bones.RightUpLeg));side.y=0;side.normalize();const forward=side.clone().cross(V(0,1,0)).normalize();
 for(const [a,c] of pair){const bone=bones[a],child=bones[c],d0=f[i].dirs[a],d1=f[i+1].dirs[a];if(!bone||!child||!d0||!d1)continue;
   const d=d0.clone().lerp(d1,u);if(phase>.88)d.lerp(f[0].dirs[a],(phase-.88)/.12);d.normalize();
   const desired=side.clone().multiplyScalar(d.x).add(V(0,d.y,0)).addScaledVector(forward,d.z).normalize();
   const now=pos(child).sub(pos(bone)).normalize();if(now.lengthSq()<.5)continue;
   const delta=Q().setFromUnitVectors(now,desired),world=bone.getWorldQuaternion(Q());const parent=bone.parent.getWorldQuaternion(Q()).invert();
   bone.quaternion.copy(parent.multiply(delta.multiply(world)));bone.updateMatrixWorld(true);
 }
 correctTorso(side,forward);
 relaxHands(side);
 correctFeet(f,i,u,phase,side,forward);
 // Ground the sampled shoe sole, not the elevated toe bone. Preview is in-place.
 wrapper.updateMatrixWorld(true);
 const footY=lowestSole();
 offset.position.y=.003-footY;wrapper.updateMatrixWorld(true);
 motionStats.soleClearance=lowestSole();
}
function view(face=false){controls.target.set(0,face?height*.89:height*.50,0);camera.position.set(face?.38:2.4,face?height*.91:height*.76,face?.85:3.2);controls.update();}
async function init(){
 const gltf=await new GLTFLoader().loadAsync('./candidate.glb');model=gltf.scene;offset.add(model);
 model.traverse(o=>{if(o.isBone){const name=o.name.replace(/^mixamorig_?/,'');bones[name]=o;rest.set(o,{p:o.position.clone(),q:o.quaternion.clone(),s:o.scale.clone()});}if(o.isMesh){o.castShadow=true;o.receiveShadow=true;}});
 if(!bones.Hips||!bones.LeftFoot||!bones.RightFoot||rest.size<45)throw Error('scan rig incomplete');
 mixer=new THREE.AnimationMixer(model);const clip=gltf.animations.find(x=>x.name==='Standing');if(!clip)throw Error('standing pose missing');
 prepareFace();prepareSoles();standing=mixer.clipAction(clip);standing.setLoop(THREE.LoopOnce,1);standing.clampWhenFinished=true;setMode('stand');const box=bounds();height=box.max.y-box.min.y;
 if(!Number.isFinite(height)||height<1.0||height>2.5)throw Error('unexpected scan height '+height);
 floorY=Math.min(pos(bones.LeftToeBase).y,pos(bones.RightToeBase).y);
 // Face camera according to actual hip and shoulder orientation.
 const side=pos(bones.LeftUpLeg).sub(pos(bones.RightUpLeg));side.y=0;side.normalize();const forward=side.clone().cross(V(0,1,0)).normalize();wrapper.rotation.y=-Math.atan2(forward.x,forward.z);
 view();renderer.render(scene,camera);
 window.reviewStats={bones:rest.size,height,standing:true,motions:[],face:faceLife.stats,soleSamples:soleSamples.length};
 for(const name of ['walk','run']){try{captures[name]=await capture('./'+name+'.bvh',name);document.getElementById(name).disabled=false;window.reviewStats.motions.push({name,duration:captures[name].duration});}catch(e){console.warn(name,String(e));}}
 window.reviewMotionProbe=()=>{const result=[];for(const name of ['walk','run']){if(!captures[name])continue;setMode(name);for(const phase of Array.from({length:16},(_,i)=>i/16)){retarget(phase);result.push({mode:name,...motionStats});}}setMode('stand');return result;};
 window.reviewReady=true;
 // Deterministic deformation probe: exercise the same updater used at runtime,
 // without depending on random fixations or software-renderer frame timing.
 window.reviewFaceProbe=()=>{updateFace(performance.now(),true);const result={...faceLife.stats};faceLife.stats.maxBlink=0;faceLife.stats.maxGaze=0;return result;};
}
for(const name of ['stand','walk','run'])document.getElementById(name).onclick=()=>setMode(name);
document.getElementById('face').onclick=()=>view(true);document.getElementById('reset').onclick=()=>{setMode('stand');view();};
renderer.setAnimationLoop(()=>{if(mode!=='stand'&&current)retarget(((performance.now()-start)/1000/current.duration)%1);updateFace(performance.now());controls.update();renderer.render(scene,camera);});
init().catch(e=>{status.textContent='Anteprima non disponibile: '+e.message;console.error(e);});
