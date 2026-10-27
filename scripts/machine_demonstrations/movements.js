import * as T from './three.module.js';
import {poseAt} from './poses.js';
const renderer=new T.WebGLRenderer({canvas:document.querySelector('#demo'),antialias:true});
renderer.setSize(960,640,false);renderer.setPixelRatio(1);renderer.setClearColor(0x0a1319);
const scene=new T.Scene(),camera=new T.PerspectiveCamera(34,1.5,.1,40);
scene.add(new T.HemisphereLight(0xffffff,0x183346,3));
for(const [c,p] of [[0xffedc5,[2,5,4]],[0x82baff,[-3,3,-3]]]){const l=new T.DirectionalLight(c,3);l.position.set(...p);scene.add(l);}
const material=c=>new T.MeshStandardMaterial({color:c,roughness:.5,metalness:.15});
const body=material(0xc0c9ce),active=material(0xf9d612),steel=material(0x50636e),pad=material(0x172831);
const meshes={};const actor=new T.Group(),machine=new T.Group();scene.add(actor,machine);
const sphere=new T.SphereGeometry(1,24,18),cylinder=new T.CylinderGeometry(1,1,1,16);
function oval(name,parent,position,size,mat=body){const m=new T.Mesh(sphere,mat);m.position.set(...position);m.scale.set(...size);parent.add(m);meshes[name]=m;return m;}
function bar(name,parent,a,b,r,mat=body){const m=new T.Mesh(cylinder,mat);parent.add(m);meshes[name]=m;positionBar(name,a,b,r);return m;}
function positionBar(name,a,b,r){const aa=new T.Vector3(...a),bb=new T.Vector3(...b),v=bb.clone().sub(aa),m=meshes[name];m.position.copy(aa.add(bb).multiplyScalar(.5));m.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),v.clone().normalize());m.scale.set(r,v.length(),r);}
function box(position,size,mat=pad){const m=new T.Mesh(new T.BoxGeometry(...size),mat);m.position.set(...position);machine.add(m);return m;}
oval('torso',actor,[0,1.48,0],[.33,.43,.20]);oval('hips',actor,[0,1,0],[.25,.18,.18]);
oval('head',actor,[0,2.11,0],[.155,.205,.15]);oval('neck',actor,[0,1.87,0],[.085,.13,.09]);
for(const s of [-1,1]){
 const k=s<0?'l':'r';
 for(const name of ['upper','fore','thigh','shin'])bar(name+k,actor,[0,0,0],[0,1,0],.07);
 for(const [name,size] of [['shoulder',[.115,.14,.13]],['elbow',[.065,.065,.065]],['knee',[.09,.09,.09]],['hand',[.055,.09,.055]],['foot',[.095,.07,.18]]])oval(name+k,actor,[0,0,0],size,name==='foot'?pad:body);
 oval('chest'+k,actor,[s*.16,1.64,.18],[.145,.13,.025],active);
 oval('bicep'+k,actor,[0,0,0],[.075,.15,.075],active);
 oval('quad'+k,actor,[0,0,0],[.095,.22,.09],active);
}
const platform=new T.Mesh(new T.CylinderGeometry(1.6,1.6,.06,64),material(0x10222c));platform.position.y=-.05;scene.add(platform);
let previous=-1;
function build(index){
 for(const c of [...machine.children]){machine.remove(c);if(c.geometry!==cylinder&&c.geometry!==sphere)c.geometry.dispose();}
 let number=0;const rail=(a,b,r=.035)=>bar('rail'+number++,machine,a,b,r,steel);
 rail([-.6,.02,-.4],[.6,.02,-.4]);rail([0,.02,-.4],[0,.02,1]);
 if(index<6){
  rail([0,0,-.25],[0,1,-.25]);box([0,.94,.08],[.58,.12,.52]);
  box([0,1.44,index===1?.28:-.24],[.53,.82,.12]);
  for(const s of [-1,1])rail([s*.65,.02,-.5],[s*.65,2.18,-.5]);rail([-.65,2.18,-.5],[.65,2.18,-.5]);
  for(let j=0;j<9;j++)box([.8,.18+j*.055,-.45],[.25,.04,.26]);
  if(index===5){const p=box([0,1.27,.45],[.78,.14,.35]);p.rotation.x=-.35;}
  for(const s of [-1,1]){
   const k=s<0?'l':'r';bar('lever'+k,machine,[0,0,0],[0,1,0],.028,steel);
   bar('handle'+k,machine,[0,0,0],[0,1,0],.028,pad);
   if(index===3||index===4)oval('legpad'+k,machine,[0,0,0],[.10,.14,.10],pad);
  }
 }else{
  box([0,.07,.55],[1.1,.12,1.1]);
  for(const s of [-1,1]){rail([s*.55,.15,.3],[s*.55,2.6,-.7],.055);const d=new T.Mesh(new T.CylinderGeometry(.26,.26,.07,32),active);d.rotation.z=Math.PI/2;d.position.set(s*.73,1.65,-.35);machine.add(d);}
 }
 previous=index;
}
function draw(time){
 const index=Math.min(5,Math.floor(time/6));if(index!==previous)build(index);
 const t=Math.max(0,Math.min(1,(time-index*6-.5)/5)),p=(1-Math.cos(2*Math.PI*t))/2;
 const squat=index>=6,y=squat?1.35-.43*p:1,z=squat?-.18-.12*p:0;
 for(const [name,dy] of [['hips',0],['torso',.47],['head',1.11],['neck',.87]])meshes[name].position.set(0,y+dy,z);
 for(const s of [-1,1]){
  const k=s<0?'l':'r';const {S,E,W,H,K,A}=poseAt(index,p,s);
  for(const [n,a,b,r] of [['upper',S,E,.075],['fore',E,W,.058],['thigh',H,K,.105],['shin',K,A,.07]])positionBar(n+k,a,b,r);
  for(const [n,v] of [['shoulder',S],['elbow',E],['hand',W],['knee',K]])meshes[n+k].position.set(...v);
  meshes['hand'+k].quaternion.copy(meshes['fore'+k].quaternion);
  meshes['foot'+k].position.set(A[0],A[1]-.03,A[2]+.09);
  const b=meshes['bicep'+k];b.position.set(...S.map((v,i)=>(v+E[i])/2));b.quaternion.copy(meshes['upper'+k].quaternion);b.visible=index===5;
  const q=meshes['quad'+k];q.position.set(...H.map((v,i)=>(v+K[i])/2));q.quaternion.copy(meshes['thigh'+k].quaternion);q.visible=squat;
  meshes['chest'+k].position.set(s*.16,y+.64,z+.17);meshes['chest'+k].visible=index===0;
  meshes['shoulder'+k].material=index===1||index===2?active:body;
  if(index<6){
   const hinge=index<2?[s*.33,2.15,0]:index===2?[s*.33,2.12,.03]:index===5?E:H;
   const contact=index===3||index===4?K:W;
   positionBar('lever'+k,hinge,contact,.028);
   positionBar('handle'+k,[W[0]-.07,W[1],W[2]],[W[0]+.07,W[1],W[2]],.028);
   if(index===3||index===4)meshes['legpad'+k].position.set(K[0],K[1]+.04,K[2]);
  }
 }
 camera.position.set(index===1?-3.7:3.7,2.7,index===1?-5.1:5.1);camera.lookAt(0,1.24,0);renderer.render(scene,camera);
}
window.addEventListener('hf-seek',e=>draw(e.detail.time));draw(0);
const clock={time:0};const tl=gsap.timeline({paused:true});tl.to(clock,{time:36,duration:36,ease:'none',onUpdate:()=>draw(clock.time)},0);
window.__timelines=window.__timelines||{};window.__timelines['exercise-loops']=tl;
