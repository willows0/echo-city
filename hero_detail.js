// Original Echo City textile detailing: bake onto the actual garment UVs.
// No external generated image or paid service. The rig and clips are unchanged.
window.echoDetailGLB=async function(buffer) {
  const view=new DataView(buffer);
  const jlen=view.getUint32(12,true);
  const doc=JSON.parse(new TextDecoder().decode(new Uint8Array(buffer,20,jlen)));
  const binStart=28+jlen;
  const bin=new Uint8Array(buffer,binStart,view.getUint32(20+jlen,true));
  const chunks=[bin];
  let length=bin.length;
  const stats={hoodies:0,cordPixels:0,normalMaps:0,skinDetailPixels:0,denimNormals:0,foldPixels:0,hairDetail:0,hoodGeometryVertices:0,hoodMaxDisplacement:0};
  const align=n=>(n+3)&~3;
  function accessor(id){
    const a=doc.accessors[id], b=doc.bufferViews[a.bufferView];
    const count={SCALAR:1,VEC2:2,VEC3:3,VEC4:4}[a.type];
    const sizes={5120:1,5121:1,5122:2,5123:2,5125:4,5126:4};
    const size=sizes[a.componentType], stride=b.byteStride||size*count;
    if(!size||!count||a.sparse)throw Error('unsupported garment accessor');
    const dv=new DataView(bin.buffer,bin.byteOffset,bin.byteLength);
    const get={5120:'getInt8',5121:'getUint8',5122:'getInt16',5123:'getUint16',5125:'getUint32',5126:'getFloat32'}[a.componentType];
    const start=(b.byteOffset||0)+(a.byteOffset||0);
    return {count:a.count,at:(i,k=0)=>{
      let v=dv[get](start+i*stride+k*size,true);
      if(a.normalized) v=a.componentType===5121?v/255:a.componentType===5123?v/65535:a.componentType===5120?Math.max(-1,v/127):a.componentType===5122?Math.max(-1,v/32767):v;
      return v;
    }};
  }
  async function loadImage(texId){
    const tex=doc.textures[texId], im=doc.images[tex.source], bv=doc.bufferViews[im.bufferView];
    return createImageBitmap(new Blob([bin.subarray(bv.byteOffset||0,(bv.byteOffset||0)+bv.byteLength)],{type:im.mimeType}));
  }
  async function appendTexture(canvas,old,name) {
    const blob=await new Promise(r=>canvas.toBlob(r,'image/png'));
    const bytes=new Uint8Array(await blob.arrayBuffer());
    const pad=align(length)-length;if(pad){chunks.push(new Uint8Array(pad));length+=pad;}
    const bvi=doc.bufferViews.push({buffer:0,byteOffset:length,byteLength:bytes.length})-1;
    chunks.push(bytes);length+=bytes.length;
    const image=doc.images.push({name,bufferView:bvi,mimeType:'image/png'})-1;
    const texture={name,source:image};
    if(doc.textures[old]?.sampler!==undefined)texture.sampler=doc.textures[old].sampler;
    return doc.textures.push(texture)-1;
  }
  for(const mesh of doc.meshes){
    if(!/hoodie/i.test(mesh.name||''))continue;
    for(const prim of mesh.primitives){
      const mat=doc.materials[prim.material], pbr=mat?.pbrMetallicRoughness, old=pbr?.baseColorTexture?.index;
      if(old===undefined||prim.attributes.TEXCOORD_0===undefined||prim.attributes.NORMAL===undefined)continue;
      const pos=accessor(prim.attributes.POSITION), uv=accessor(prim.attributes.TEXCOORD_0), norm=accessor(prim.attributes.NORMAL), idx=prim.indices===undefined?null:accessor(prim.indices);
      const image=await loadImage(old);
      const canvas=document.createElement('canvas');
      canvas.width=Math.min(image.width,2048);canvas.height=Math.min(image.height,2048);
      const w=canvas.width,h=canvas.height,ctx=canvas.getContext('2d',{willReadFrequently:true});
      ctx.drawImage(image,0,0,w,h);image.close();
      const pixels=ctx.getImageData(0,0,w,h), d=pixels.data;
      // Front-centre torso extent in metres, taken from this baked geometry.
      let bottom=Infinity,top=-Infinity;
      for(let i=0;i<pos.count;i++)if(Math.abs(pos.at(i,0))<0.11&&pos.at(i,2)>0&&norm.at(i,2)>0.15){
        bottom=Math.min(bottom,pos.at(i,1));top=Math.max(top,pos.at(i,1));
      }
      if(!(top-bottom>0.22&&top-bottom<0.85))throw Error('unexpected hoodie torso extent '+bottom+' '+top);
      const span=top-bottom, start=top-span*0.10, end=top-span*0.45;
      const mask=new Float32Array(w*h), pocket=new Float32Array(w*h), folds=new Float32Array(w*h);
      const count=idx?idx.count:pos.count, vi=i=>idx?idx.at(i):i;
      for(let i=0;i<count;i+=3){
        const ids=[vi(i),vi(i+1),vi(i+2)];
        const P=ids.map(k=>[pos.at(k,0),pos.at(k,1),pos.at(k,2)]);
        // Process front and back UV islands; cords remain front-only.
        // Include shoulders in cloth relief.
        const U=ids.map(k=>[uv.at(k,0)*w,uv.at(k,1)*h]);
        const [a,b,c]=U, den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]);
        if(Math.abs(den)<1e-8)continue;
        const minX=Math.max(0,Math.floor(Math.min(...U.map(v=>v[0])))),maxX=Math.min(w-1,Math.ceil(Math.max(...U.map(v=>v[0]))));
        const minY=Math.max(0,Math.floor(Math.min(...U.map(v=>v[1])))),maxY=Math.min(h-1,Math.ceil(Math.max(...U.map(v=>v[1]))));
        for(let y=minY;y<=maxY;y++)for(let x=minX;x<=maxX;x++){
          const A=((b[1]-c[1])*(x+.5-c[0])+(c[0]-b[0])*(y+.5-c[1]))/den;
          const B=((c[1]-a[1])*(x+.5-c[0])+(a[0]-c[0])*(y+.5-c[1]))/den,C=1-A-B;
          if(Math.min(A,B,C)<-.001)continue;
          const X=A*P[0][0]+B*P[1][0]+C*P[2][0],Y=A*P[0][1]+B*P[1][1]+C*P[2][1],Z=A*P[0][2]+B*P[1][2]+C*P[2][2];
          const faceNormal=A*norm.at(ids[0],2)+B*norm.at(ids[1],2)+C*norm.at(ids[2],2);
          const rel=(Y-bottom)/span, ax=Math.abs(X);
          const lower=Math.exp(-(((rel-.12)/.12)**2));
          const shoulder=Math.exp(-(((rel-.82)/.12)**2))*Math.exp(-(((ax-.13)/.13)**2));
          const wave=Math.sin(75*Y+17*ax+1.6*Math.sin(24*X+5*Z));
          const backHood=Z<0&&rel>.68&&rel<1.15&&ax<.21;
          const hoodSeam=backHood?Math.exp(-((X/.0028)*(X/.0028)))*.13:0;
          const hoodFold=backHood?Math.exp(-(((rel-.84)/.13)**2))*(.025+.055*(.5+.5*Math.sin(52*ax+17*Y))):0;
          folds[y*w+x]=Math.max(folds[y*w+x],(.5+.5*wave)*(.11*lower+.08*shoulder)+hoodSeam+hoodFold);
          if(Z<=0||faceNormal<.15)continue;
          const t=(start-Y)/(start-end), side=X<0?-1:1, cordEnd=end+side*.009;
          const curve=side*(.033+.012*Math.sin(Math.PI*Math.max(0,Math.min(1,t)))+.005*t);
          const dist=Math.abs(X-curve);
          if(Y<=start&&Y>=cordEnd&&dist<.0044)mask[y*w+x]=Math.max(mask[y*w+x],Math.sqrt(Math.max(0,1-(dist/.0044)**2)));
          // Reinforce the existing kangaroo pocket outline with subtle double-stitched edges.
          const py=(Y-bottom)/span, px=Math.abs(X), pw=.128-.035*Math.max(0,(py-.26)/.18);
          if(py>.12&&py<.40&&px<.15){
            const edge=Math.min(Math.abs(py-.13)*span,Math.abs(py-.39)*span,Math.abs(px-pw));
            if(edge<.0022&&px<pw+.002) pocket[y*w+x]=Math.max(pocket[y*w+x],1-edge/.0022);
          }
        }
      }
      const height=new Float32Array(w*h);
      let cordPixels=0;
      for(let y=0;y<h;y++)for(let x=0;x<w;x++){
        const k=y*w+x,o=k*4,m=mask[k],p=pocket[k];
        const grain=Math.sin(x*2.7+y*.75)*Math.sin(y*2.9-x*.65);
        const lum=(d[o]*.2126+d[o+1]*.7152+d[o+2]*.0722)/255;
        const fold=folds[k];
        height[k]=lum*.14+grain*.009+m*.19+p*.035+fold;
        if(fold>.014){stats.foldPixels++;for(let ch=0;ch<3;ch++)d[o+ch]=Math.min(255,Math.round(d[o+ch]*(.96+.65*fold)));}
        if(m>.15){cordPixels++;const shade=0.68+0.65*m;for(let ch=0;ch<3;ch++)d[o+ch]=Math.min(255,d[o+ch]*shade+7*m);}
        if(p>0)for(let ch=0;ch<3;ch++)d[o+ch]=Math.max(0,d[o+ch]*(1-.20*p));
      }
      if(cordPixels<40)throw Error('drawstring UV projection missing');
      ctx.putImageData(pixels,0,0);
      const base=await appendTexture(canvas,old,'Echo hoodie stitching and drawstrings');
      pbr.baseColorTexture={...pbr.baseColorTexture,index:base};
      const nc=document.createElement('canvas');nc.width=w;nc.height=h;
      const nctx=nc.getContext('2d'), ni=nctx.createImageData(w,h),nd=ni.data;
      const at=(x,y)=>height[Math.max(0,Math.min(h-1,y))*w+Math.max(0,Math.min(w-1,x))];
      for(let y=0;y<h;y++)for(let x=0;x<w;x++){
        const dx=(at(x-1,y)-at(x+1,y))*1.6,dy=(at(x,y+1)-at(x,y-1))*1.6;
        const l=Math.hypot(dx,dy,1),i=(y*w+x)*4;
        nd[i]=128+127*dx/l;nd[i+1]=128+127*dy/l;nd[i+2]=128+127/l;nd[i+3]=255;
      }
      nctx.putImageData(ni,0,0);
      mat.normalTexture={index:await appendTexture(nc,old,'Echo knit relief'),scale:.62};
      pbr.roughnessFactor=.88;pbr.metallicFactor=0;
      // Shape the folded hood itself in 3D, not just its texture. Modify only
      // the back upper hood/sweater, along its original outward normal.
      // Keep the original rig, skin weights, UVs and vertex count.
      const pa=doc.accessors[prim.attributes.POSITION],pb=doc.bufferViews[pa.bufferView];
      if(pa.componentType!==5126||pa.type!=='VEC3'||pa.sparse)throw Error('unsupported hoodie position buffer');
      const pdv=new DataView(bin.buffer,bin.byteOffset,bin.byteLength);
      const pstart=(pb.byteOffset||0)+(pa.byteOffset||0),pstride=pb.byteStride||12;
      const smooth=(a,b,v)=>{const t=Math.max(0,Math.min(1,(v-a)/(b-a)));return t*t*(3-2*t);};
      const min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity];
      for(let i=0;i<pos.count;i++){
        const X=pos.at(i,0),Y=pos.at(i,1),Z=pos.at(i,2),rel=(Y-bottom)/span,ax=Math.abs(X),nz=norm.at(i,2);
        // Fullness in the hood centre, with a tapered rim and two soft fabric folds.
        const area=smooth(.66,.79,rel)*(1-smooth(.98,1.10,rel))*(1-smooth(.12,.22,ax))*smooth(.02,.07,-Z)*smooth(.12,.65,-nz);
        const fold=area*(.014+.004*(.5+.5*Math.cos(44*X+15*Y)));
        const vals=[X+fold*norm.at(i,0),Y+fold*norm.at(i,1),Z+fold*nz];
        if(fold>.001){stats.hoodGeometryVertices++;stats.hoodMaxDisplacement=Math.max(stats.hoodMaxDisplacement,fold);}
        vals.forEach((v,k)=>{pdv.setFloat32(pstart+i*pstride+k*4,v,true);min[k]=Math.min(min[k],v);max[k]=Math.max(max[k],v);});
      }
      pa.min=min;pa.max=max;
      stats.hoodies++;stats.cordPixels+=cordPixels;stats.normalMaps++;
    }
  }
  // Subtle five-o'clock shadow projected into the lower face UVs, not over the eyes or neck.
  // Use measured head bounds and the front-facing portion of the actual baked mesh.
  for(const mesh of doc.meshes){
    if(!/^body$/i.test(mesh.name||''))continue;
    for(const prim of mesh.primitives){
      const mat=doc.materials[prim.material], pbr=mat?.pbrMetallicRoughness,old=pbr?.baseColorTexture?.index;
      if(old===undefined||prim.attributes.TEXCOORD_0===undefined||prim.attributes.NORMAL===undefined)continue;
      const pos=accessor(prim.attributes.POSITION), uv=accessor(prim.attributes.TEXCOORD_0), norm=accessor(prim.attributes.NORMAL),idx=prim.indices===undefined?null:accessor(prim.indices);
      let top=-Infinity;
      for(let i=0;i<pos.count;i++)top=Math.max(top,pos.at(i,1));
      let front=-Infinity,back=Infinity;
      for(let i=0;i<pos.count;i++)if(pos.at(i,1)>top-.24&&Math.abs(pos.at(i,0))<.095){
        front=Math.max(front,pos.at(i,2));back=Math.min(back,pos.at(i,2));
      }
      if(!(front-back>.06&&front-back<.4))continue;
      const image=await loadImage(old), canvas=document.createElement('canvas');
      canvas.width=Math.min(image.width,2048);canvas.height=Math.min(image.height,2048);
      const w=canvas.width,h=canvas.height,ctx=canvas.getContext('2d',{willReadFrequently:true});
      ctx.drawImage(image,0,0,w,h);image.close();
      const p=ctx.getImageData(0,0,w,h),d=p.data,mask=new Float32Array(w*h),clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
      const smooth=(a,b,v)=>{const t=clamp((v-a)/(b-a),0,1);return t*t*(3-2*t);};
      const count=idx?idx.count:pos.count,vi=i=>idx?idx.at(i):i;
      for(let i=0;i<count;i+=3){
        const ids=[vi(i),vi(i+1),vi(i+2)], P=ids.map(k=>[pos.at(k,0),pos.at(k,1),pos.at(k,2)]);
        if(Math.max(...P.map(v=>v[1]))<top-.245||Math.min(...P.map(v=>v[1]))>top-.12)continue;
        if(Math.max(...P.map(v=>v[2]))<front-(front-back)*.60)continue;
        const U=ids.map(k=>[uv.at(k,0)*w,uv.at(k,1)*h]);
        const [a,b,c]=U,den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]);
        if(Math.abs(den)<1e-8)continue;
        for(let y=Math.max(0,Math.floor(Math.min(...U.map(v=>v[1]))));y<=Math.min(h-1,Math.ceil(Math.max(...U.map(v=>v[1]))));y++){
          for(let x=Math.max(0,Math.floor(Math.min(...U.map(v=>v[0]))));x<=Math.min(w-1,Math.ceil(Math.max(...U.map(v=>v[0]))));x++){
            const A=((b[1]-c[1])*(x+.5-c[0])+(c[0]-b[0])*(y+.5-c[1]))/den,B=((c[1]-a[1])*(x+.5-c[0])+(a[0]-c[0])*(y+.5-c[1]))/den,C=1-A-B;
            if(Math.min(A,B,C)<-.001)continue;
            const X=A*P[0][0]+B*P[1][0]+C*P[2][0],Y=A*P[0][1]+B*P[1][1]+C*P[2][1],Z=A*P[0][2]+B*P[1][2]+C*P[2][2];
            const dep=top-Y, ax=Math.abs(X),ny=A*norm.at(ids[0],1)+B*norm.at(ids[1],1)+C*norm.at(ids[2],1);
            // Feather all edges; leave the central mouth area alone.
            const jaw=smooth(.137,.165,dep)*(1-smooth(.210,.239,dep));
            const sides=(1-smooth(.070,.093,ax))*smooth(front-(front-back)*.60,front-(front-back)*.30,Z);
            const lipAvoid=1-(1-smooth(.014,.041,ax))*(1-smooth(.177,.199,dep));
            const value=jaw*sides*lipAvoid*smooth(-.85,-.35,ny);
            mask[y*w+x]=Math.max(mask[y*w+x],value);
          }
        }
      }
      let n=0;
      for(let k=0;k<mask.length;k++){
        if(mask[k]<.02)continue;
        const x=k%w,y=Math.floor(k/w),q=k*4;
        const rnd=((Math.imul(x+17,73856093)^Math.imul(y+71,19349663))>>>0)%1024/1023;
        const shade=mask[k]*(.065+(rnd>.78?.12:.025));
        d[q]=Math.round(d[q]*(1-shade));d[q+1]=Math.round(d[q+1]*(1-shade*.83));d[q+2]=Math.round(d[q+2]*(1-shade*.65));n++;
      }
      if(n>50){
        ctx.putImageData(p,0,0);pbr.baseColorTexture={...pbr.baseColorTexture,index:await appendTexture(canvas,old,'Echo subtle beard shadow')};stats.skinDetailPixels+=n;
      }
    }
  }
  // Recover fine denim relief from the existing photographic atlas. No change to skin weights or seams.
  for(const mesh of doc.meshes){
    if(!/jeans/i.test(mesh.name||''))continue;
    for(const prim of mesh.primitives){
      const mat=doc.materials[prim.material],pbr=mat?.pbrMetallicRoughness,old=pbr?.baseColorTexture?.index;
      if(old===undefined||mat.normalTexture)continue;
      const image=await loadImage(old),canvas=document.createElement('canvas');
      canvas.width=Math.min(image.width,1024);canvas.height=Math.min(image.height,1024);
      const w=canvas.width,h=canvas.height,ctx=canvas.getContext('2d',{willReadFrequently:true});
      ctx.drawImage(image,0,0,w,h);image.close();
      const a=ctx.getImageData(0,0,w,h).data, out=ctx.createImageData(w,h),b=out.data;
      const at=(x,y)=>{const i=(Math.max(0,Math.min(h-1,y))*w+Math.max(0,Math.min(w-1,x)))*4;return (.2126*a[i]+.7152*a[i+1]+.0722*a[i+2])/255;};
      for(let y=0;y<h;y++)for(let x=0;x<w;x++){
        const dx=(at(x-1,y)-at(x+1,y))*.72+Math.sin((x+y)*2.1)*.025,dy=(at(x,y+1)-at(x,y-1))*.72;
        const n=Math.hypot(dx,dy,1),i=(y*w+x)*4;b[i]=128+127*dx/n;b[i+1]=128+127*dy/n;b[i+2]=128+127/n;b[i+3]=255;
      }
      ctx.putImageData(out,0,0);
      mat.normalTexture={index:await appendTexture(canvas,old,'Echo denim weave relief'),scale:.48};
      stats.denimNormals++;
    }
  }
  const seenHair=new Set();
  for(const mesh of doc.meshes){
    if(!/hair/i.test(mesh.name||''))continue;
    for(const prim of mesh.primitives){
      if(seenHair.has(prim.material))continue;
      const mat=doc.materials[prim.material],pbr=mat?.pbrMetallicRoughness,old=pbr?.baseColorTexture?.index;
      if(old===undefined)continue;
      const image=await loadImage(old),canvas=document.createElement('canvas');
      canvas.width=Math.min(image.width,2048);canvas.height=Math.min(image.height,2048);
      const w=canvas.width,h=canvas.height,ctx=canvas.getContext('2d',{willReadFrequently:true});
      ctx.drawImage(image,0,0,w,h);image.close();
      const p=ctx.getImageData(0,0,w,h),d=p.data,src=new Uint8ClampedArray(d);
      for(let y=1;y<h-1;y++)for(let x=1;x<w-1;x++){
        const i=(y*w+x)*4;if(src[i+3]<120)continue;
        for(let c=0;c<3;c++){
          const avg=(src[i-4+c]+src[i+4+c]+src[i-w*4+c]+src[i+w*4+c])/4;
          d[i+c]=Math.max(0,Math.min(255,src[i+c]+.42*(src[i+c]-avg)));
        }
      }
      ctx.putImageData(p,0,0);pbr.baseColorTexture={...pbr.baseColorTexture,index:await appendTexture(canvas,old,'Echo hair strand definition')};
      pbr.roughnessFactor=.80;pbr.metallicFactor=0;
      seenHair.add(prim.material);stats.hairDetail++;
    }
  }
  if(!stats.hoodies||!stats.normalMaps||stats.hoodGeometryVertices<10)throw Error('hoodie material not found');
  const end=align(length);if(end>length)chunks.push(new Uint8Array(end-length));
  doc.buffers[0].byteLength=end;
  doc.extras=doc.extras||{};doc.extras.echoDetail=stats;
  const jb=new TextEncoder().encode(JSON.stringify(doc)),jl=align(jb.length),out=new ArrayBuffer(28+jl+end),v=new DataView(out),arr=new Uint8Array(out);
  v.setUint32(0,0x46546c67,true);v.setUint32(4,2,true);v.setUint32(8,out.byteLength,true);v.setUint32(12,jl,true);v.setUint32(16,0x4e4f534a,true);
  arr.fill(32,20,20+jl);arr.set(jb,20);v.setUint32(20+jl,end,true);v.setUint32(24+jl,0x004e4942,true);
  let offset=28+jl;for(const chunk of chunks){arr.set(chunk,offset);offset+=chunk.length;}
  return {buffer:out,stats};
};
