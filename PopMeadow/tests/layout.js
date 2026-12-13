const U=require('./util');
const {chromium,devices}=require('playwright');
(async()=>{
const b=await chromium.launch();
const sizes=[['phone',390,844],['phone-land',844,390],['se',375,667],['se-land',667,375],['android',360,640],['ipad',820,1180],['ipad-land',1180,820],['desk',1440,900],['laptop',1280,720],['pane',700,900],['pane-short',700,560]];
const errs=[];
for(const [n,w,h] of sizes){
 const p=await b.newPage({viewport:{width:w,height:h},hasTouch:w<900});p.on('pageerror',e=>errs.push(n+e.message));
 await p.goto(U.index);await p.waitForTimeout(500);
 const r=await p.evaluate(()=>{const d=document.documentElement,st=document.querySelector('.stage').getBoundingClientRect(),tb=document.querySelector('.tabbody').getBoundingClientRect(),sh=document.querySelector('.shopc').getBoundingClientRect(),go=document.querySelector('#go').getBoundingClientRect();
  return{scrollH:d.scrollHeight-innerHeight,scrollW:d.scrollWidth-innerWidth,stage:[Math.round(st.width),Math.round(st.height),Math.round(st.bottom)],tabbodyH:Math.round(tb.height),bottomOK:(()=>{const pn=document.querySelector('.panel'),pr=pn.getBoundingClientRect();return pr.bottom<=innerHeight+1&&((tb.bottom<=innerHeight+1&&sh.bottom<=innerHeight+1)||pn.scrollHeight>pn.clientHeight&&getComputedStyle(pn).overflowY=='auto')})(),goW:Math.round(go.width)}});
 console.log(n.padEnd(11),w+'x'+h,JSON.stringify(r));
 if(['phone','phone-land','ipad','desk','se-land','pane'].includes(n))await p.screenshot({path:U.out('L-'+n+'.png')});
 await p.close();}
console.log('errors',errs);await b.close();})();
