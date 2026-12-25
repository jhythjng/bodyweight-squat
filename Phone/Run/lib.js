"use strict";
// 스쿼트 스키(Phone/Ski/game.js)에서 가져온 도구: 셈, 하늘, 모양 만들기, 가루, 소리
const $=i=>document.getElementById(i),T=THREE,{sin,cos,PI,min,max,abs,exp,floor,random,pow,sqrt,hypot}=Math;
const still=matchMedia('(prefers-reduced-motion: reduce)').matches;
const lerp=(a,b,t)=>a+(b-a)*t,unit=x=>max(0,min(1,x)),ease=x=>{x=unit(x);return x*x*(3-2*x)},col=h=>new T.Color(h),V=(x,y,z)=>new T.Vector3(x,y,z);
const hash=i=>{const x=sin(i*127.1+11.7)*43758.5453;return x-floor(x)},hash2=(x,y)=>{const n=sin(x*127.1+y*311.7)*43758.5453;return n-floor(n)};
const noise=(x,y)=>{const a=floor(x),b=floor(y),u=ease(x-a),v=ease(y-b);return lerp(lerp(hash2(a,b),hash2(a+1,b),u),lerp(hash2(a,b+1),hash2(a+1,b+1),u),v)*2-1};
const fbm=(x,y)=>noise(x,y)*.55+noise(x*2.1+7,y*2.1)*.28+noise(x*4.3,y*4.3+3)*.17;
// 가루 한 알
const DOT=(()=>{const n=32,d=new Uint8Array(n*n*4);for(let i=0;i<n*n;i++){const x=(i%n+.5)/n*2-1,y=(floor(i/n)+.5)/n*2-1;d.set([255,255,255,255*pow(unit(1-hypot(x,y)),.8)],i*4)}const t=new T.DataTexture(d,n,n);t.magFilter=t.minFilter=T.LinearFilter;t.needsUpdate=true;return t})();
const at=(x=0,y=0,z=0,sx=1,sy=sx,sz=sx,rx=0,ry=0,rz=0)=>new T.Matrix4().compose(V(x,y,z),new T.Quaternion().setFromEuler(new T.Euler(rx,ry,rz)),V(sx,sy,sz));
function merge(list){const P=[],N=[],C=[];for(const[geo,c,m]of list){const g=(geo.index?geo.toNonIndexed():geo.clone()).applyMatrix4(m||new T.Matrix4());const p=g.attributes.position,n=g.attributes.normal,k=typeof c==='function'?null:col(c);for(let i=0;i<p.count;i++){P.push(p.getX(i),p.getY(i),p.getZ(i));N.push(n.getX(i),n.getY(i),n.getZ(i));const q=k||c(n.getX(i),n.getY(i),n.getZ(i),p.getY(i),p.getX(i),p.getZ(i));C.push(q.r,q.g,q.b)}}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('normal',new T.Float32BufferAttribute(N,3));g.setAttribute('color',new T.Float32BufferAttribute(C,3));return g}
const box=new T.BoxGeometry(1,1,1),ball=new T.SphereGeometry(1,24,16),smallBall=new T.SphereGeometry(1,12,8),cyl=new T.CylinderGeometry(1,1,1,12),cone=new T.ConeGeometry(1,1,14);
function jag(geo,k,seed){const g=geo.clone(),p=g.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),r=1+k*(hash(floor(x*31)+floor(y*17)*7+floor(z*23)*13+seed)-.5);p.setXYZ(i,x*r,y+(r-1)*.25,z*r)}g.computeVertexNormals();return g}
function picture(w,h,edge,draw){const c=document.createElement('canvas');c.width=w;c.height=h;const g=c.getContext('2d');g.fillStyle=edge;g.fillRect(0,0,w,h);g.lineCap='round';let k=1;draw(g,w,h,()=>hash(k++*1.37));const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=4;return new T.MeshLambertMaterial({map:t,alphaTest:.42})}
const shade=(c,k)=>{const q=col(c).multiplyScalar(k);return'#'+q.getHexString()};
function card(w,h){const P=[],N=[],U=[];for(let i=0;i<6;i++){const a=i*PI/3,x=cos(a)*w/2,z=sin(a)*w/2;for(const[s,y,u,v]of[[-1,0,0,0],[1,0,1,0],[1,h,1,1],[-1,0,0,0],[1,h,1,1],[-1,h,0,1]]){P.push(x*s,y-.12,z*s);N.push(0,.94,.34);U.push(u,v)}}const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('normal',new T.Float32BufferAttribute(N,3));g.setAttribute('uv',new T.Float32BufferAttribute(U,2));return g}
const std=(c,r=.8)=>new T.MeshStandardMaterial({color:c,roughness:r,metalness:0,envMapIntensity:.45});
const mesh=(geo,mat,x=0,y=0,z=0,sx=1,sy=sx,sz=sx,rx=0,ry=0,rz=0)=>{const m=new T.Mesh(geo,mat);m.position.set(x,y,z);m.scale.set(sx,sy,sz);m.rotation.set(rx,ry,rz);m.castShadow=true;return m};
const capGeo=r=>new T.CapsuleGeometry(r,.3,8,16);
const lathe=p=>new T.LatheGeometry(new T.SplineCurve(p.map(a=>new T.Vector2(...a))).getPoints(26),28);
const COAT=lathe([[.001,-.17],[.2,-.17],[.212,-.1],[.19,.06],[.212,.24],[.236,.4],[.205,.52],[.1,.6],[.085,.66]]);
function link(m,a,b){const d=b.clone().sub(a),l=d.length();m.position.copy(a).addScaledVector(d,.5);m.scale.y=max(.4,l/.3*.9);m.quaternion.setFromUnitVectors(V(0,1,0),d.multiplyScalar(1/max(l,1e-6)))}
function knee(a,b,l,dir){const d=a.distanceTo(b)/2,h=sqrt(max(.0004,l*l-d*d));return a.clone().add(b).multiplyScalar(.5).addScaledVector(dir,h)}
