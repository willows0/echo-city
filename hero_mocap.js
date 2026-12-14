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
      leftUpperArm:dir('LeftArm','LeftForeArm'),leftLowerArm:dir('LeftForeArm','LeftHand'),
      rightUpperArm:dir('RightArm','RightForeArm'),rightLowerArm:dir('RightForeArm','RightHand'),
      chest:dir('Spine','Neck1')
    };
  };
  if(clip.duration<1.6)throw Error('CMU recording too short');
  const samples=[];for(let t=.25;t<clip.duration-.15;t+=1/60)samples.push(get(t));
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
      const amount=(name==='chest'?.13:.55)*Math.min(1,.70/Math.max(angle,.001));
      const corrected=new THREE.Quaternion().slerp(delta,amount).multiply(old);
      const updated={...world,[name]:corrected.toArray()};
      // Reconstruct just this joint; descendants inherit its corrected rotation normally.
      local[name]=worldToPose(updated)[name];
    }
    applied++;
    window.echoMocapStats={source:'CMU 35_17',duration:dur,frames:cycle.length,applied};
    return {...pose,joints:local};
  };
  return {source:'CMU 35_17',duration:dur,frames:cycle.length};
};
