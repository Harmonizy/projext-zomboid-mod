// HARMONIE - ROCK N ROLE: every picture of the mod, drawn from the shapes below.
//   node mods/HARMONIE_RockNRole/tools/art_rnr.cjs      (needs Playwright + Chromium)
// All shapes are our own line drawings; no picture of the wheel mock-up is used.
const fs=require('fs'),path=require('path');
const {chromium}=require('playwright');
const MOD=path.join(__dirname,'..','42'),OUT=path.join(MOD,'media/textures/HARMONIE_RNR'),UI=path.join(MOD,'media/ui');
const SK=require('./skills_rnr.cjs');      // the symbols of the skills
const jobs=JSON.parse(fs.readFileSync(path.join(__dirname,'rnr_data.json'),'utf8'));
[OUT,UI].forEach(d=>fs.mkdirSync(d,{recursive:true}));
// 24 x 24 line icons (stroke). "|" separates a filled part.
const I={
 type_P:'M12 3l8 3v6q0 6-8 9-8-3-8-9V6zM8.500 12l2.500 2.500 4.500-5',
 type_A:'M13 2 5 14h6l-1 8 9-13h-7z',
 type_U:'M12 2.500l2.800 6.300 6.700.700-5 4.600 1.400 6.700L12 17.300l-5.900 3.500 1.400-6.700-5-4.600 6.700-.700z',
 type_C:'M4 20 14 10M13 5l6 6 2-2-6-6zM11 7l6 6M4 13v7h7',
 type_S:'M3 12l4-4 5 2 5-2 4 4-7 7-2-1-2 1zM8 13l3 3M11 11l4 4',
 tab_tree:'M12 2a10 10 0 1 0 .01 0M12 8a4 4 0 1 0 .01 0M12 2v6M12 16v6M2 12h6M16 12h6',
 tab_active:'M3 3h8v8H3zM13 3h8v8h-8zM3 13h8v8H3zM13 13h8v8h-8z',
 tab_char:'M12 3a4.500 4.500 0 1 0 .01 0M4 21q0-7 8-7t8 7',
 tab_trade:'M3 8h15M14 4l4 4-4 4M21 16H6M10 12l-4 4 4 4',
 tab_guide:'M12 6Q8 3 3 4v14q5-1 9 2 4-3 9-2V4q-5-1-9 2zM12 6v14',
 tab_balance:'M12 3v17M7 20h10M4 7h16M4 7l-2.500 7q2.500 3 5 0zM20 7l-2.500 7q2.500 3 5 0z',
 tab_debug:'M8 8h8v7q0 5-4 5t-4-5zM9 8q0-4 3-4t3 4M4 6l4 4M20 6l-4 4M3 13h5M16 13h5M4 20l4-4M20 20l-4-4M12 8v12',
 close:'M5 5l14 14M19 5 5 19',refresh:'M20 5v5h-5M4 19v-5h5M19 10a8 8 0 0 0-14-3M5 14a8 8 0 0 0 14 3',
 pin:'M9 3h6l-1 6 4 4H6l4-4zM12 13v8',check:'M4 12.500l5 5L20 6',lock:'M6 11h12v9H6zM8 11V7.500q0-4 4-4t4 4V11M12 14.500v2.500',
 left:'M15 4l-8 8 8 8',plus:'M12 5v14M5 12h14',minus:'M5 12h14',fit:'M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5',aim:'M12 4a8 8 0 1 0 .01 0M12 2v5M12 17v5M2 12h5M17 12h5M12 11.500v1',right:'M9 4l8 8-8 8',up:'M12 20V5M5 11l7-7 7 7',
};
const svg=(w,body,vb)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${w}" viewBox="${vb||`0 0 ${w} ${w}`}">${body}</svg>`;
const icon=(d,c='#fff',sw=1.7)=>`<path d="${d}" fill="none" stroke="${c}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"/>`;
const N=33,st=2*Math.PI/N;
const pt=(r,t)=>{const a=-Math.PI/2+t*st;return (512+r*Math.cos(a)).toFixed(2)+' '+(512+r*Math.sin(a)).toFixed(2)};
const sector=(r,R,i,j)=>`M${pt(R,i)}A${R} ${R} 0 0 1 ${pt(R,j)}L${pt(r,j)}A${r} ${r} 0 0 0 ${pt(r,i)}Z`;
// places as parts of the wheel's radius (512 here): shared with the game's code through RNR_Data.lua
const Q=JSON.parse(fs.readFileSync(path.join(__dirname,'rnr_wheel.json'),'utf8'));
const rl=k=>512*(Q.first+(k-1)*Q.step);           // level 1-10 on its line; an ability sits half a step further out
const xy=(r,t)=>{const a=-Math.PI/2+t*st;return [512+r*Math.cos(a),512+r*Math.sin(a)]};
// the level symbols I-X, drawn as strokes in a box around 0,0
const GLYPH={I:[.34,['M.17 0V1']],V:[.80,['M.05 0L.40 1L.75 0']],X:[.80,['M.07 0L.73 1','M.73 0L.07 1']]};
const ROMAN=['I','II','III','IV','V','VI','VII','VIII','IX','X'];
function roman(k,cx,cy,d,c,o=1){
 const t=ROMAN[k-1],w=[...t].reduce((n,g)=>n+GLYPH[g][0],0),h=Math.min(d*.46,d*.70/w);let x=cx-w*h/2,b='';
 for(const g of t){b+=GLYPH[g][1].map(p=>`<path d="${p}" transform="translate(${x.toFixed(2)} ${(cy-h/2).toFixed(2)}) scale(${h.toFixed(3)})"/>`).join('');x+=GLYPH[g][0]*h}
 return `<g fill="none" stroke="${c}" stroke-opacity="${o}" stroke-width=".15" stroke-linecap="round" stroke-linejoin="round">${b}</g>`;
}
// the pictures of the abilities come from tools/abilities_rnr.py (run it first)
const pixel=(id,n)=>'data:image/png;base64,'+fs.readFileSync(path.join(OUT,`a_${id}_${n}.png`)).toString('base64');
const mix=(a,b)=>'#'+[1,3,5].map(i=>Math.round((parseInt(a.slice(i,i+2),16)+parseInt(b.slice(i,i+2),16))/2).toString(16).padStart(2,'0')).join('');
// the wheel at rest: nothing raised, nothing open. What is raised is drawn over it by the game.
function wheel(w){
 let b=`<defs><radialGradient id="g"><stop offset="0" stop-color="#0B0F15"/><stop offset=".62" stop-color="#10161F"/><stop offset="1" stop-color="#0D121B"/></radialGradient>
 <radialGradient id="c"><stop offset="0" stop-color="#1A222E"/><stop offset="1" stop-color="#0B1017"/></radialGradient></defs>
 <circle cx="512" cy="512" r="508" fill="url(#g)"/><circle cx="512" cy="512" r="507" fill="none" stroke="#39465B" stroke-width="2"/>`;
 const H=Q.hub*512,E=Q.rim*512;
 for(let i=0;i<N*5;i++)b+=`<path d="M${pt(i%5?500:494,i/5)}L${pt(506,i/5)}" stroke="#39465B" stroke-width="${i%5?1.2:2}"/>`;
 jobs.forEach((j,i)=>{b+=`<path d="${sector(H,E,i,i+1)}" fill="${j.hex}" opacity=".085"/>`});
 // the two arms of every ability
 jobs.forEach((j,i)=>{for(let s=1;s<=5;s++){const p=xy(rl(2*s+.5),i+.5);for(const t of [i,i+1]){const q=xy(rl(2*s),t);b+=`<path d="M${q.map(v=>v.toFixed(2))}L${p.map(v=>v.toFixed(2))}" stroke="${j.hex}" stroke-width="1.3" opacity=".34"/>`}}});
 for(let i=0;i<N;i++)b+=`<path d="M${pt(H,i)}L${pt(Q.icon*512,i)}" stroke="#5B677B" stroke-width="2.4"/>`;
 for(let i=0;i<N;i++){const c=mix(jobs[i].hex,jobs[(i+N-1)%N].hex);for(let k=1;k<=10;k++){const [x,y]=xy(rl(k),i),d=Q.node[k-1]*512;
  b+=`<circle cx="${x.toFixed(2)}" cy="${y.toFixed(2)}" r="${(d/2-.8).toFixed(2)}" fill="#121924" stroke="#66738A" stroke-width="1.6"/>`+roman(k,x,y,d,'#8794AA')}}
 jobs.forEach((j,i)=>{for(let s=0;s<5;s++){const [x,y]=xy(rl(2*s+2.5),i+.5),d=Q.abil[s]*512,k=d*.50/24;
  const e=d*1.16;b+=`<image href="${pixel(j.id,s+1)}" x="${(x-e/2).toFixed(2)}" y="${(y-e/2).toFixed(2)}" width="${e.toFixed(2)}" height="${e.toFixed(2)}" opacity=".58"/>`}});
 jobs.forEach((j,i)=>{b+=`<path d="${sector(H-1,H+5,i+.04,i+.96)}" fill="${j.hex}" opacity=".95"/>`});
 b+=`<circle cx="512" cy="512" r="${H-3}" fill="url(#c)" stroke="#C6A56B" stroke-width="2.2"/><circle cx="512" cy="512" r="${H-10}" fill="none" stroke="#C6A56B" stroke-width="1" opacity=".5"/>`;
 for(let i=0;i<66;i++)b+=`<path d="M${pt(H-10,i/2)}L${pt(H-(i%2?14:17),i/2)}" stroke="#C6A56B" stroke-width="1" opacity=".45"/>`;
 return svg(w,b,'0 0 1024 1024');
}
// the empty circle for the skills of another mod: ground, rim and middle; its lines are drawn by the game
function wheelOwn(w){
 let b=`<defs><radialGradient id="g"><stop offset="0" stop-color="#0B0F15"/><stop offset=".62" stop-color="#121A26"/><stop offset="1" stop-color="#0D121B"/></radialGradient></defs>
 <circle cx="512" cy="512" r="508" fill="url(#g)"/><circle cx="512" cy="512" r="507" fill="none" stroke="#39465B" stroke-width="2"/><circle cx="512" cy="512" r="497" fill="none" stroke="#C6A56B" stroke-width="1.5" opacity=".45"/>`;
 for(const r of [.40,.60,.78])b+=`<circle cx="512" cy="512" r="${r*512}" fill="none" stroke="#39465B" stroke-width="1.2" stroke-dasharray="3 11"/>`;
 for(let i=0;i<120;i++){const a=i*Math.PI/60,k=i%10?502:492;b+=`<path d="M${512+k*Math.cos(a)} ${512+k*Math.sin(a)}L${512+507*Math.cos(a)} ${512+507*Math.sin(a)}" stroke="#39465B" stroke-width="${i%10?1.2:2.4}"/>`}
 const H=.17*512;b+=`<circle cx="512" cy="512" r="${H}" fill="#121924" stroke="#C6A56B" stroke-width="3"/><circle cx="512" cy="512" r="${H-8}" fill="none" stroke="#C6A56B" stroke-width="1" opacity=".5"/>`;
 return svg(w,b,'0 0 1024 1024');
}
const wheelMini=(cx,cy,R,sw)=>{let b='';const p=(r,t)=>{const a=-Math.PI/2+t*st;return (cx+r*Math.cos(a)).toFixed(2)+' '+(cy+r*Math.sin(a)).toFixed(2)};
 jobs.forEach((j,i)=>{const f=[.95,.72,.86,.62,.80,.9,.68][i%7];b+=`<path d="M${p(R*f,i+.08)}A${R*f} ${R*f} 0 0 1 ${p(R*f,i+.92)}L${p(R*.42,i+.92)}A${R*.42} ${R*.42} 0 0 0 ${p(R*.42,i+.08)}Z" fill="${j.hex}"/>`});
 return b+`<circle cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="#C6A56B" stroke-width="${sw}"/><circle cx="${cx}" cy="${cy}" r="${R*.36}" fill="#0D121B" stroke="#C6A56B" stroke-width="${sw}"/>`};
