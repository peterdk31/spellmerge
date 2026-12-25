// The web update, played in Chrome: node web-update-test.js <folder>, holding the exports old/ (as Godot writes
// it), plain/ (newer, not patched), new/ and new2/ (newer still, both patched). Each answer is marked by its export.
const http=require('http'),fs=require('fs'),path=require('path'),{chromium}=require('playwright');
const ROOT=process.argv[2],only=process.argv[3];
let live,age,cut,dead,delay,bump,count=0;
const T={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json','.png':'image/png'};
const nap=ms=>new Promise(r=>setTimeout(r,ms));
const srv=http.createServer(async(q,r)=>{const p=q.url.split('?')[0].replace('/game/','')||'index.html',f=path.join(ROOT,live,p),tag=live;
 if(dead||p===cut)return r.destroy();
 if(delay&&p===delay.file)await nap(delay.ms);
 if(!fs.existsSync(f)){r.writeHead(404);return r.end();}
 const st=fs.statSync(f),et=`"${tag}${st.size}"`,h={'X-Build':tag,ETag:et,'Cache-Control':'max-age='+age,'Content-Type':T[path.extname(p)]||'application/octet-stream'};
 if(bump&&p==='index.service.worker.js'){r.writeHead(200,{...h,ETag:'"'+count+'"'});return r.end(fs.readFileSync(f,'utf8')+'\n//'+count++);}
 if(q.headers['if-none-match']===et){r.writeHead(304,h);return r.end();}
 h['Content-Length']=st.size;r.writeHead(200,h);fs.createReadStream(f).pipe(r);}).listen(0);
const open=prof=>chromium.launchPersistentContext(prof,{args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const FILES=['index.js','index.wasm','index.side.wasm','libspellmerge.web.template_release.wasm32.wasm','index.pck'];
async function load(page,name,how='reload',most=60000,after=2500){const got={},err=[];let loads=0,go;const base=`http://localhost:${srv.address().port}/game/`;
 const ready=new Promise(r=>go=r);
 const on=r=>{const n=r.url().slice(base.length)||'index.html';got[n]=r.headers()['x-build'];if(r.request().isNavigationRequest())loads++;};
 const say=m=>{const t=m.text();if(/main menu ready/.test(t))go(true);else if(m.type()==='error'&&!/already exists/.test(t))err.push(t.slice(0,140));};
 page.on('response',on);page.on('console',say);
 await(how==='reload'?page.reload():page.goto(base+(how==='index'?'index.html':''))).catch(e=>err.push(String(e).slice(0,90)));
 const menu=await Promise.race([ready,nap(most).then(()=>false)]);await nap(after);page.off('response',on);page.off('console',say);
 const tags=FILES.map(f=>got[f]||'-');
 console.log(`${name}: menu ${menu}, page ${got['index.html']||'-'}, game ${[...new Set(tags)].join('+')}, loads ${loads}${err.length?'\n     errors: '+err.slice(0,3).join(' | '):''}`);return menu;}
const state=async(p,name)=>console.log('     '+name+': '+JSON.stringify(await p.evaluate(async()=>({untouched:window.mark===1,frames:await new Promise(r=>{let n=0;const t=performance.now();const f=()=>{n++;performance.now()-t<1000?requestAnimationFrame(f):r(n)};f();}),sameWorker:navigator.serviceWorker.controller===window.sw,caches:(await caches.keys()).length}))));
const mark=p=>p.evaluate(()=>{window.mark=1;window.sw=navigator.serviceWorker.controller;});
async function scenario(title,start,maxAge,f){if(only&&!title.includes(only))return;console.log('\n### '+title);live=start;age=maxAge;cut=delay=null;dead=bump=false;const prof=fs.mkdtempSync('/tmp/web-update-');const c=await open(prof);const p=await c.newPage();try{await f(p,c,prof);}catch(e){console.log('FAILED',String(e).slice(0,200));}await c.close();fs.rmSync(prof,{recursive:true,force:true});}
(async()=>{
 for(const to of['plain','new'])for(const a of[0,600]){
  await scenario(`old, then ${to}, files kept ${a} s`,'old',a,async p=>{await load(p,'first','goto');live=to;await load(p,'updated');await load(p,'again');});}
 for(const to of['plain','new'])await scenario(`first visit cut before the pack, then ${to}`,'old',0,async p=>{cut='index.pck';await load(p,'cut','goto',12000);cut=null;live=to;await load(p,'updated');});
 await scenario('patched to patched','new',600,async p=>{await load(p,'first','goto');live='new2';await load(p,'updated');await load(p,'again');});
 for(const from of['old','new'])await scenario(`two tabs, the first on ${from}`,from,600,async(p,c)=>{await load(p,'tab 1','index');if(from==='old')await load(p,'tab 1 again');await mark(p);live=from==='old'?'new':'new2';const q=await c.newPage();await load(q,'tab 2 after the update','index');await state(p,'tab 1');await load(q,'tab 2 again');await state(p,'tab 1');await p.close();await load(q,'tab 2, alone');});
 await scenario('offline with a newer worker waiting','new',600,async(p,c)=>{await load(p,'first','index');const q=await c.newPage();live='new2';await load(q,'tab 2, busy','index');await q.close();dead=true;await load(p,'server gone');await load(p,'server gone, again');dead=false;await load(p,'server back');});
 await scenario('the new worker never installs','new',0,async p=>{await load(p,'first','index');live='new2';cut='index.audio.worklet.js';await load(p,'updated','reload',60000,15000);});
 await scenario('another update at every look','new',0,async p=>{await load(p,'first','index');bump=true;await load(p,'updated','reload',60000,15000);await load(p,'again','reload',60000,15000);});
 await scenario('an install slower than the wait','new',0,async p=>{await load(p,'first','index');live='new2';delay={file:'index.js',ms:18000};const l=load(p,'updated','reload',60000,1000);await l;await mark(p);await nap(15000);await state(p,'after the install');delay=null;await load(p,'next');});
 srv.close();srv.closeAllConnections();
})();
