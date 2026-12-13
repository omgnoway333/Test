window.claude={use:async n=>{ if(n!=='room')return null;
 const me=Math.random().toString(36).slice(2,10), bc=new BroadcastChannel('room'), peers=new Map(), evs={}, ph=[];
 let mine={};
 const snap=()=>[...peers.entries()].map(([p,pr])=>({peer:p,presence:pr,sameTab:p===me,isMe:p===me,kind:'viewer',guest:false,by:null}));
 const fire=(joined=[],left=[])=>{const s=snap();setTimeout(()=>ph.forEach(f=>f({peers:s,joined:s.filter(x=>joined.includes(x.peer)),left:left.map(p=>({peer:p})),updated:[]})),0)};
 peers.set(me,mine);
 bc.onmessage=e=>{const m=e.data;
  if(m.type==='pres'){const isNew=!peers.has(m.peer);peers.set(m.peer,m.presence);if(isNew)bc.postMessage({type:'pres',peer:me,presence:mine});fire(isNew?[m.peer]:[])}
  if(m.type==='ev')(evs[m.topic]||[]).forEach(f=>f({topic:m.topic,data:JSON.parse(JSON.stringify(m.data)),peer:m.peer,isMe:false,sameTab:false,kind:'viewer'}));
  if(m.type==='bye'){peers.delete(m.peer);fire([],[m.peer])}};
 addEventListener('beforeunload',()=>bc.postMessage({type:'bye',peer:me}));
 return {
  presence:async p=>{mine={...mine};for(const k in p){if(p[k]===null)delete mine[k];else mine[k]=p[k]}peers.set(me,mine);bc.postMessage({type:'pres',peer:me,presence:mine});fire()},
  emit:async(t,d)=>{const len=JSON.stringify(d).length;window.__maxEmit=Math.max(window.__maxEmit||0,len);if(len>4096)throw{code:'invalid_argument'};bc.postMessage({type:'ev',topic:t,data:d,peer:me})},
  on:(t,f)=>{(evs[t]=evs[t]||[]).push(f);return()=>{}},
  onPeers:f=>{ph.push(f);fire([...peers.keys()]);return()=>{}},
  peers:snap,connected:()=>true,onConnection:()=>()=>{}
 }}};
