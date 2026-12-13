const U=require('./util');
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:3});const e=[];p.on('pageerror',x=>e.push(x.message));
await p.addInitScript(()=>{localStorage.setItem('__seed','1')});
await p.goto(U.index);await p.waitForTimeout(900);
await p.click('#ovb button');await p.waitForTimeout(300);await p.click('#ovb button:nth-child(2)');await p.waitForTimeout(600);
console.log('canvas',await p.evaluate(()=>document.getElementById('cv').width));
console.log('shop',await p.evaluate(()=>[...document.querySelectorAll('.shop span')].map(s=>s.textContent).join('|')));
await p.click('[data-k=champ]',{force:true});await p.waitForTimeout(200);console.log('toast',await p.evaluate(()=>document.getElementById('toast').textContent));
await p.click('#sc',{force:true});await p.waitForTimeout(200);console.log('toast',await p.evaluate(()=>document.getElementById('toast').textContent));
console.log('ov',await p.evaluate(()=>document.getElementById('ov').className+' '+document.getElementById('ovt').textContent));await p.click('#pz');await p.waitForTimeout(200);console.log('paused',await p.evaluate(()=>[document.getElementById('ov').dataset.k,document.getElementById('ovt').textContent]));
await p.keyboard.press('p');await p.waitForTimeout(200);console.log('after P',await p.evaluate(()=>document.getElementById('ov').classList.contains('on')));
// old save migration
const key=await p.evaluate(()=>Object.keys(localStorage).find(k=>k!='__seed'&&k!='gpp-audio'));console.log('key',key);
await p.evaluate(k=>localStorage.setItem(k,JSON.stringify({map:'airfield',cash:100,lives:150,round:10,towers:[{k:'porc',x:300,y:300,lv:[2,0],spent:900,mode:0},{k:'frog',x:400,y:300,lv:[0,0],spent:200,mode:0}]})),key);
await p.reload();await p.waitForTimeout(1500);
console.log('after migrate',await p.evaluate(()=>[document.querySelector('[data-s=cs]').textContent,document.getElementById('toast').textContent]));
await p.screenshot({path:U.out('Q1.png')});
console.log(e);await b.close()})();
