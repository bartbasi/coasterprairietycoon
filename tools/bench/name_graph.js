// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Which scripts load because a script names a class. Node script. Usage:
//   node tools/bench/name_graph.js <repo root> <start res:// script> <mode> [args]
// modes: cuts, front <script>, order <outfile>, path <from> <to>, edges <script>,
//   greedy <script,script> <target size>, without <scripts> <from>><to>,...
// It counts a class_name written in code (not in a comment or a string) as a load.
const fs=require('fs'),path=require('path');
const root=process.argv[2];
const start=process.argv[3]||'res://src/app/main.gd';
function walk(d,out){for(const e of fs.readdirSync(d,{withFileTypes:true})){const p=path.join(d,e.name);if(e.isDirectory())walk(p,out);else if(e.name.endsWith('.gd'))out.push(p);}return out;}
const files=['src','shaders','scenes'].filter(d=>fs.existsSync(path.join(root,d))).flatMap(d=>walk(path.join(root,d),[]));
const res=f=>'res://'+path.relative(root,f).split(path.sep).join('/');
const src={},cls={};
for(const f of files){let t=fs.readFileSync(f,'utf8');src[res(f)]=t;const m=t.match(/^class_name\s+(\w+)/m);if(m)cls[m[1]]=res(f);}
const names=Object.keys(cls);
const re=new RegExp('\\b('+names.join('|')+')\\b','g');
const edges={};
for(const [f,t] of Object.entries(src)){
  const code=t.split('\n').map(l=>{const i=l.indexOf('#');return i>=0?l.slice(0,i):l;}).join('\n').replace(/"(?:[^"\\\n]|\\.)*"/g,'""');
  const deps=new Set();
  let m;re.lastIndex=0;while((m=re.exec(code))){const d=cls[m[1]];if(d&&d!==f)deps.add(d);}
  // preload and const preload paths from original text (strings kept)
  const pr=/preload\(\s*"(res:\/\/[^"]+\.gd)"\s*\)/g;while((m=pr.exec(t))){if(src[m[1]])deps.add(m[1]);}
  edges[f]=[...deps];
}
// extends "res://..." 
for(const [f,t] of Object.entries(src)){const m=t.match(/^extends\s+"(res:\/\/[^"]+)"/m);if(m&&src[m[1]])edges[f].push(m[1]);}
function closure(s,skip){const seen=new Set([s]);const q=[s];while(q.length){const x=q.pop();for(const d of edges[x]||[]){if(skip&&skip.has(d))continue;if(!seen.has(d)){seen.add(d);q.push(d);}}}return seen;}
const all=closure(start);
const lines=f=>src[f]?src[f].split('\n').length:0;
let total=0;for(const f of all)total+=lines(f);
console.log('scripts total',files.length,'lines',files.reduce((a,f)=>a+lines(res(f)),0));
console.log('closure from',start,':',all.size,'scripts',total,'lines');
const shell='res://src/ui/ui_app_shell.gd';
if(process.argv[4]==='cuts'){
 // for each direct dep of start-closure root edges, how many scripts are unique to it
 const root0=process.argv[5]||shell;
 const direct=edges[root0];
 const rows=[];
 for(const d of direct){const without=closure(root0,new Set([d]));const lost=[...closure(root0)].filter(x=>!without.has(x));rows.push([d,lost.length,lost.reduce((a,f)=>a+lines(f),0)]);}
 rows.sort((a,b)=>b[1]-a[1]);
 for(const r of rows.slice(0,25))console.log(r[1].toString().padStart(4),r[2].toString().padStart(6),r[0]);
}
if(process.argv[4]==='front'){
 const set=closure(process.argv[5]);console.log(process.argv[5],set.size,[...set].reduce((a,f)=>a+lines(f),0));
}
if(process.argv[4]==='order'){
 const seen=new Set(),out=[];
 function dfs(x){if(seen.has(x))return;seen.add(x);for(const d of (edges[x]||[]).slice().sort())dfs(d);out.push(x);}
 for(const f of Object.keys(src).sort())dfs(f);
 fs.writeFileSync(process.argv[5],out.join('\n')+'\n');
 console.log('order written',out.length);
}
if(process.argv[4]==='path'){
 const from=process.argv[5],to=process.argv[6];
 const prev={[from]:null};const q=[from];
 while(q.length){const x=q.shift();if(x===to)break;for(const d of edges[x]||[]){if(!(d in prev)){prev[d]=x;q.push(d);}}}
 if(!(to in prev)){console.log('no path');}else{const p=[];for(let x=to;x;x=prev[x])p.push(x);console.log(p.reverse().map(s=>s.replace('res://src/','')).join('\n -> '));}
}
if(process.argv[4]==='edges'){console.log((edges[process.argv[5]]||[]).map(s=>s.replace('res://src/','')).join('\n'));}
if(process.argv[4]==='greedy'){
 const starts=process.argv[5].split(',');const target=+process.argv[6]||15;
 const cut=new Set();
 const key=(a,b)=>a+'>'+b;
 function clo(){const seen=new Set(starts);const q=[...starts];while(q.length){const x=q.pop();for(const d of edges[x]||[]){if(cut.has(key(x,d)))continue;if(!seen.has(d)){seen.add(d);q.push(d);}}}return seen;}
 let cur=clo();console.log('start',cur.size,'scripts');
 let n=0;
 while(cur.size>target&&n<40){
  let best=null,bestSize=cur.size;
  for(const u of cur){for(const v of edges[u]||[]){if(cut.has(key(u,v)))continue;if(starts.includes(v))continue;cut.add(key(u,v));const s=clo().size;cut.delete(key(u,v));if(s<bestSize){bestSize=s;best=[u,v];}}}
  if(!best){console.log('no further cut helps');break;}
  cut.add(key(best[0],best[1]));cur=clo();n++;
  console.log('cut',best[0].replace('res://src/',''),'->',best[1].replace('res://src/',''),'=> closure',cur.size,[...cur].reduce((a,f)=>a+lines(f),0),'lines');
 }
 console.log('remaining closure:');console.log([...cur].map(s=>s.replace('res://src/','')).join(' '));
}
if(process.argv[4]==='without'){
 const starts=process.argv[5].split(',');const cuts=new Set(process.argv[6].split(','));
 const seen=new Set(starts);const q=[...starts];while(q.length){const x=q.pop();for(const d of edges[x]||[]){if(cuts.has(x+'>'+d))continue;if(!seen.has(d)){seen.add(d);q.push(d);}}}
 console.log('closure',seen.size,[...seen].reduce((a,f)=>a+lines(f),0),'lines');console.log([...seen].map(s=>s.replace('res://src/','')).join(' '));
}
if(process.argv[4]==='mincut'){
 // mincut <sources comma> <sinks comma> [cutsAlready comma of u>v]: the fewest edges whose removal
 // stops every source reaching every sink (unit capacities, Ford-Fulkerson). Prints those edges.
 const S='__S',T='__T';
 const cap=new Map();const adj=new Map();
 const add=(u,v,c)=>{const k=u+'|'+v;cap.set(k,(cap.get(k)||0)+c);if(!cap.has(v+'|'+u))cap.set(v+'|'+u,0);(adj.get(u)||adj.set(u,[]).get(u)).push(v);(adj.get(v)||adj.set(v,[]).get(v)).push(u);};
 const sinks=new Set(process.argv[6].split(','));
 for(const [u,ds] of Object.entries(edges)){for(const d of ds){add(u,d,1);}}
 for(const s of process.argv[5].split(','))add(S,s,1e9);
 for(const t of sinks)add(t,T,1e9);
 let flow=0;
 for(;;){const prev=new Map([[S,null]]);const q=[S];while(q.length&&!prev.has(T)){const u=q.shift();for(const v of adj.get(u)||[]){if(!prev.has(v)&&cap.get(u+'|'+v)>0){prev.set(v,u);q.push(v);}}}
  if(!prev.has(T))break;let v=T;while(prev.get(v)!==null){const u=prev.get(v);cap.set(u+'|'+v,cap.get(u+'|'+v)-1);cap.set(v+'|'+u,cap.get(v+'|'+u)+1);v=u;}flow++;if(flow>500)break;}
 // reachable from S in residual
 const seen=new Set([S]);const q=[S];while(q.length){const u=q.pop();for(const v of adj.get(u)||[]){if(!seen.has(v)&&cap.get(u+'|'+v)>0){seen.add(v);q.push(v);}}}
 console.log('min cut edges:',flow);
 for(const [u,ds] of Object.entries(edges))for(const d of ds)if(seen.has(u)&&!seen.has(d))console.log(' ',u.replace('res://src/',''),'->',d.replace('res://src/',''));
}
