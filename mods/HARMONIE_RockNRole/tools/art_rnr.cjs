// HARMONIE - ROCK N ROLE: every picture of the mod, drawn from the shapes below.
//   node mods/HARMONIE_RockNRole/tools/art_rnr.cjs      (needs Playwright + Chromium)
// All shapes are our own line drawings; no picture of the wheel mock-up is used.
const fs=require('fs'),path=require('path');
const {chromium}=require('playwright');
const MOD=path.join(__dirname,'..','42'),OUT=path.join(MOD,'media/textures/HARMONIE_RNR'),UI=path.join(MOD,'media/ui');
const jobs=JSON.parse(fs.readFileSync(path.join(__dirname,'rnr_data.json'),'utf8'));
[OUT,UI].forEach(d=>fs.mkdirSync(d,{recursive:true}));
// 24 x 24 line icons (stroke). "|" separates a filled part.
const I={
 Axe:'M6 21 15 7M12 5q4-4 8-1-1 6-6 6zM12 5l3 5',
 Woodwork:'M3 17 14 6l2 2L5 19zM13 5l3-2 5 5-2 3zM5 21h14',
 SmallBlunt:'M4 20 13 11M12 8l4 4M14 4l6 6-3 3-6-6zM3 21l2-2',
 Nimble:'M13 4a2 2 0 1 0 .01 0M12 9l-4 3 3 3-2 6M12 9l4 3 3-1M11 15l4 2 1 4M3 9h3M2 13h3',
 Reloading:'M8 3h8v14l-2 4h-4l-2-4zM8 7h8M10.500 10h3M10.500 13h3',
 Aiming:'M12 5a7 7 0 1 0 .01 0M12 2v6M12 16v6M2 12h6M16 12h6',
 Tracking:'M12 12q-5 1-5 5 0 3 5 2 5 1 5-2 0-4-5-5zM6 8a1.600 2 0 1 0 .01 0M10 4a1.600 2 0 1 0 .01 0M14.500 4a1.600 2 0 1 0 .01 0M18.500 8a1.600 2 0 1 0 .01 0',
 Trapping:'M3 13a9 7 0 0 1 18 0M3 13h18M5 13l1.500 3L8 13l2 3 2-3 2 3 2-3 1.500 3L19 13M12 13v7M9 20h6',
 Tailoring:'M20 4 8 16M20 4l-2 4M8 16q-4 1-4 4 4 0 5-3 1-4 6-3t3 5M17.500 4.500l2 2',
 Butchering:'M3 5h13q3 4 1 8H3zM17 13l4 6M6 8h.01M3 13h14',
 Husbandry:'M6 9Q3 9 3 5q4 0 5 3h8q1-3 5-3 0 4-3 4v4q0 6-6 6t-6-6zM9.500 11h.01M14.500 11h.01M10 16h4',
 Farming:'M12 21V8M12 9q-4 0-4-4 4 0 4 4zM12 9q4 0 4-4-4 0-4 4zM12 15q-4 0-4-4 4 0 4 4zM12 15q4 0 4-4-4 0-4 4zM6 21h12',
 Cooking:'M4 10h16v6q0 4-4 4H8q-4 0-4-4zM2 10h20M8 7q-1-2 0-4M12 7q-1-2 0-4M16 7q-1-2 0-4',
 Fishing:'M3 12q6-7 13 0-7 7-13 0zM16 12l5-4v8zM7 11.500h.01M11 9q2 3 0 6',
 Spear:'M4 20 15 9M13 7l7-4-3 8zM5 16l3 3',
 Carving:'M4 20 14 10M14 10l3-6q4 3 2 7l-5 3zM4 20l3-1M9 19q5 1 10-2',
 FlintKnapping:'M12 3l6 7-3 10-6 1-4-9zM12 3l-1 9 4 8M11 12l-6 0M11 12l7-2',
 PlantScavenging:'M4 20Q4 6 20 4q0 15-13 14M4 20 14 10M9 15v-4M12 12h4',
 Doctor:'M9 3h6v6h6v6h-6v6H9v-6H3V9h6z',
 Sprinting:'M14 4a2 2 0 1 0 .01 0M13 9l-5 1-2 3M13 9l-2 6 4 2 0 4M11 15l-3 4H4M13 9l3 3h4M2 6h5M2 9h3',
 Lightfoot:'M4 13q3 0 4-6h4q0 5 7 6 2 1 2 4H4zM4 17v3h17v-3M8 7V4h4v3',
 Sneak:'M3 10q9-5 18 0 0 8-5 8-3 0-4-3-1 3-4 3-5 0-5-8zM7 11.500q2-1 3 1M17 11.500q-2-1-3 1',
 SmallBlade:'M5 19l4-4M8 12l4 4M10 14 20 3q1 6-7 14M4 20l1 1',
 LongBlade:'M4 20l4-4M6 13l5 5M8.500 15.500 20 3l1 1L9.500 17M3 21l1-1',
 Maintenance:'M14 6q2-4 6-3l-3 3 1 2 3 0q0 4-5 4L7 21l-4-4 9-9q-1-1 2-2z',
 Blacksmith:'M3 8h13q1 3 5 3 0 3-5 3l1 3h1v3H7v-3h1l1-3q-5 0-6-6zM10 4h4',
 MetalWelding:'M12 3q6 0 6 7v5l-3 5H9l-3-5v-5q0-7 6-7zM8.500 9h7v4h-7zM10 17h4',
 Mechanics:'M3 14l2-6h14l2 6v4H3zM7 18v2M17 18v2M3 14h18M7 16h.01M17 16h.01M8 8l1-3h6l1 3',
 Electricity:'M13 2 5 14h6l-1 8 9-13h-7z',
 Glassmaking:'M9 3h6M10 3v6l-5 9q-1 3 2 3h10q3 0 2-3l-5-9V3M7.500 15h9',
 Pottery:'M9 3h6M10 3v3q-5 3-5 8 0 7 7 7t7-7q0-5-5-8V3M6 12h12M6.500 16h11',
 Masonry:'M3 5h18v14H3zM3 9.700h18M3 14.300h18M9 5v4.700M15 5v4.700M6 9.700v4.600M12 9.700v4.600M18 9.700v4.600M9 14.300V19M15 14.300V19',
 Blunt:'M4 21l5-7M9 14q0-8 8-11 4 0 4 4-3 8-11 8M3 20l2 2',
 Strength:'M2 12h2M4 8v8M7 5v14M7 12h10M17 5v14M20 8v8M20 12h2',
 Fitness:'M12 20Q3 14 3 8.500 3 4 7.500 4 10.500 4 12 7q1.500-3 4.500-3Q21 4 21 8.500 21 14 12 20zM4 12h4l2-3 3 6 2-3h5',
 type_P:'M12 3l8 3v6q0 6-8 9-8-3-8-9V6zM8.500 12l2.500 2.500 4.500-5',
 type_A:'M13 2 5 14h6l-1 8 9-13h-7z',
 type_C:'M4 20 14 10M13 5l6 6 2-2-6-6zM11 7l6 6M4 13v7h7',
 type_S:'M3 12l4-4 5 2 5-2 4 4-7 7-2-1-2 1zM8 13l3 3M11 11l4 4',
 tab_tree:'M12 2a10 10 0 1 0 .01 0M12 8a4 4 0 1 0 .01 0M12 2v6M12 16v6M2 12h6M16 12h6',
 tab_active:'M3 3h8v8H3zM13 3h8v8h-8zM3 13h8v8H3zM13 13h8v8h-8z',
 tab_char:'M12 3a4.500 4.500 0 1 0 .01 0M4 21q0-7 8-7t8 7',
 tab_guide:'M12 6Q8 3 3 4v14q5-1 9 2 4-3 9-2V4q-5-1-9 2zM12 6v14',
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
// abilities: 4, 5, 6, 8, 12 corners for level 2, 4, 6, 8, 10
const SIDES=[4,5,6,8,12],TURN=[45,0,0,22.5,15];
const poly=(n,cx,cy,r)=>{const m=[1.16,1.06,1.03,1.01,1][n];return Array.from({length:SIDES[n]},(_,i)=>{const a=(-90+TURN[n]+i*360/SIDES[n])*Math.PI/180;return (cx+r*m*Math.cos(a)).toFixed(2)+','+(cy+(n===1?r*.06:0)+r*m*Math.sin(a)).toFixed(2)}).join(' ')};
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
  b+=`<polygon points="${poly(s,x,y,d/2-.9)}" fill="#0F151E" stroke="${j.hex}" stroke-opacity=".62" stroke-width="1.7" stroke-linejoin="round"/>
  <path d="${I['type_'+j.abilities[s].type[0]]}" transform="translate(${(x-12*k).toFixed(2)} ${(y-12*k).toFixed(2)}) scale(${k.toFixed(3)})" fill="none" stroke="${j.hex}" stroke-opacity=".60" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>`}});
 jobs.forEach((j,i)=>{b+=`<path d="${sector(H-1,H+5,i+.04,i+.96)}" fill="${j.hex}" opacity=".95"/>`});
 b+=`<circle cx="512" cy="512" r="${H-3}" fill="url(#c)" stroke="#C6A56B" stroke-width="2.2"/><circle cx="512" cy="512" r="${H-10}" fill="none" stroke="#C6A56B" stroke-width="1" opacity=".5"/>`;
 for(let i=0;i<66;i++)b+=`<path d="M${pt(H-10,i/2)}L${pt(H-(i%2?14:17),i/2)}" stroke="#C6A56B" stroke-width="1" opacity=".45"/>`;
 return svg(w,b,'0 0 1024 1024');
}
const wheelMini=(cx,cy,R,sw)=>{let b='';const p=(r,t)=>{const a=-Math.PI/2+t*st;return (cx+r*Math.cos(a)).toFixed(2)+' '+(cy+r*Math.sin(a)).toFixed(2)};
 jobs.forEach((j,i)=>{const f=[.95,.72,.86,.62,.80,.9,.68][i%7];b+=`<path d="M${p(R*f,i+.08)}A${R*f} ${R*f} 0 0 1 ${p(R*f,i+.92)}L${p(R*.42,i+.92)}A${R*.42} ${R*.42} 0 0 0 ${p(R*.42,i+.08)}Z" fill="${j.hex}"/>`});
 return b+`<circle cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="#C6A56B" stroke-width="${sw}"/><circle cx="${cx}" cy="${cy}" r="${R*.36}" fill="#0D121B" stroke="#C6A56B" stroke-width="${sw}"/>`};
