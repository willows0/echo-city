// Build-time hybrid retarget: real CMU upper-body trajectories with existing foot-contact IK.
// Source: CMU 35_17, BVH conversion by Bruce Hahne. No paid tools.
window.echoPrepareRun=async function(){
  const THREE=await import('three');
  const {BVHLoader}=await import('three/addons/loaders/BVHLoader.js');
  const {poseToWorld,worldToPose}=await import('./animation/canonical.js');
  const raw=await fetch('./echo_run.bvh');if(!raw.ok)throw Error('CMU source unavailable');
  const {skeleton,clip}=new BVHLoader().parse(await raw.text());
  const byName=new Map(skeleton.bones.map(b=>[b.name,b]));
  const tracks=clip.tracks.map(t=>{
    const m=t.name.match(/(?:\[([^\]]+)\]|^([^\.]+))\.(position|quaternion)$/);
    if(!m||!byName.has(m[1]||m[2]))throw Error('unexpected BVH track '+t.name);
    return {bone:byName.get(m[1]||m[2]),field:m[3],sample:t.createInterpolant()};
  });
  const root=skeleton.bones[0], V=(x,y,z)=>new THREE.Vector3(x,y,z),Q=a=>new THREE.Quaternion(...a);
  const position=name=>{const b=byName.get(name);if(!b)throw Error('missing CMU bone '+name);return b.getWorldPosition(V());};
  const get=(t)=>{
    for(const tr of tracks){const v=tr.sample.evaluate(t);tr.bone[tr.field].fromArray(v);}
    root.updateMatrixWorld(true);
    const left=position('LeftUpLeg'),right=position('RightUpLeg'),origin=position('Hips');
    const side=left.clone().sub(right);side.y=0;side.normalize();
    const up=V(0,1,0),forward=side.clone().cross(up).normalize();
    const project=v=>[v.dot(side),v.y,v.dot(forward)];
    const dir=(a,b)=>project(position(b).sub(position(a)).normalize());
    return {
      t,leg:position('LeftFoot').sub(position('RightFoot')).dot(forward),
      root:origin.toArray(),
      leftAnkle:project(position('LeftFoot').sub(left)),rightAnkle:project(position('RightFoot').sub(right)),
      legLength:(position('LeftUpLeg').distanceTo(position('LeftLeg'))+position('LeftLeg').distanceTo(position('LeftFoot'))+position('RightUpLeg').distanceTo(position('RightLeg'))+position('RightLeg').distanceTo(position('RightFoot')))/2,
      leftUpperArm:dir('LeftArm','LeftForeArm'),leftLowerArm:dir('LeftForeArm','LeftHand'),
      rightUpperArm:dir('RightArm','RightForeArm'),rightLowerArm:dir('RightForeArm','RightHand'),
      chest:dir('Spine','Neck1')
    };
  };
  if(clip.duration<1.0)throw Error('CMU recording too short');
  const samples=[];for(let t=.06;t<clip.duration-.04;t+=1/60)samples.push(get(t));
  const peaks=[];
  for(let i=3;i<samples.length-3;i++){
    const v=samples[i].leg;
    if(v>0&&[1,2,3].every(k=>v>=samples[i-k].leg&&v>samples[i+k].leg)){
      if(!peaks.length||i-peaks[peaks.length-1]>19)peaks.push(i);
    }
  }
  let best=null;
  for(let i=0;i<peaks.length-1;i++){
    const a=peaks[i],b=peaks[i+1],dur=samples[b].t-samples[a].t;
    if(dur<.45||dur>1.3)continue;
    const min=Math.min(...samples.slice(a,b).map(s=>s.leg));
    if(min>=0)continue;
    const score=Math.abs(dur-.72)+Math.abs(samples[a].leg-samples[b].leg)*.025;
    if(!best||score<best.score)best={a,b,dur,score};
  }
  if(!best)throw Error('no periodic CMU run segment');
  const {a,b,dur}=best;
  const cycle=samples.slice(a,b+1);
  const joints=['leftUpperArm','rightUpperArm','leftLowerArm','rightLowerArm','chest'];
  function target(name,phase){
    const t=((phase%1)+1)%1*(cycle.length-1),i=Math.floor(t),u=t-i;
    const v=V(...cycle[i][name]).lerp(V(...cycle[Math.min(i+1,cycle.length-1)][name]),u);
    // Crossfade the tail to the beginning to prevent a discontinuous loop.
    if(phase>.88)v.lerp(V(...cycle[0][name]),(phase-.88)/.12);
    return v.normalize();
  }
  const sourceLeg=cycle.reduce((sum,s)=>sum+s.legLength,0)/cycle.length;
  if(!Number.isFinite(sourceLeg)||sourceLeg<=0)throw Error('invalid capture leg length');
  const rawAnkle=(side,phase)=>{
    const p=((phase%1)+1)%1;
    const t=p*(cycle.length-1),i=Math.floor(t),u=t-i;
    const v=V(...cycle[i][side+'Ankle']).lerp(V(...cycle[Math.min(i+1,cycle.length-1)][side+'Ankle']),u);
    if(p>.88)v.lerp(V(...cycle[0][side+'Ankle']),(p-.88)/.12);
    return v;
  };
  let swingSamples=0;
  // Real recorded ankle trajectory during flight. Blend the residual relative to
  // its endpoints into the fitted IK path, leaving toe-off/landing and stance intact.
  window.echoCaptureSwing=function(ctx,side,u,B,A0,A1,ankle){
    const shift=side==='right'?.5:0, start=B-shift,end=1-shift;
    const raw=rawAnkle(side,start+(1-B)*u);
    const linear=rawAnkle(side,start).lerp(rawAnkle(side,end),u);
    const r=raw.sub(linear).multiplyScalar(ctx.legLength/sourceLeg);
    const base=V(...A0).lerp(V(...A1),u);
    const fade=Math.sin(Math.PI*u)**2;
    const clamp=(v,l,h)=>Math.max(l,Math.min(h,v));
    const weight=.65*fade;
    const result=ankle.slice();
    result[1]=Math.max(Math.min(A0[1],A1[1]),ankle[1]+clamp(base.y+r.y-ankle[1],-.09,.09)*weight);
    result[2]=ankle[2]+clamp(base.z+r.z-ankle[2],-.11,.11)*weight;
    swingSamples++;
    return result;
  };
  let applied=0;
  window.echoMocapPose=function(pose,rig,phase){
    let local={...pose.joints};
    for(const name of joints){
      if(!rig.dir[name])continue;
      const world=poseToWorld(local), old=Q(world[name]);
      const current=V(...rig.dir[name]).applyQuaternion(old).normalize();
      const desired=target(name,phase);
      const delta=new THREE.Quaternion().setFromUnitVectors(current,desired);
      // Limit corrective rotation and keep lower body and finger poses unchanged.
      const angle=delta.angleTo(new THREE.Quaternion());
      const amount=(name==='chest'?.22:.78)*Math.min(1,.70/Math.max(angle,.001));
      const corrected=new THREE.Quaternion().slerp(delta,amount).multiply(old);
      const updated={...world,[name]:corrected.toArray()};
      // Reconstruct just this joint; descendants inherit its corrected rotation normally.
      local[name]=worldToPose(updated)[name];
    }
    applied++;
    window.echoMocapStats={source:'CMU 35_17',duration:dur,frames:cycle.length,applied,swingSamples};
    return {...pose,joints:local};
  };
  return {source:'CMU 35_17',duration:dur,frames:cycle.length};
};
