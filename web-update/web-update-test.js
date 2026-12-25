const http=require('http'),fs=require('fs'),path=require('path'),{chromium}=require('playwright');
const S='/tmp/claude-0/s/446022126560/scratchpad';
const DIR={old:S+'/before/web',new:'/home/user/spellmerge/build/web'};
let live='old',maxAge=600,cut=null;
const T={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json','.png':'image/png'};
const srv=http.createServer((q,r)=>{let p=q.url.split('?')[0].replace('/game/','')||'index.html';const f=path.join(DIR[live],p);
 if(cut&&p===cut){r.destroy();return;}
 if(!fs.existsSync(f)){r.writeHead(404);return r.end();}
 const st=fs.statSync(f),et='"'+live+st.size+'"';const h={'X-Build':live,'ETag':et,'Cache-Control':'max-age='+maxAge,'Content-Type':T[path.extname(p)]||'application/octet-stream'};
 if(q.headers['if-none-match']===et){r.writeHead(304,h);return r.end();}
 h['Content-Length']=st.size;r.writeHead(200,h);fs.createReadStream(f).pipe(r);}).listen(0);
const url=()=>`http://localhost:${srv.address().port}/game/`;
const open=async prof=>{const c=await chromium.launchPersistentContext(prof,{args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});return c;};
async function visit(ctx,what,name,page){ page=page||await ctx.newPage(); const got={},lines=[];let loads=0,ready;
 const on=r=>{const u=r.url();if(u.startsWith(url())){const n=u.slice(url().length)||'(page)';got[n]=(r.headers()['x-build']||'?')+(r.fromServiceWorker()?'/sw':'');if(r.request().isNavigationRequest())loads++;}};
 const rd=new Promise(res=>ready=res);const con=m=>{const t=m.text();if(/main menu ready/.test(t))ready(true);if(/already exists|Error|rror:/.test(t))lines.push(t.slice(0,160));};
 page.on('response',on);page.on('console',con);
 if(what==='goto')await page.goto(url()).catch(()=>{});else await page.reload().catch(()=>{});
 const ok=await Promise.race([rd,new Promise(r=>setTimeout(()=>r(false),name.includes('cut')?15000:60000))]);await new Promise(r=>setTimeout(r,2500));
 page.off('response',on);page.off('console',con);
 const caches_=await page.evaluate(async()=>{const o={};for(const k of await caches.keys()){const c=await caches.open(k);o[k.slice(-19)]={};for(const q of await c.keys())o[k.slice(-19)][q.url.split('/').pop()||'(page)']=(await c.match(q)).headers.get('x-build');}const r=await navigator.serviceWorker.getRegistration();return{o,wait:!!(r&&r.waiting)};}).catch(e=>String(e));
 const pick={};for(const k of['(page)','index.js','index.wasm','index.side.wasm','index.pck'])pick[k]=got[k];
 console.log(`${name}: menu ${ok}, page loads ${loads}, new worker waiting ${caches_.wait}\n   served ${JSON.stringify(pick)}\n   caches ${JSON.stringify(caches_.o)}`);if(lines.length)console.log('   console',lines.join(' | '));return page;}
async function scenario(title,age,f){console.log('\n### '+title);live='old';maxAge=age;cut=null;const prof=fs.mkdtempSync(S+'/sw/p-');await f(prof);fs.rmSync(prof,{recursive:true,force:true});}
(async()=>{
 for(const age of [0,600]) await scenario(`played before, then updated (max-age ${age})`,age,async prof=>{
  let c=await open(prof);let p=await visit(c,'goto','1 first visit, old');await visit(c,'reload','2 again, old',p);
  live='new';await visit(c,'reload','3 updated, reload',p);await visit(c,'reload','4 reload again',p);await c.close();
  c=await open(prof);p=await visit(c,'goto','5 browser reopened');await visit(c,'reload','6 reload',p);await c.close();});
 await scenario('first visit cut before the pack arrived, then updated (max-age 0)',0,async prof=>{
  cut='index.pck';let c=await open(prof);let p=await visit(c,'goto','1 cut first visit, old');cut=null;
  live='new';await visit(c,'reload','2 updated, reload',p);await c.close();c=await open(prof);p=await visit(c,'goto','3 browser reopened');await c.close();});
 srv.close();srv.closeAllConnections();
})();