const up=(cx,cy,k,c)=>`<path d="M${cx} ${cy-k}l${k*.95} ${k}h${-k*.5}v${k*.95}h${-k*.9}v${-k*.95}h${-k*.5}z" fill="${c}"/>`;
const files={
 'wheel_base':[1024,wheel(1024)],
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
for(const k in I)files[k.startsWith('type_')||k.startsWith('tab_')||/^[a-z]/.test(k)?k:'sk_'+k]=[96,svg(96,icon(I[k],'#fff',1.75),'0 0 24 24')];
// a level that is raised (on_) or not (of_), an ability that is open (ab_on_) or not (ab_of_); white parts take the colour in the game
for(let k=1;k<=10;k++){
 files['on_'+k]=[96,svg(96,'<circle cx="48" cy="48" r="46" fill="#fff"/><circle cx="48" cy="48" r="41.500" fill="none" stroke="#000" stroke-width="3" opacity=".22"/>'+roman(k,48,48,96,'#0B1017'))];
 files['of_'+k]=[96,svg(96,'<circle cx="48" cy="48" r="44" fill="#121924" stroke="#fff" stroke-width="5"/>'+roman(k,48,48,96,'#fff'))];
}
for(let n=0;n<5;n++)for(const t of 'PACS'){
 const mark=c=>`<path d="${I['type_'+t]}" transform="translate(24 24) scale(2)" fill="none" stroke="${c}" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"/>`;
 files['ab_on_'+(n+1)+t]=[96,svg(96,`<polygon points="${poly(n,48,48,43)}" fill="#fff" stroke="#fff" stroke-width="3" stroke-linejoin="round"/><polygon points="${poly(n,48,48,38)}" fill="none" stroke="#000" stroke-width="3" opacity=".22" stroke-linejoin="round"/>${mark('#0B1017')}`)];
 files['ab_of_'+(n+1)+t]=[96,svg(96,`<polygon points="${poly(n,48,48,41)}" fill="#0F151E" stroke="#fff" stroke-width="5" stroke-linejoin="round"/>${mark('#fff')}`)];
}
// small twins, drawn small on purpose: the game does not smooth a picture it shrinks a lot
for(const k of Object.keys(files))if(/^(sk_|type_|on_|of_|ab_|cap|ring|disc|badge|glow|check|lock)/.test(k))files[k+'_s']=[32,files[k][1].replace('width="96" height="96"','width="32" height="32"').replace('width="64" height="64"','width="32" height="32"').replace(/viewBox="0 0 32 32"/,'viewBox="0 0 96 96"')];
const poster=w=>svg(w,`<defs><linearGradient id="p" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#17202C"/><stop offset="1" stop-color="#0A0E14"/></linearGradient></defs>
 <rect width="512" height="512" fill="url(#p)"/><rect x="8" y="8" width="496" height="496" fill="none" stroke="#C6A56B" stroke-width="3"/>${wheelMini(256,206,164,4)}${up(256,200,38,'#FFF4DD')}
 <text x="256" y="428" text-anchor="middle" font-family="Loma,Arial" font-weight="700" font-size="50" fill="#F2F4F8" letter-spacing="2">ROCK N ROLE</text>
 <text x="256" y="470" text-anchor="middle" font-family="Loma,Arial" font-weight="700" font-size="25" fill="#FCBF57" letter-spacing="9">HARMONIE</text>`,'0 0 512 512');
(async()=>{
 const b=await chromium.launch(),p=await b.newPage({deviceScaleFactor:1});
 async function shot(s,w,file){await p.setViewportSize({width:w,height:w});await p.setContent(`<style>*{margin:0}svg{display:block}</style>${s}`);await p.screenshot({path:file,omitBackground:true,clip:{x:0,y:0,width:w,height:w}})}
 for(const k in files)await shot(files[k][1],files[k][0],path.join(OUT,k+'.png'));
 await shot(poster(512),512,path.join(MOD,'poster.png'));
 await shot(svg(128,`<circle cx="64" cy="64" r="62" fill="#0D121B"/>${wheelMini(64,64,58,3)}${up(64,61,15,'#FFF4DD')}`),128,path.join(MOD,'icon.png'));
 // the remedy: a clay cup with herbs, seen as an inventory icon
 await shot(svg(32,`<path d="M7 13h18l-2 13q-7 4-14 0z" fill="#B9793F" stroke="#5E3618" stroke-width="1.500"/><path d="M9 17h14" stroke="#E9B77B" stroke-width="1.500"/><ellipse cx="16" cy="13" rx="9" ry="3" fill="#4E7A35" stroke="#5E3618" stroke-width="1.500"/><path d="M16 12Q12 7 15 3q5 3 1 9M18 12q2-6 7-6-1 6-7 6" fill="#7FCB52" stroke="#2F5A1E" stroke-width="1.200" stroke-linejoin="round"/>`),32,path.join(MOD,'media/textures/Item_RNR_HerbRemedy.png'));
 await shot(svg(64,`${wheelMini(32,32,30,2.4)}${up(32,31,8,'#FFF4DD')}`),64,path.join(UI,'HARMONIE_H_rnr.png'));
 await b.close();console.log('pictures:',Object.keys(files).length+3);
})();
