const U=require('./util');
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
const p=await b.newPage({viewport:{width:1280,height:800}});const e=[];p.on('pageerror',x=>e.push(x.message));
await p.goto(U.test);await p.waitForTimeout(900);
await p.click('#ovb button');await p.waitForTimeout(300);await p.click('#ovb button:nth-child(2)');await p.waitForTimeout(400);
const sp=await p.evaluate(()=>{for(let y=300;y<560;y+=8)for(let x=480;x<900;x+=8)if(__T.canPlace(x,y))return [x,y]});
await p.keyboard.press('1');
// arrows from center
const dx=Math.round((sp[0]-480)/8),dy=Math.round((sp[1]-300)/8);
for(let i=0;i<dx;i++)await p.keyboard.press('ArrowRight');for(let i=0;i<dy;i++)await p.keyboard.press('ArrowDown');
await p.keyboard.press('Enter');await p.waitForTimeout(200);
console.log('sp',sp,'toast',await p.evaluate(()=>document.getElementById('toast').textContent),'nm',await p.evaluate(()=>document.querySelector('#info .nm')?.textContent),'active',await p.evaluate(()=>document.activeElement.id+document.activeElement.tagName));console.log('towers',await p.evaluate(()=>__T.G.towers.length),'go nudge',await p.evaluate(()=>document.getElementById('go').classList.contains('nudge')));
await p.keyboard.press('Escape');await p.keyboard.press('.');await p.waitForTimeout(100);console.log('selected',await p.evaluate(()=>document.querySelector('#info .nm')?.textContent));
await p.evaluate(()=>{__T.G.cash=5000});await p.waitForTimeout(100);await p.keyboard.press('u');await p.waitForTimeout(100);
console.log('lv',await p.evaluate(()=>__T.G.towers[0].lv));
await p.click('#tb-menu');await p.click('#lbl');
await p.evaluate(()=>{__T.G.round=12;__T.startRound();for(let i=0;i<200;i++)__T.step(1/60)});await p.waitForTimeout(300);
const bx=await (await p.$('#cv')).boundingBox();await p.screenshot({path:U.out('F2.png'),clip:{x:bx.x,y:bx.y+bx.height*.55,width:bx.width*.5,height:bx.height*.45}});
// lose to see stats
await p.evaluate(()=>{__T.G.lives=1;for(let i=0;i<60*30&&!__T.G.over;i++)__T.step(1/60)});await p.waitForTimeout(400);
await p.screenshot({path:U.out('F3.png')});
console.log(await p.evaluate(()=>document.getElementById('ovp').innerText));
console.log(e);await b.close()})();
