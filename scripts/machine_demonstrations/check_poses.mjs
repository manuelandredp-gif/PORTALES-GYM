import {poseAt} from './poses.js';
const length=(a,b)=>Math.hypot(...a.map((v,i)=>v-b[i]));
let checked=0;
for(let index=0;index<6;index++)for(const side of [-1,1]){
 const first=poseAt(index,0,side);
 for(let i=0;i<=100;i++){
  const pose=poseAt(index,i/100,side);
  for(const [a,b] of [['S','E'],['E','W'],['H','K'],['K','A']]){
   const value=length(pose[a],pose[b]);
   if(!Number.isFinite(value)||Math.abs(value-length(first[a],first[b]))>1e-10)
    throw Error(`Limb stretches: exercise ${index}, phase ${i}, ${a}-${b}`);
   checked++;
  }
  const distanceBetweenHands=length(pose.W,poseAt(index,i/100,-side).W);
  if(distanceBetweenHands<.10)throw Error('Hands collide or cross');
 }
}
console.log(`${checked} joint-length invariants PASS; no hand crossings in six movement loops.`);
