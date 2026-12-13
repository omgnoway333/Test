const U=require('./util');
// usage: node bot.js map diff strategy [maxRound]
const {chromium}=require('playwright');
const [map='airfield',diff='1',strat='bal',maxR='40']=process.argv.slice(2);
(async()=>{const b=await chromium.launch();const p=await b.newPage();const errs=[];p.on('pageerror',e=>errs.push(e.message));
await p.addInitScript(d=>{window.claude={hot:{data:d}}},{map,v:2,diff:+diff,cash:[800,650,600][+diff],lives:[200,150,100][+diff],round:0,towers:[],speed:1});
await p.goto(U.test);await p.waitForTimeout(500);
const res=await p.evaluate(([strat,maxR])=>{const T=__T,G=T.G;for(const k in T.TW)0;
 // candidate spots scored by how much track lies within 110px
 const pts=[];for(let d=0;d<T.LEN;d+=12){const q=T.at(d);pts.push([q.x,q.y])}
 const cand=[];for(let y=20;y<590;y+=12)for(let x=20;x<950;x+=12)if(T.canPlace(x,y)){let c=0;for(const[a,b]of pts)if((a-x)**2+(b-y)**2<110*110)c++;cand.push([c,x,y])}
 cand.sort((a,b)=>b[0]-a[0]);
 const plan=strat=='frogs'?Array(30).fill('frog').map((k,i)=>i%5==4?'mole':i==12?'champ':k):strat=='spin'?['frog','porc','porc','frog','mole','porc','frog','mole','hawk','porc','mole','champ','hawk','mole']:strat=='eco'?['frog','hive','frog','hive','porc','hive','mole','frog','owl','hawk','mole','hive','champ','hawk','frog','mole','champ']:['frog','frog','porc','mole','frog','owl','hawk','mole','hive','frog','hawk','champ','mole','porc','hawk','champ','frog'];
 let pi=0;const log=[];
 const place=k=>{for(const[c,x,y]of cand)if(T.canPlace(x,y)){const t=T.doPlace(k,x,y,0);if(t)return t;}return null};
 const upCost=t=>{const P=[0,1].map(p=>T.TW[t.k].ups[p][t.lv[p]]).map((u,p)=>u?[u.c,p]:null).filter(Boolean);return P};
 const spend=()=>{for(let guard=0;guard<60;guard++){
   const want=plan[pi];const champNeed=G.round>=24&&!G.towers.some(t=>t.k=='champ');
   if(champNeed){if(G.cash>=T.TW.champ.cost){place('champ');continue}
     const ch=null; // still allow cheap upgrades if very rich
     if(G.cash<T.TW.champ.cost)break}
   const N=Math.min(16,2+Math.floor(G.round/2.5));if(want&&G.towers.length<N){if(G.cash>=T.TW[want].cost){if(place(want)){pi++;continue}else{pi++;continue}}else break}
   // upgrade: champ first, then lowest total level, balanced paths
   const ts=[...G.towers].sort((a,b)=>(b.k=='champ')-(a.k=='champ')||(a.lv[0]+a.lv[1])-(b.lv[0]+b.lv[1]));let did=false;
   for(const t of ts){const o=upCost(t).sort((a,b)=>(t.lv[a[1]]-t.lv[b[1]])||a[0]-b[0]);if(o.length&&G.cash>=o[0][0]){T.doUp(t.id,o[0][1]);did=true;break}}
   if(!did){if(want&&G.cash>=T.TW[want].cost&&place(want)){pi++;continue}break}}};
 for(let r=1;r<=maxR&&!G.over;r++){spend();const l0=G.lives,c0=G.cash;T.startRound();let n=0;while(G.inRound&&!G.over&&n<30*600){T.step(1/30);n++}
   log.push([r,l0-G.lives,G.cash,G.towers.length,G.towers.reduce((s,t)=>s+t.lv[0]+t.lv[1],0)]);}
 return {over:G.over,round:G.round,lives:G.lives,towers:G.towers.map(t=>t.k+t.lv.join('')).join(' '),log}},[strat,+maxR]);
const lossy=res.log.filter(l=>l[1]>0).map(l=>'r'+l[0]+':-'+l[1]).join(' ');
console.log(map,'diff'+diff,strat,'| reached',res.round,res.over?'LOST':'ok','lives',res.lives,'| leaks',lossy||'none');
console.log('  cash@10/20/30:',[10,20,30].map(r=>res.log[r-1]&&res.log[r-1][2]).join('/'),'| towers',res.towers);
if(errs.length)console.log('  errors',errs.slice(0,3));await b.close()})();
