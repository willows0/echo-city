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
 if(name==='stand'){standing.reset().play();mixer.setTime(.02);standing.paused=true;const b=bounds();offset.position.y-=b.min.y;status.textContent='Scansione · posa originale';}
 else {current=captures[name];start=performance.now();status.textContent=(name==='walk'?'Camminata':'Corsa')+' · motion capture, retarget sperimentale';}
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
 const frames=[];for(let t=.035;t<clip.duration-.025;t+=1/60)frames.push(sample(t));
 const peaks=[];for(let i=3;i<frames.length-3;i++){const v=frames[i].delta;if(v>0&&[1,2,3].every(k=>v>=frames[i-k].delta&&v>frames[i+k].delta)&&(!peaks.length||i-peaks[peaks.length-1]>19))peaks.push(i);}
 let best=null;for(let i=0;i<peaks.length-1;i++){const a=peaks[i],b=peaks[i+1],dur=frames[b].t-frames[a].t;if(dur<.45||dur>1.8||!frames.slice(a,b).some(f=>f.delta<0))continue;const score=Math.abs(dur-(name==='run'?.74:1.05));if(!best||score<best.score)best={a,b,dur,score};}
 if(!best)throw Error('No complete '+name+' cycle');
 return {frames:frames.slice(best.a,best.b+1),duration:best.dur};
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
 // Contact approximation in the isolated preview. No claim of production foot locking.
 const footY=Math.min(pos(bones.LeftToeBase).y,pos(bones.RightToeBase).y);
 offset.position.y=floorY-footY;wrapper.updateMatrixWorld(true);
}
function view(face=false){controls.target.set(0,face?height*.89:height*.50,0);camera.position.set(face?.38:2.4,face?height*.91:height*.76,face?.85:3.2);controls.update();}
async function init(){
 const gltf=await new GLTFLoader().loadAsync('./candidate.glb');model=gltf.scene;offset.add(model);
 model.traverse(o=>{if(o.isBone){const name=o.name.replace(/^mixamorig_?/,'');bones[name]=o;rest.set(o,{p:o.position.clone(),q:o.quaternion.clone(),s:o.scale.clone()});}if(o.isMesh){o.castShadow=true;o.receiveShadow=true;}});
 if(!bones.Hips||!bones.LeftFoot||!bones.RightFoot||rest.size<45)throw Error('scan rig incomplete');
 mixer=new THREE.AnimationMixer(model);const clip=gltf.animations.find(x=>x.name==='Standing');if(!clip)throw Error('standing pose missing');
 standing=mixer.clipAction(clip);standing.setLoop(THREE.LoopOnce,1);standing.clampWhenFinished=true;setMode('stand');const box=bounds();height=box.max.y-box.min.y;
 if(!Number.isFinite(height)||height<1.0||height>2.5)throw Error('unexpected scan height '+height);
 floorY=Math.min(pos(bones.LeftToeBase).y,pos(bones.RightToeBase).y);
 // Face camera according to actual hip and shoulder orientation.
 const side=pos(bones.LeftUpLeg).sub(pos(bones.RightUpLeg));side.y=0;side.normalize();const forward=side.clone().cross(V(0,1,0)).normalize();wrapper.rotation.y=-Math.atan2(forward.x,forward.z);
 view();renderer.render(scene,camera);
 window.reviewStats={bones:rest.size,height,standing:true,motions:[]};
 for(const name of ['walk','run']){try{captures[name]=await capture('./'+name+'.bvh',name);document.getElementById(name).disabled=false;window.reviewStats.motions.push({name,duration:captures[name].duration});}catch(e){console.warn(name,String(e));}}
 window.reviewReady=true;
}
for(const name of ['stand','walk','run'])document.getElementById(name).onclick=()=>setMode(name);
document.getElementById('face').onclick=()=>view(true);document.getElementById('reset').onclick=()=>{setMode('stand');view();};
renderer.setAnimationLoop(()=>{if(mode!=='stand'&&current)retarget(((performance.now()-start)/1000/current.duration)%1);controls.update();renderer.render(scene,camera);});
init().catch(e=>{status.textContent='Anteprima non disponibile: '+e.message;console.error(e);});
