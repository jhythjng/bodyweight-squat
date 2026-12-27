"use strict";
/* 뛰어오르는 사람과 새 떼 */
class Flyer{
 constructor(k,scene){const G=()=>new T.Group();this.root=G();this.root.rotation.order='YXZ';this.inner=G();this.root.add(this.inner);scene.add(this.root);const w=this.w=new Worker(k,scene);this.inner.add(w.root);w.root.rotation.y=PI;w.root.position.y=-1.1;
  
  // 비행 안경과 목도리
  const dark=std('#2a2f3c',.5),lens=new T.MeshStandardMaterial({color:'#4fb4e8',roughness:.08,metalness:.4});w.head.add(mesh(new T.TorusGeometry(.128,.013,8,40),dark,0,.232,.004,1,1.08,1.6,PI/2-.12));for(const q of[-1,1])w.head.add(mesh(ball,dark,q*.046,.262,.118,.043,.034,.02,-.3),mesh(ball,lens,q*.046,.265,.128,.035,.027,.016,-.3));
  const red=std(k.scarf||'#ff4d5e',.8);w.body.add(mesh(new T.TorusGeometry(.072,.03,10,24),red,0,1.52,0,1,1,1,PI/2));this.scarf=[...Array(9)].map((_,i)=>{const s=mesh(box,red,0,0,0,.1-.004*i,.13,.018);w.body.add(s);return s})}
 set(p,t,dt){this.inner.rotation.x=-PI/2*p.prone;
  let a=V(-.05,1.5,-.1);this.scarf.forEach((s,i)=>{const v=p.air,d=V(sin(t*11-i*.9)*.28*v,-1,-lerp(.12,.35,v)+sin(t*9-i*.7)*.3*v).normalize();s.position.copy(a).addScaledVector(d,.06);s.quaternion.setFromUnitVectors(V(0,-1,0),d);a=a.addScaledVector(d,.115)});this.w.pose(p.body,t,dt)}}
class Flock{
 constructor(n,scene){this.n=n;const m=new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.7,emissive:'#ffffff',emissiveIntensity:.04});const w=q=>{const P=[],C=[],put=(x,y,z,c)=>{P.push(x*q,y,z);const k=col(c);C.push(k.r,k.g,k.b)},W='#ffffff',B='#30384a',G='#dfe6ee';for(const t of[[[0,0,-.13,W],[0,0,.14,G],[.42,0,-.2,W]],[[0,0,.14,G],[.42,0,.06,G],[.42,0,-.2,W]],[[.42,0,-.2,W],[.42,0,.06,G],[.95,0,.12,B]]])for(const v of q>0?t:[t[0],t[2],t[1]])put(...v);const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('color',new T.Float32BufferAttribute(C,3));g.computeVertexNormals();return g};
  const body=merge([[ball,'#ffffff',at(0,0,0,.1,.095,.3)],[ball,'#ffffff',at(0,.04,-.3,.07,.07,.09)],[cone,'#ffab2e',at(0,.03,-.43,.03,.12,.03,-PI/2)],[box,'#e8edf4',at(0,0,.34,.15,.02,.2)]]);
  this.m=[body,w(-1),w(1)].map(g=>{const o=new T.InstancedMesh(g,m,n);o.castShadow=true;o.frustumCulled=false;o.count=0;scene.add(o);return o});this.b=[...Array(n)].map(()=>({p:V(),v:V(),k:0,yaw:0,roll:0}));this.o=new T.Object3D();this.h=new T.Object3D();this.o.rotation.order='YXZ';this.o.add(this.h)}
 // at(i)가 i번째 새의 자리를 준다
 step(count,place,t,dt){this.m.forEach(m=>m.count=count);for(let i=0;i<count;i++){const b=this.b[i],[g,yaw,pitch,roll]=place(i);b.k=min(1,b.k+dt/1.6);if(b.k<=dt/1.6+1e-6)b.off=V((i%2?1:-1)*(7+hash(i)*6),-5-hash(i+3)*3,6);const e=ease(b.k),p=g.clone().addScaledVector(b.off||V(),1-e),s=1.5;this.o.position.copy(p);this.o.rotation.set(pitch,yaw,roll);this.o.scale.setScalar(s);this.h.rotation.set(0,0,0);this.o.updateMatrixWorld(true);this.m[0].setMatrixAt(i,this.o.matrixWorld);const f=sin(t*(9+hash(i)*2)+i*1.7)*.55*(.55+.45*sin(t*.9+i))+.12;for(const q of[-1,1]){this.h.rotation.z=q*f;this.o.updateMatrixWorld(true);this.m[q<0?1:2].setMatrixAt(i,this.h.matrixWorld)}}this.m.forEach(m=>m.instanceMatrix.needsUpdate=true)}
 clear(){this.b.forEach(b=>b.k=0)}}
