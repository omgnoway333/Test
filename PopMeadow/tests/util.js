// Shared helpers for the Playwright checks. Screenshots go to tests/out/ (git-ignored).
const fs=require('fs'),path=require('path'),os=require('os'),http=require('http'),{pathToFileURL}=require('url');
const ROOT=path.join(__dirname,'..'),OUT=path.join(__dirname,'out');fs.mkdirSync(OUT,{recursive:true});
// test.html = index.html plus a window.__T hook exposing game internals to the checks.
function buildTest(){
 const s=fs.readFileSync(path.join(ROOT,'index.html'),'utf8'),i=s.lastIndexOf('}\n</script>');
 if(i<0)throw new Error('could not find the end of the game script');
 const hook="window.__T={applyTw,get G(){return G},step,startRound,deploySC,rbe,wave,sel,checkIntro,serial,load,MUS,SND,sfx,lastS,addTower,canPlace,draw,drawBg,spawnB,doPlace,doUp,TW,at,get LEN(){return LEN},garageIncome};\n";
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'gppop-')),f=path.join(dir,'test.html');
 fs.writeFileSync(f,s.slice(0,i)+hook+s.slice(i));return pathToFileURL(f).href;
}
// Co-op needs a real origin (BroadcastChannel is per-origin), so serve the folder over http.
function serve(){return new Promise(res=>{const srv=http.createServer((q,r)=>{
 const f=path.join(ROOT,decodeURIComponent(q.url.split('?')[0]).replace(/^\/+/,'')||'index.html');
 if(!f.startsWith(ROOT)||!fs.existsSync(f)){r.writeHead(404);return r.end()}
 r.writeHead(200,{'content-type':f.endsWith('.html')?'text/html':'application/javascript'});fs.createReadStream(f).pipe(r)});
 srv.listen(0,'127.0.0.1',()=>{srv.unref();res('http://127.0.0.1:'+srv.address().port+'/index.html')})})}
module.exports={index:pathToFileURL(path.join(ROOT,'index.html')).href,get test(){return this._t||(this._t=buildTest())},serve,out:n=>path.join(OUT,n),mock:fs.readFileSync(path.join(__dirname,'mock.js'),'utf8')};
