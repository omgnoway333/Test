const U=require('./util');
const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const ctx=await b.newContext({viewport:{width:390,height:844},deviceScaleFactor:3,isMobile:true,hasTouch:true});const p=await ctx.newPage();const e=[];p.on('pageerror',x=>e.push(x.message));
await p.addInitScript(d=>{window.claude={hot:{data:d}}},{map:'airfield',v:2,diff:1,cash:2000,lives:150,round:3,towers:[{k:'frog',x:440,y:470,lv:[1,0],spent:300,mode:0}],speed:1});
await p.goto(U.test);await p.waitForTimeout(900);
for(const [w,h] of [[844,390],[667,290],[390,844],[844,340]]){
 await p.setViewportSize({width:w,height:h});await p.waitForTimeout(700);
 const n0=await p.evaluate(()=>__T.G.towers.length);
 await p.tap('.shop [data-k=frog]');await p.waitForTimeout(150);
 // find free spot, tap there in css coords
 const pt=await p.evaluate(()=>{for(let y=150;y<560;y+=10)for(let x=150;x<900;x+=10)if(__T.canPlace(x,y)&&!__T.G.towers.some(t=>Math.hypot(t.x-x,t.y-y)<60)){const r=document.getElementById('cv').getBoundingClientRect();return {x,y,cx:r.x+x/960*r.width,cy:r.y+y/600*r.height}}});
 await p.touchscreen.tap(pt.cx,pt.cy);await p.waitForTimeout(250);
 const r=await p.evaluate(([x,y])=>{const t=__T.G.towers.at(-1);return {n:__T.G.towers.length,dx:Math.round(t.x-x),dy:Math.round(t.y-y),cw:document.getElementById('cv').width,sel:document.body.classList.contains('seltw')}},[pt.x,pt.y]);
 const vis=await p.evaluate(()=>{const u=document.querySelector('#info .ups button');if(!u)return 'no ups';const r=u.getBoundingClientRect();return [r.y|0,r.bottom|0,innerHeight]});
 console.log(w+'x'+h,'placed',r.n>n0,r,'upgrade btn',vis);await p.screenshot({path:U.out('ROT-'+w+'x'+h+'.png')});
 await p.keyboard.press('Escape');await p.tap('.stage',{position:{x:5,y:5}}).catch(()=>{});await p.waitForTimeout(100);
}
console.log(e);await b.close()})();
