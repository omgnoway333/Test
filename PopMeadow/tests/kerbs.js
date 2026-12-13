const U=require('./util');
const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
const p=await b.newPage({viewport:{width:1440,height:900},deviceScaleFactor:2});const e=[];p.on('pageerror',x=>e.push(x.message));
await p.goto(U.test);await p.waitForTimeout(900);
for(const m of ['airfield','park','desert','harbour']){const t=await p.evaluate(m=>{const t0=performance.now();__T.load({map:m,diff:1});return performance.now()-t0},m);await p.waitForTimeout(400);
 await (await p.$('.stage')).screenshot({path:U.out('K_'+m+'.png')});console.log(m,'load ms',t.toFixed(0))}
console.log(e);await b.close()})();
