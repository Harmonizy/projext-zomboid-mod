// The symbols of the 35 skills: our own line drawings in a 48 x 48 box, each
// one as large as the round frame around it (a circle of 22 around 24, 24).
// White here; the game gives them the colour of their place on the wheel.
//   b = a body: its outline on a dim ground, so it covers what lies behind it
//   l = lines only, t = thin lines (details), d = dots
const S='stroke="#fff" stroke-linecap="round" stroke-linejoin="round"';
const b=p=>`<path d="${p}" fill="#3a4250" ${S} stroke-width="2.5"/>`;
const l=p=>`<path d="${p}" fill="none" ${S} stroke-width="2.5"/>`;
const t=p=>`<path d="${p}" fill="none" ${S} stroke-width="1.7"/>`;
const d=(...q)=>q.map(([x,y,r])=>`<circle cx="${x}" cy="${y}" r="${r||1.8}" fill="#fff"/>`).join('');
const c=(x,y,r)=>b(`M${x-r} ${y}a${r} ${r} 0 1 0 ${2*r} 0a${r} ${r} 0 1 0 ${-2*r} 0z`);
const o=(x,y,r)=>l(`M${x-r} ${y}a${r} ${r} 0 1 0 ${2*r} 0a${r} ${r} 0 1 0 ${-2*r} 0z`);
const rot=(a,s)=>`<g transform="rotate(${a} 24 24)">${s}</g>`;
module.exports={
 // a felling axe
 Axe:rot(38,b('M22 3h4.500v42q-2.200 1.500-4.500 0z')+b('M20 8h9v12h-9Q13 20 7 27 1 14 7 1 13 8 20 8z')+t('M10 6q-3.500 8 0 16')),
 // a hand saw
 Woodwork:rot(-38,b('M2 19 32 15v17l-3-2.500-3 2-3-2.800-3 1.800-3-2.800-3 1.600-3-2.600-3 1.400L2 25z')+b('M31 13h9q6 0 6 6v10q0 6-6 6h-9z')+t('M36 19h3.500q1.500 0 1.500 1.500v7q0 1.500-1.500 1.500H36z')),
 // a claw hammer
 SmallBlunt:rot(38,b('M21 16h6l1 28q-4 2-8 0z')+b('M10 5h8q3 2 6 2h6q8 0 13 9-6-4-13-3l-3 4h-7l-2-3h-8z')+t('M14 5v9')),
 // two soles and the turn between them
 Nimble:b('M15 10q6-1 6 7 0 5-2 9h-7q-3-5-3-9 0-6 6-7z')+b('M12 30h7q1 7-3.500 7T12 30z')+b('M33 11q-6-1-6 7 0 5 2 9h7q3-5 3-9 0-6-6-7z')+b('M36 31h-7q-1 7 3.500 7t3.500-7z')+t('M10 7Q24-2 38 7M38 7l-1-5M38 7l-5 1M38 42q-14 8-28 0M10 42l1 5M10 42l5-1'),
 // a magazine with its rounds
 Reloading:rot(14,b('M16 14V8q0-4 3-6 3 2 3 6v6zM24 14V8q0-4 3-6 3 2 3 6v6z')+b('M13 14h20l2 28q-10 5-20 1z')+t('M19 20h9M19.500 26h9M20 32h9')+l('M12 45q12 5 25-1')),
 // the picture in a scope
 Aiming:o(24,24,20)+o(24,24,9)+l('M24 2v13M24 33v13M2 24h13M33 24h13')+t('M20 8h8M20 40h8M8 20v8M40 20v8')+d([24,24,2.4]),
 // a paw
 Tracking:b('M24 23q8 0 12 10 3 9-5 9-4 0-7-2-3 2-7 2-8 0-5-9 4-10 12-10z')+b('M8 17q4-1 5.500 4.500T11 28q-4 1-5.500-4.500T8 17zM40 17q-4-1-5.500 4.500T37 28q4 1 5.500-4.500T40 17z')+b('M18 5q4 0 4 6.500T18 18q-4 0-4-6.500T18 5zM30 5q-4 0-4 6.500T30 18q4 0 4-6.500T30 5z'),
 // an open bear trap
 Trapping:l('M4 24a20 20 0 0 1 40 0M4 24a20 20 0 0 0 40 0')+l('M7 15l7 3 0-10 6 7 4-11 4 11 6-7 0 10 7-3M7 33l7-3 0 10 6-7 4 11 4-11 6 7 0-10 7 3')+c(24,24,5)+l('M2 24h17M29 24h17'),
 // a reel of thread and its needle
 Tailoring:b('M9 6h22v6H9zM9 36h22v6H9z')+b('M12 12h16v24H12z')+t('M12 17l16-3M12 22l16-3M12 27l16-3M12 32l16-3')+l('M28 30q8 4 9-4')+l('M41 5 36 43')+t('M41 5q4 3 1 9'),
 // a cleaver
 Butchering:rot(-32,b('M3 11h30v20q-16 5-28 0-4-9-2-20z')+b('M33 13h11q3 0 3 3.500T44 20H33z')+t('M7 27q12 4 26 0')+t('M8 15.500a1.800 1.800 0 1 0 .01 0')),
 // a cow
 Husbandry:l('M13 13Q4 12 5 3q3 6 10 6M35 13q9-1 8-10-3 6-10 6')+b('M12 17Q3 14 2 20q3 6 10 4zM36 17q9-3 10 3-3 6-10 4z')+b('M13 12q11-6 22 0l0 14q0 5-2 8H15q-2-3-2-8z')+b('M14 32q10-5 20 0 4 6 0 10-10 5-20 0-4-4 0-10z')+d([18,21,2],[30,21,2],[20,37.5,1.8],[28,37.5,1.8]),
 // a seedling in its bed
 Farming:l('M24 36V17')+b('M24 21Q8 22 5 6q17-1 19 15zM24 17q1-14 18-13 0 15-18 13z')+t('M24 21 12 11M24 17 36 8')+b('M4 36q20-9 40 0-5 9-20 9T4 36z')+t('M13 38.500h5M22 41h5M30 37.500h5'),
 // a pot on the boil
 Cooking:b('M7 23h34v12q0 9-9 9H16q-9 0-9-9z')+l('M3 28h4M41 28h4')+b('M5 18h38v5H5z')+l('M14 14q-4-5 0-10M24 13q-4-5 0-10M34 14q-4-5 0-10')+t('M12 34q0 5 5 5.500'),
 // a fish on the hook
 Fishing:b('M3 28Q14 14 31 25l12-9q-3 10 1 21l-13-6Q15 42 3 28z')+t('M15 23q4 5 0 11M22 23q3 5 0 9')+d([9.5,27,1.8])+l('M10 3v9q0 5 4 5 4 0 4-4l-3 2')+t('M24 21q3-6 9-7'),
 // the head of a spear
 Spear:rot(42,b('M21.500 28h5v18h-5z')+b('M24 0q11 12 7 23l-4 6h-6l-4-6Q13 12 24 0z')+l('M24 7v18')+l('M20 32l8 2M20 36l8 2')),
 // a knife that takes a curl off the wood
 Carving:b('M3 36 38 27l7 8-7 10H7z')+t('M13 40l16-4M24 41.500l11-3')+rot(28,b('M20 0h8v15h-8z')+b('M20 15h8v12l-8 6z'))+l('M19 27q-10 1-11-7 0-6 6-6 5 0 5 4.500 0 3-3 3'),
 // an arrowhead, just struck
 FlintKnapping:b('M25 2 42 30l-9 0 1 10-9-4-10 8 1-13-9 1z')+t('M25 2 23 20l10 10M23 20l-7 11M23 20 14 22M23 20l12-3')+l('M4 8l5 4M3 17h5M12 3l2 5'),
 // a leaf under the glass
 PlantScavenging:c(20,20,17)+l('M33 33l12 12')+t('M36 32l-4 4')+b('M10 29Q8 11 29 10q1 19-15 19z')+t('M10 31 23 16M16 24v-6M18 22h6'),
 // the cross of a first aid kit, with a pulse
 Doctor:b('M17 3h14v14h14v14H31v14H17V31H3V17h14z')+l('M6 24h9l4-7 6 14 5-10 2 3h10'),
 // a runner
 Sprinting:c(33,7,4.6)+l('M29 15 19 13l-8 8')+l('M29 15 22 29l10 6-3 11')+l('M22 29l-5 9H5')+l('M29 15l5 9 9-1')+t('M3 13h8M2 28h9M6 6h12'),
 // a feather over a footstep
 Lightfoot:b('M10 38Q5 22 17 12 28 3 44 4 45 15 39 22l-7 0 4 4q-4 6-10 8l-6-2 2 5q-6 3-12 1z')+l('M3 45Q15 26 37 11')+t('M15 28l-1-9M21 21l-1-9M20 24l8 1M27 17l10 0')+t('M22 43h9M35 38h7'),
 // someone under a hood
 Sneak:b('M24 2q17 5 18 26l3 15q-21 6-42 0l3-15Q7 7 24 2z')+b('M24 13q11 3 11 16-3 9-11 9t-11-9q0-13 11-16z')+l('M17 26l5 2M31 26l-5 2')+t('M13 33q11 5 22 0'),
 // a dagger
 SmallBlade:rot(42,b('M24 1l5.500 8v20h-11V9z')+t('M24 9v16')+b('M12 29h24v4.500H12z')+b('M21 33.500h6V43h-6z')+c(24,44,2.6)),
 // a long sword with a bend
 LongBlade:rot(45,b('M20.500 32Q17 14 27-6q5 18 0.500 38z')+t('M24 28Q22 12 26.500 2')+b('M15 32q9-3 18 0v3q-9 3-18 0z')+b('M21 36h6l1 16h-7z')+t('M21 40l6 3M21.500 45l6 3'))+t('M6 14Q9 6 17 4'),
 // a spanner and a screwdriver, crossed
 Maintenance:rot(-45,b('M21 14h6v14l-1 2v14q-2 2-4 0V30l-1-2z')+b('M20.500 1h7v14h-7z')+t('M24 4v7'))+rot(45,b('M20.500 16v18q-6 3-6 8 0 4 3 6l1-6h11l1 6q3-2 3-6 0-5-6-8V16q6-3 6-8 0-5-4-7l-1 7H20L19 1q-4 2-4 7 0 5 5.500 8z')),
 // an anvil under the sparks
 Blacksmith:b('M2 19h11v-3h32v4q-3 7-13 7v5l6 5v6H11v-6l6-5v-5Q5 27 2 19z')+t('M13 20h24')+l('M24 11V3M16 11l-4-6M32 11l4-6')+t('M9 13l-4-2M39 12l4-2'),
 // a welder's mask
 MetalWelding:b('M24 2q17 0 18 18l-2 15q-6 11-16 11T8 35L6 20Q7 2 24 2z')+b('M11 16h26v11H11z')+l('M16 23l5-4M23 24l6-5')+t('M18 35h12M20 39.500h8')+l('M3 20v7M45 20v7'),
 // a car from the front
 Mechanics:b('M7 38h7v6H7zM34 38h7v6h-7z')+b('M13 8q11-3 22 0l5 13H8z')+b('M5 21q19-4 38 0l1 17H4z')+c(12,28.5,3.6)+c(36,28.5,3.6)+t('M19 26h10M19 30h10')+l('M9 35h30')+t('M17 17l4-6'),
 // a bolt in its circuit
 Electricity:b('M28 1 10 27h12l-3 20 19-27H26z')+l('M3 14h9M3 35h8M45 34h-9M45 13h-7')+c(4,14,2.2)+c(4,35,2.2)+c(44,34,2.2)+c(44,13,2.2),
 // glass on the blowpipe
 Glassmaking:l('M46 2 31 17')+t('M43 1l4 4')+b('M33 15q5 6 0 15-6 13-18 14Q3 43 4 31 6 19 19 13q8-3 14 2z')+l('M10 32q1-9 10-13')+t('M15 38q8-1 13-8')+d([25,21,1.6],[21,27,1.3]),
 // a jar on the wheel
 Pottery:b('M16 3h16v5q-3 2-1 5 9 5 9 14 0 7-7 12H15Q8 34 8 27q0-9 9-14 2-3-1-5z')+l('M16 8h16M9 22h30M9 29h30')+t('M11 25.500l3-2 4 4 4-4 4 4 4-4 4 4 3-2')+b('M4 40h40v4H4z'),
 // a trowel over a wall
 Masonry:b('M2 29h44v16H2z')+t('M2 37h44M16 29v8M32 29v8M9 37v8M24 37v8M39 37v8')+b('M4 25Q15 8 31 12l3 5Q28 27 4 25z')+l('M32 14l5-3')+b('M36 13 44 8q3-1 2-4t-5-2l-8 5z'),
 // a bat with nails
 Blunt:rot(42,b('M20 2q4-3 8 0 4 8 2 18l-3 17h-6l-3-17Q16 10 20 2z')+b('M20 37h8v7q-4 3-8 0z')+l('M17 8h-6M31 12h6M17 18h-6M31 22h5')+t('M22 7q-1 8 1 16')),
 // Lifestyle: Hobbies (a circle of their own): two notes
 Music:l('M17 34V10l22-6v24')+b('M17 9l22-6v7l-22 6z')+c(11,36,6.4)+c(33,30,6.4)+t('M5 14l4 3M4 22h5M43 38l-4-3'),
 // a dancer with both arms out
 Dancing:c(25,7,5)+l('M25 14 23 26M25 17 11 12 6 19M25 17l13-2 5-9')+b('M22 22l5 1 10 11-23-3z')+l('M19 32l-3 13M29 33l9 5-2 7')+t('M4 32q-1 6 4 9M44 24q2 5-1 9'),
 // a bucket and a broom
 Cleaning:rot(32,b('M22 0h4v24h-4z')+b('M16 24h16l4 15H12z')+t('M19 30l-2 8M24 30v8M29 30l2 8'))+b('M25 27h18l-3 18H28z')+l('M25 27q9-13 18 0')+t('M29 34h10')+d([8,12,2],[13,5,1.6]),
 // someone who sits with crossed legs
 Meditation:c(24,8,5.6)+b('M24 15q8 0 9 8l1 10H14l1-10q1-8 9-8z')+b('M4 38q0-6 9-6 6 0 11 5 5-5 11-5 9 0 9 6 0 5-8 5H12q-8 0-8-5z')+l('M15 20 8 33M33 20l7 13')+t('M8 12q-3-5 0-9M40 12q3-5 0-9M4 20h4M40 20h4'),
 // a palette with its brush
 Art:b('M23 5q19 0 20 15 0 8-9 8-6 0-6 4 0 3 1 5 1 6-7 6Q3 42 3 25 4 6 23 5z')+c(13,18,3)+c(23,12.5,3)+c(34,17,3)+c(11,29,3)+rot(38,b('M27 22h4v18h-4z')+b('M26 12h6l-1 10h-4z')),
 // a dumbbell
 Strength:rot(-35,b('M14 21h20v6H14z')+b('M8 9h7v30H8zM33 9h7v30h-7z')+b('M2 15h6v18H2zM40 15h6v18h-6z')+t('M11.500 14v20M36.500 14v20')),
 // a heart and its beat
 Fitness:b('M24 45Q2 31 2 16 2 4 13 4q8 0 11 8 3-8 11-8 11 0 11 12 0 15-22 29z')+l('M3 24h11l4-8 6 15 5-10 2 3h14'),
};
