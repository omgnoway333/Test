const U=require('./util');
const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const errs=[];
const spots={airfield:[[250,330],[440,470],[600,260],[800,400],[230,250],[700,440]],park:[[300,300],[420,300],[700,420],[780,320],[250,420],[500,400]],desert:[[350,460],[200,380],[600,350],[480,180],[700,180],[820,330]],harbour:[[250,250],[300,420],[560,440],[740,300],[380,300],[180,320]]};
const ks=['frog','porc','mole','owl','hawk','hive'];
for(const m of Object.keys(spots)){
 const p=await b.newPage({viewport:{width:1440,height:900}});p.on('pageerror',e=>errs.push(m+': '+e.message));
 const towers=spots[m].map(([x,y],i)=>({k:ks[i],x,y,lv:[i%3,1],spent:500,mode:ks[i]=='hawk'?2:0}));
 await p.addInitScript(d=>{window.claude={hot:{data:d}}},{map:m,cash:5000,lives:150,round:11,towers,speed:2});
 await p.goto(U.index);await p.waitForTimeout(500);
 await p.click('#go');await p.waitForTimeout(3500);
 await (await p.$('.stage')).screenshot({path:U.out('G-'+m+'.png')});
 console.log(m,(await p.textContent('.stats')).replace(/\s+/g,' '));await p.close()}
// first-run picker
const p=await b.newPage({viewport:{width:390,height:844}});p.on('pageerror',e=>errs.push('fresh: '+e.message));
await p.goto(U.index);await p.waitForTimeout(500);await p.screenshot({path:U.out('G-first.png')});
await p.click('#ovb button:nth-child(4)');await p.waitForTimeout(300);await p.click('#tb-menu');await p.waitForTimeout(200);await p.screenshot({path:U.out('G-menu.png')});
console.log('errors',errs);await b.close()})();
