// Pure joint positions, in metres; independent of camera, rendering and clock.
export function poseAt(index,p,s){
 if(!Number.isInteger(index)||index<0||index>5)throw new RangeError('Only confirmed exercise types have a rig');
 if(!Number.isFinite(p)||p<0||p>1||(s!==-1&&s!==1))throw new RangeError('Invalid pose input');
 const y=1,z=0,S=[s*.33,y+.76,z],H=[s*.14,y,z];
 let E=[s*.47,y+.39,z+.1],W=[s*.47,y+.15,z+.3],K=[s*.21,.69,.53],A=[s*.21,.15,.61];
 if(index<2){
  const a=index===0?1.45-1.70*p:-.25+1.70*p;
  E=[S[0]+s*.36*Math.sin(a),y+.70,z+.36*Math.cos(a)];
  W=[E[0]+s*.34*Math.sin(a-.30),E[1],E[2]+.34*Math.cos(a-.30)];
 }
 if(index===2){
  const a=-.15+1.50*p,b=Math.PI/2-.02*p;
  E=[S[0]+s*.36*Math.cos(a),S[1]+.36*Math.sin(a),z+.03];
  W=[E[0]+s*.36*Math.cos(b),E[1]+.36*Math.sin(b),E[2]];
 }
 if(index===3||index===4){
  const a=.1+.85*(index===3?p:1-p);
  K=[s*(.14+.5*Math.sin(a)),.72,.5*Math.cos(a)];A=[K[0],.15,K[2]+.08];
 }
 if(index===5){
  E=[s*.33,y+.4,z+.35];const a=-.68+1.88*p;
  W=[s*.33,E[1]+.38*Math.sin(a),E[2]+.38*Math.cos(a)];
 }
 return {S,E,W,H,K,A};
}
