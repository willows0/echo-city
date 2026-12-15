// Build-only browser export of the pinned CC0 MakeHuman/MPFB assets.
const {chromium: playwright} = require('playwright-core');
const chromium = require('@sparticuz/chromium');
const fs = require('node:fs/promises');
(async()=>{
  const [origin,output]=process.argv.slice(2);
  const browser=await playwright.launch({executablePath:await chromium.executablePath(),headless:true,args:chromium.args});
  try {
    const page=await browser.newPage({viewport:{width:800,height:800}});
    await page.route('**/*',route=>{
      const u=route.request().url();
      return u.startsWith(origin+'/')||u.startsWith('data:')||u.startsWith('blob:')?route.continue():route.abort();
    });
    page.on('pageerror',e=>console.log('MPFB_PAGE_ERROR',String(e)));
    await page.goto(origin+'/?outfit=hoodie,jeans,shoes',{waitUntil:'domcontentloaded',timeout:45000});
    await page.waitForFunction(()=>window.__ready===true&&typeof window.__export==='function',{},{timeout:90000});
    await page.addScriptTag({content:await fs.readFile(require('node:path').join(__dirname,'hero_detail.js'),'utf8')});
    await page.addScriptTag({url:origin+'/hero_mocap.js'});
    const result=await page.evaluate(async()=>{
      await window.echoPrepareRun();
      await window.__set('sex','male');
      await window.__set('outfit',['briefs','hoodie','jeans','shoes']);
      await window.__set('hair','short04');
      await window.__set('clothColor',{id:'hoodie',primary:'#303438',secondary:'#24282b'});
      await window.__set('clothColor',{id:'jeans',primary:'#303f53'});
      await window.__set('clothColor',{id:'shoes',primary:'#b5b7b7',secondary:'#50545a'});
      window.__set('skin','#bd927d');
      window.__set('hairColor','#332820');
      window.__set('browColor','#423329');
      // Subtle adult facial morphs, baked together with the original skeleton and clothing.
      const face={age:0.16,weight:-0.20,muscle:0.22,proportions:0.28,jawWidth:0.20,chin:0.16,cheekbones:0.18,noseLength:0.09,noseWidth:-0.08,eyeSize:-0.20,lips:-0.12,forehead:-0.10};
      for(const [key,value] of Object.entries(face)) window.__set(key,value);
      await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
      const settings=window.__exportSettings();
      if(settings.sex!=='male'||!['hoodie','jeans','shoes'].every(x=>settings.outfit.includes(x))) throw Error('outfit mismatch');
      const buf=await window.__export({shape:'baked',pose:'rest',animations:['idle','walk','run'],fps:60,textureSize:2048,removeHiddenSkin:true,dynamicMorphs:true,merge:false});
      const detailed=await window.echoDetailGLB(buf);
      if(!window.echoMocapStats||window.echoMocapStats.applied<20||window.echoMocapStats.swingSamples<20)throw Error('CMU motion was not applied');
      detailed.stats.mocap=window.echoMocapStats;
      const bytes=new Uint8Array(detailed.buffer);
      let binary='';
      for(let i=0;i<bytes.length;i+=32768)binary+=String.fromCharCode(...bytes.subarray(i,i+32768));
      return {data:btoa(binary),stats:detailed.stats};
    });
    await fs.writeFile(output,Buffer.from(result.data,'base64'));
    console.log('ECHO_TEXTURE_DETAIL',JSON.stringify(result.stats));
    console.log('MPFB_BROWSER_EXPORT_OK');
  } finally {await browser.close();}
})().catch(err=>{console.error(err);process.exit(1)});