const up=(cx,cy,k,c)=>`<path d="M${cx} ${cy-k}l${k*.95} ${k}h${-k*.5}v${k*.95}h${-k*.9}v${-k*.95}h${-k*.5}z" fill="${c}"/>`;
const files={
 'wheel_base':[1024,wheel(1024)],
 'wheel_own':[1024,wheelOwn(1024)],
 'wheel_big':[2048,wheel(2048)],
 // a lit line: a bright core and a soft halo across the height
 'line':[32,svg(32,`<defs><linearGradient id="l" x1="0" y1="0" x2="0" y2="1">${[[0,0],[.18,.06],[.32,.20],[.40,.42],[.435,1],[.565,1],[.60,.42],[.68,.20],[.82,.06],[1,0]].map(([o,a])=>`<stop offset="${o}" stop-color="#fff" stop-opacity="${a}"/>`).join('')}</linearGradient></defs><rect width="32" height="32" fill="url(#l)"/>`)],
 'glow':[96,svg(96,`<defs><radialGradient id="w"><stop offset=".30" stop-color="#fff" stop-opacity=".95"/><stop offset=".58" stop-color="#fff" stop-opacity=".40"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><circle cx="48" cy="48" r="48" fill="url(#w)"/>`)],
 'cap':[96,svg(96,'<circle cx="48" cy="48" r="44" fill="#121924" stroke="#fff" stroke-width="5"/>')],
 'disc':[96,svg(96,'<circle cx="48" cy="48" r="45" fill="#fff"/>')],
 'ring':[96,svg(96,'<circle cx="48" cy="48" r="43.500" fill="none" stroke="#fff" stroke-width="5"/>')],
 'badge':[64,svg(64,'<circle cx="32" cy="32" r="30" fill="#fff"/><circle cx="32" cy="32" r="28.500" fill="none" stroke="#000" stroke-width="3" opacity=".35"/>')],
 'float':[96,svg(96,`<circle cx="48" cy="48" r="46" fill="#0D121B"/>${wheelMini(48,48,43,3)}${up(48,46,11,'#FFF4DD')}`)],
 'logo':[96,svg(96,`${wheelMini(48,48,45,2.5)}${up(48,46,11,'#FFF4DD')}`)],
};
for(const k in I)if(!/^type_[PACS]$/.test(k))files[k]=[96,svg(96,icon(I[k],'#fff',1.75),'0 0 24 24')];
// cut to the round frame: what is square may reach under it, never over it
for(const k in SK)SK[k]=`<clipPath id="r"><circle cx="24" cy="24" r="24.2"/></clipPath><g clip-path="url(#r)">${SK[k]}</g>`;
for(const k in SK)files['sk_'+k]=[128,svg(128,SK[k],'0 0 48 48')];
// a level that is raised (on_) or not (of_); white parts take the colour in the game
for(let k=1;k<=10;k++){
 files['on_'+k]=[96,svg(96,'<circle cx="48" cy="48" r="46" fill="#fff"/><circle cx="48" cy="48" r="41.500" fill="none" stroke="#000" stroke-width="3" opacity=".22"/>'+roman(k,48,48,96,'#0B1017'))];
 files['of_'+k]=[96,svg(96,'<circle cx="48" cy="48" r="44" fill="#121924" stroke="#fff" stroke-width="5"/>'+roman(k,48,48,96,'#fff'))];
}
// small twins, drawn small on purpose: the game does not smooth a picture it shrinks a lot
for(const k of Object.keys(files))if(/^(sk_|type_|on_|of_|cap|ring|disc|badge|glow|check|lock)/.test(k))files[k+'_s']=[32,files[k][1].replace('width="96" height="96"','width="32" height="32"').replace('width="64" height="64"','width="32" height="32"').replace(/viewBox="0 0 32 32"/,'viewBox="0 0 96 96"')];
for(const k in SK)files['sk_'+k+'_s']=[40,svg(40,SK[k],'0 0 48 48')];
const poster=w=>svg(w,`<defs><linearGradient id="p" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#17202C"/><stop offset="1" stop-color="#0A0E14"/></linearGradient></defs>
 <rect width="512" height="512" fill="url(#p)"/><rect x="8" y="8" width="496" height="496" fill="none" stroke="#C6A56B" stroke-width="3"/>${wheelMini(256,206,164,4)}${up(256,200,38,'#FFF4DD')}
 <text x="256" y="428" text-anchor="middle" font-family="Loma,Arial" font-weight="700" font-size="50" fill="#F2F4F8" letter-spacing="2">ROCK N ROLE</text>
 <text x="256" y="470" text-anchor="middle" font-family="Loma,Arial" font-weight="700" font-size="25" fill="#FCBF57" letter-spacing="9">HARMONIE</text>`,'0 0 512 512');
