const U=require('./util');
const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const URL=await U.serve();
const b=await chromium.launch();const ctx=await b.newContext({viewport:{width:1280,height:900}});
await ctx.addInitScript({content:U.mock});
const errs=[];
const A=await ctx.newPage(),B=await ctx.newPage();
for(const [n,p] of [['A',A],['B',B]]){p.on('pageerror',e=>errs.push(n+': '+e.message))}
await A.goto(URL);await A.waitForTimeout(600);
await A.click('#tb-mp');await A.fill('#nick','Ben');
await B.goto(URL);await B.waitForTimeout(600);
await B.click('#tb-mp');await B.fill('#nick','Sam');
await A.click('[data-mp=host]');await A.waitForTimeout(500);
const clickAt=async(p,x,y)=>{const bx=await (await p.$('#cv')).boundingBox();await p.mouse.click(bx.x+x*bx.width/960,bx.y+y*bx.height/600)};
const spot=async(p,n)=>p.evaluate(n=>{let f=0;for(let y=60;y<560;y+=10)for(let x=60;x<900;x+=10)if(canPlace(x,y)&&++f>n)return[x,y]},n);const [ax,ay]=await spot(A,0),[bx2,by2]=await spot(A,400);
await A.click('[data-k=frog]');await clickAt(A,ax,ay);
console.log('B status:',await B.textContent('#mpst'), '| buttons:',await B.textContent('#mpbtn'));
await B.click('[data-mp=join]');await B.waitForTimeout(800);
await B.click('[data-k=porc]');await clickAt(B,bx2,by2);await B.waitForTimeout(600);
await B.click('#go');await B.waitForTimeout(500);
await A.click('#spd');
await B.mouse.move(600,400);
await A.waitForTimeout(5000);
await A.screenshot({path:U.out('a.png')});await B.screenshot({path:U.out('b.png')});
for(const [n,p] of [['A',A],['B',B]])console.log(n,(await p.textContent('.stats')).replace(/\s+/g,' '),'|',await p.textContent('#go'),'|',await p.textContent('#mpst'),'| list:',await p.textContent('#mppl'));
console.log('max emit bytes',await A.evaluate(()=>window.__maxEmit));
// select B's porcupine on B and upgrade it
await clickAt(B,bx2,by2);await B.waitForTimeout(200);
await B.click('#tb-info');const upb=await B.$('[data-act=up]');await upb.click();await B.waitForTimeout(800);
console.log('B info after upgrade:',(await B.textContent('#info')).slice(0,120));
// host leaves
await A.close();await B.waitForTimeout(10000);console.log('ov on:',await B.evaluate(()=>document.getElementById('ov').classList.contains('on')));
console.log('B overlay:',await B.textContent('#ov'));
console.log('errors',errs);await b.close();})();