(async()=>{
 const b=await chromium.launch(),p=await b.newPage({deviceScaleFactor:1});
 async function shot(s,w,file){await p.setViewportSize({width:w,height:w});await p.setContent(`<style>*{margin:0}svg{display:block}</style>${s}`);await p.screenshot({path:file,omitBackground:true,clip:{x:0,y:0,width:w,height:w}})}
 // node art_rnr.cjs tab_balance = only that picture, sk_* = all that begin so
 const only=process.argv[2];if(only){for(const k in files)if(k===only||only.endsWith('*')&&k.startsWith(only.slice(0,-1)))await shot(files[k][1],files[k][0],path.join(OUT,k+'.png'));await b.close();return}
 for(const k in files)await shot(files[k][1],files[k][0],path.join(OUT,k+'.png'));
 await shot(poster(512),512,path.join(MOD,'poster.png'));
 await shot(svg(128,`<circle cx="64" cy="64" r="62" fill="#0D121B"/>${wheelMini(64,64,58,3)}${up(64,61,15,'#FFF4DD')}`),128,path.join(MOD,'icon.png'));
 // the remedy: a clay cup with herbs, seen as an inventory icon
 await shot(svg(32,`<path d="M7 13h18l-2 13q-7 4-14 0z" fill="#B9793F" stroke="#5E3618" stroke-width="1.500"/><path d="M9 17h14" stroke="#E9B77B" stroke-width="1.500"/><ellipse cx="16" cy="13" rx="9" ry="3" fill="#4E7A35" stroke="#5E3618" stroke-width="1.500"/><path d="M16 12Q12 7 15 3q5 3 1 9M18 12q2-6 7-6-1 6-7 6" fill="#7FCB52" stroke="#2F5A1E" stroke-width="1.200" stroke-linejoin="round"/>`),32,path.join(MOD,'media/textures/Item_RNR_HerbRemedy.png'));
 await shot(svg(64,`${wheelMini(32,32,30,2.4)}${up(32,31,8,'#FFF4DD')}`),64,path.join(UI,'HARMONIE_H_rnr.png'));
 await b.close();console.log('pictures:',Object.keys(files).length+3);
})();
