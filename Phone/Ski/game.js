"use strict";
{
const $=i=>document.getElementById(i),T=THREE,{sin,cos,PI,min,max,abs,exp,floor,random,pow,sqrt,hypot}=Math;
// 앱 안이면 개수, 심박수, 쉬는 시간을 앱(SkiGame.swift)에서 받는다. 없으면 브라우저에서 혼자 돈다.
const APP=window.webkit&&webkit.messageHandlers&&webkit.messageHandlers.ski,post=m=>APP&&APP.postMessage(m);if(APP)document.body.classList.add('app');
let live={phase:'none',set:1,rep:0,hr:0,hr0:0,calm:0,left:0};
const still=matchMedia('(prefers-reduced-motion: reduce)').matches;
const lerp=(a,b,t)=>a+(b-a)*t,unit=x=>max(0,min(1,x)),ease=x=>{x=unit(x);return x*x*(3-2*x)},col=h=>new T.Color(h),V=(x,y,z)=>new T.Vector3(x,y,z);
const hash=i=>{const x=sin(i*127.1+11.7)*43758.5453;return x-floor(x)},hash2=(x,y)=>{const n=sin(x*127.1+y*311.7)*43758.5453;return n-floor(n)};
const noise=(x,y)=>{const a=floor(x),b=floor(y),u=ease(x-a),v=ease(y-b);return lerp(lerp(hash2(a,b),hash2(a+1,b),u),lerp(hash2(a,b+1),hash2(a+1,b+1),u),v)*2-1};
const fbm=(x,y)=>noise(x,y)*.55+noise(x*2.1+7,y*2.1)*.28+noise(x*4.3,y*4.3+3)*.17;

/* ---------- 산 모양 ---------- */
let SLOPE=.25,V0=1e9,FLAT=null,CF=[null,null],WALL_UP=[0,0],SWAY=1;                       // V0부터는 마을이라 거의 평평하다
let BEND=7;const path=d=>BEND*sin(d/83)+BEND*.43*sin(d/37+1);
const base0=d=>d<V0?-SLOPE*d:-SLOPE*V0-.05*(d-V0),base=d=>FLAT===null?base0(d):lerp(base0(d),base0(FLAT),1-ease((abs(d-FLAT)-7)/7)); // FLAT: 쉼터 둘레는 평평하게
// 낭떠러지. CF[0]은 왼쪽, CF[1]은 오른쪽: [가장자리까지 거리, 깊이, 이어지는 정도]
const brink=(q,d)=>CF[q]&&d<V0-30?(FLAT===null?1:ease((abs(d-FLAT)-9)/9))*ease((noise(d/46+q*31,5.5)*.8+CF[q][2])*3+.5):0;
function drop(u,d){const q=u<0?0:1,c=CF[q];if(!c)return 0;const n=noise(d/5+q*40,2),e=abs(u)-c[0]-n*.35;if(e<=0)return 0;const m=brink(q,d);if(!m)return 0;
 const rib=pow(1-abs(noise(d/11+q*17,1.5)),2),k=lerp(2.7,1.05,rib)*(1+.3*noise(d/3.2,e/3.5));return m*(c[1]*(1-exp(-e*k/c[1]))+unit(e/2)*1.1*noise(d/1.7,e/1.9)+e*.35)}
function ground(x,d){const u=x-path(d),a=abs(u),town=d>V0-10?ease((d-V0+10)/30):0;
 const roll=(.7*sin(d/21)+.3*sin(d/8.7+1))*(1-town),L=.012+.05*ease(noise(d/90,3)*.8+.5),R=.012+.05*ease(noise(d/90,9)*.8+.5);
 const side=(u<0?L:R)*pow(max(0,a-5),1.55)*(1-town*.8),bump=fbm(x/11,d/11)*1.7*unit((a-3)/9)*(1-town)+noise(x/3.1,d/3.4)*.09*(1-town);
 const m=brink(u<0?0:1,d),wall=WALL_UP[u<0?0:1]*ease((a-7.5)/6)*(.7+.5*noise(d/13,u/9))*(1-town);return base(d)+roll*(1-m*.5)+(min(side,16)+wall)*(1-m)+bump*(1-m*.6)-drop(u,d)}

/* ---------- 바탕 ---------- */
const cv=$('c');let R;
try{R=new T.WebGLRenderer({canvas:cv,antialias:true,powerPreference:'high-performance'})}catch(e){$('nogl').hidden=false;throw e}
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;
const scene=new T.Scene(),cam=new T.PerspectiveCamera(64,.5,.3,2600);scene.fog=new T.Fog(0xffffff,140,2500);
const sun=new T.DirectionalLight(0xffffff,2.6),hemi=new T.HemisphereLight(0xffffff,0xffffff,1.6);
sun.castShadow=true;sun.shadow.mapSize.set(1024,1024);Object.assign(sun.shadow.camera,{left:-24,right:24,top:30,bottom:-24,near:1,far:120});sun.shadow.bias=-.0008;sun.shadow.normalBias=.05;
const fill=new T.DirectionalLight(0xffffff,.7);scene.add(sun,sun.target,hemi,fill,fill.target);
let W=390,H=800;
// 화면 선명도. 아이폰 17에 맞춰 높게 시작하고, 화면이 버거우면 한 단계씩 낮춘다(tune.js).
// 티비(TV)에는 1280x720으로 그리고 티비의 픽셀에 맞춘다. 넓어서 작아 보이는 만큼 당겨 찍는다.
const TV=window.TV,TVDOT=TV?max(1,min(3,TV.px/1280)):0,DOTS=TV?[3,2.6,2.2,1.85,1.5,1.25,1].filter(d=>d<TVDOT-.05):[APP?2.6:2,2.2,1.8,1.5];if(TV)DOTS.unshift(TVDOT);let sharp=DOTS[0],stale=false;
function fit(){stale=false;if(TV){W=1280;H=720;cam.zoom=1.22}else{const r=$('phone').getBoundingClientRect();W=r.width||390;H=r.height||800}R.setPixelRatio(min(sharp,TV?TVDOT:devicePixelRatio||1));R.setSize(W,H,false);cam.aspect=W/H;cam.updateProjectionMatrix()}
addEventListener('resize',()=>stale=true);

const MOOD=[
 {name:'아침 설산',top:'#1c62c0',hor:'#cfe6fa',sun:'#fff0d0',si:2.7,sky:'#c4dcff',gnd:'#93b6ea',hi:1.8,dir:[-.72,.6,.22],night:0},
 {name:'노을 능선',top:'#3b3a86',hor:'#ffb48a',sun:'#ffb070',si:2.6,sky:'#c3b0ee',gnd:'#8a7fc6',hi:1.45,dir:[-.5,.32,-.7],night:.12},
 {name:'별밤 마을',top:'#060d33',hor:'#3c4c96',sun:'#b4c8ff',si:1.25,sky:'#6f86dc',gnd:'#3b4a94',hi:1.35,dir:[.3,.42,-.8],night:1,fog:2500},
 {name:'눈 오는 날',top:'#7f9cc4',hor:'#dfe8f3',sun:'#ffffff',si:1.25,sky:'#e2ecfa',gnd:'#a9bddb',hi:2.1,dir:[-.4,.8,.2],night:0,fog:900,snow:1}
].map(m=>({...m,top:col(m.top),hor:col(m.hor),sun:col(m.sun),sky:col(m.sky),gnd:col(m.gnd),dir:V(...m.dir).normalize()}));
const THEMES=['맑은 아침','노을','별밤','눈 오는 날'];let THEME=0;const now={fog:2500,snow:0,top:col('#000'),hor:col('#000'),sun:col('#000'),sky:col('#000'),gnd:col('#000'),dir:V(0,1,0),si:0,hi:0,night:0};
function mood(a,b,t){for(const k of['top','hor','sun','sky','gnd'])now[k].copy(a[k]).lerp(b[k],t);for(const k of['si','hi','night'])now[k]=lerp(a[k],b[k],t);now.fog=lerp(a.fog||2500,b.fog||2500,t);now.snow=lerp(a.snow||0,b.snow||0,t);{const i=MOOD.indexOf(a),j=MOOD.indexOf(b);now.top.copy(LD.sky[i][0]).lerp(LD.sky[j][0],t);now.hor.copy(LD.sky[i][1]).lerp(LD.sky[j][1],t);now.star=now.night;mtU.si.value=now.si;mtU.hi.value=now.hi;now.fog=min(now.fog,LD.fog);mtU.si.value=now.si}scene.fog.far=now.fog;now.dir.copy(a.dir).lerp(b.dir,t).normalize();
 scene.fog.color.copy(now.hor);sun.color.copy(now.sun);sun.intensity=now.si;hemi.color.copy(now.sky);hemi.groundColor.copy(now.gnd);hemi.intensity=now.hi;glow.color.setHSL(.12,1,lerp(.62,.72,now.night))}

const skyU={top:{value:now.top},hor:{value:now.hor},sun:{value:now.sun},dir:{value:now.dir},night:{value:0},star:{value:0},low:{value:0},t:{value:0}};
const sky=new T.Mesh(new T.SphereGeometry(2000,32,20),new T.ShaderMaterial({side:T.BackSide,depthWrite:false,fog:false,uniforms:skyU,
 vertexShader:'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
 fragmentShader:`varying vec3 p;uniform vec3 top,hor,sun,dir;uniform float night,star,low,t;
 float h(vec2 a){return fract(sin(dot(a,vec2(127.1,311.7)))*43758.5453);}
 float n(vec2 a){vec2 i=floor(a),f=fract(a);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
 void main(){vec3 d=normalize(p);float y=d.y;vec3 c=mix(hor,top,pow(smoothstep(-.02,.62,y),.72));
 float s=max(dot(d,dir),0.);c+=sun*(pow(s,900.)*2.+pow(s,60.)*.35+pow(s,7.)*.16)*(1.-night*.55);
 vec2 q=vec2(atan(d.x,-d.z),y);float cl=n(q*vec2(5.,16.)+t*.008)*.6+n(q*vec2(11.,34.)-t*.01)*.4;c=mix(c,mix(vec3(1.),sun,.35),smoothstep(.56,.82,cl)*smoothstep(.03,.14,y)*smoothstep(.62,.25,y)*.7*(1.-night));
 c=mix(c,vec3(1.,.97,.86)*(.86+.14*n(d.xy*60.)),smoothstep(.9982,.9986,s)*night);
 vec2 g=q*vec2(90.,110.),id=floor(g);float st=h(id);vec2 o=fract(g)-.5;c+=star*step(.955,st)*smoothstep(.22,.0,length(o))*(.6+.4*sin(t*2.+st*90.))*smoothstep(.02,.2,y);
 float a=0.;for(int k=0;k<3;k++){float f=float(k);float w=.2-low+f*.09+.07*sin(q.x*3.+t*.25+f*2.)+.05*n(vec2(q.x*4.+f*5.,t*.2));a+=smoothstep(.0,.05,y-w)*smoothstep(.36,.0,y-w)*(.45+.55*n(vec2(q.x*26.+f*9.,t*.5)));}
 c+=star*a*low*mix(vec3(.15,1.,.6),vec3(.65,.35,1.),smoothstep(.25,.6,y));gl_FragColor=vec4(c,1.);
 #include <colorspace_fragment>
 }`}));sky.renderOrder=-10;scene.add(sky);

/* ---------- 모양 만들기 ---------- */
const E=new T.Euler(),Q=new T.Quaternion(),M=new T.Matrix4();
const at=(x=0,y=0,z=0,sx=1,sy=sx,sz=sx,rx=0,ry=0,rz=0)=>new T.Matrix4().compose(V(x,y,z),new T.Quaternion().setFromEuler(new T.Euler(rx,ry,rz)),V(sx,sy,sz));
function merge(list){const P=[],N=[],C=[];for(const[geo,c,m]of list){const g=(geo.index?geo.toNonIndexed():geo.clone()).applyMatrix4(m||new T.Matrix4());const p=g.attributes.position,n=g.attributes.normal,k=typeof c==='function'?null:col(c);for(let i=0;i<p.count;i++){P.push(p.getX(i),p.getY(i),p.getZ(i));N.push(n.getX(i),n.getY(i),n.getZ(i));const q=k||c(n.getX(i),n.getY(i),n.getZ(i),p.getY(i),p.getX(i),p.getZ(i));C.push(q.r,q.g,q.b)}}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('normal',new T.Float32BufferAttribute(N,3));g.setAttribute('color',new T.Float32BufferAttribute(C,3));return g}
const box=new T.BoxGeometry(1,1,1),ball=new T.SphereGeometry(1,24,16),smallBall=new T.SphereGeometry(1,12,8),cyl=new T.CylinderGeometry(1,1,1,12),cone=new T.ConeGeometry(1,1,14);
const vmat=new T.MeshLambertMaterial({vertexColors:true}),glow=new T.MeshBasicMaterial({color:0xffd678});
function jag(geo,k,seed){const g=geo.clone(),p=g.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),r=1+k*(hash(floor(x*31)+floor(y*17)*7+floor(z*23)*13+seed)-.5);p.setXYZ(i,x*r,y+(r-1)*.25,z*r)}g.computeVertexNormals();return g}
function pine(seed,g1,g2,layers){const L=[[cyl,'#5b3d2c',at(0,.5,0,.14,1.1,.14)]];
 for(let k=0;k<layers;k++){const t=k/layers,r=1.35*(1-t*.78),y=.95+t*3.3,h=1.55*(1-t*.3);L.push([jag(new T.ConeGeometry(1,1,13,2),.3,seed+k),k%2?g1:g2,at(0,y+.18,0,r,h,r,0,k*1.3)]);L.push([jag(new T.ConeGeometry(1,1,13,1),.42,seed+k+9),'#f6faff',at((hash(seed+k)-.5)*.1,y+.4,0,r*.8,h*.86,r*.8,0,k*1.3+.3)])}return merge(L)}
const TREES=[pine(1,'#1f5e4c','#2a7259',5),pine(5,'#17503f','#22654e',6),pine(9,'#2d7a5c','#357f66',4)];
const roof=(w,h,l,c,y)=>[-1,1].map(q=>[box,c,at(q*w*.27,y+h*.5,0,hypot(w*.56,h),.32,l,0,0,-q*Math.atan2(h,w*.54))]);
function chalet(wall,trim){const L=[[box,'#8c8f9e',at(0,.45,0,4.3,.9,5.2)],[box,wall,at(0,1.9,0,4.1,2.2,5)]];
 for(let i=0;i<5;i++)L.push([box,trim,at(0,1+i*.45,2.52,4.15,.06,.05)]);
 const g=new T.CylinderGeometry(2.36,2.36,5,3,1);L.push([g,wall,at(0,3.72,0,1,1,.62,PI/2,0,0)]);
 L.push(...roof(6,2.05,6.3,trim,2.75),...roof(6.1,2.05,6.4,'#fbfdff',2.98),[cyl,'#fbfdff',at(0,5.02,0,.42,6.42,.3,PI/2)]);
 L.push([box,'#7d5a4a',at(1.2,4.7,-1.2,.6,1.7,.6)],[box,'#fff',at(1.2,5.6,-1.2,.75,.2,.75)],[box,trim,at(0,1.05,2.95,4.4,.14,.9)],[box,trim,at(0,1.6,3.36,4.4,.08,.08)]);
 for(let i=0;i<8;i++)L.push([box,trim,at(-2.1+i*.6,1.32,3.36,.07,.5,.07)]);L.push([box,'#4d3024',at(-1,1.75,2.54,.85,1.45,.05)]);return merge(L)}
const lights=merge([[box,'#fff',at(.75,1.95,2.54,.95,.8,.06)],[box,'#fff',at(0,3.55,2.54,.7,.7,.06)],[box,'#fff',at(2.07,1.95,1,.06,.8,.9)],[box,'#fff',at(2.07,1.95,-1,.06,.8,.9)],[box,'#fff',at(-2.07,1.95,0,.06,.8,.9)]]);
const HOUSES=[chalet('#a5643c','#5e3524'),chalet('#c9543f','#5a2a24'),chalet('#d9a45b','#6d4527')];
const greys=['#6d7488','#7d8499','#5f667a'].map(col),white=col('#f7fbff');
const rockOf=(greys,white=col('#f7fbff'))=>merge([[jag(new T.IcosahedronGeometry(1,2),.5,3),(x,y,z,h)=>y>.42?white:greys[floor(hash(floor(h*9))*3)],at(0,.25,0,1.2,1,1)]]);const ROCK=rockOf(greys);
const SNOWMAN=merge([[ball,'#fff',at(0,.55,0,.62)],[ball,'#fff',at(0,1.35,0,.45)],[ball,'#fff',at(0,1.95,0,.33)],[cone,'#ff8a2a',at(0,1.95,.45,.07,.42,.07,PI/2)],[smallBall,'#1a2036',at(-.12,2.04,.29,.045)],[smallBall,'#1a2036',at(.12,2.04,.29,.045)],[cyl,'#d43d4f',at(0,1.7,0,.36,.14,.36)],[box,'#d43d4f',at(.22,1.45,.33,.14,.5,.06)],[cyl,'#28335c',at(0,2.24,0,.38,.05,.38)],[cyl,'#28335c',at(0,2.44,0,.25,.4,.25)],[cyl,'#5b3d2c',at(-.75,1.55,0,.03,.85,.03,0,0,1)],[cyl,'#5b3d2c',at(.75,1.6,0,.03,.85,.03,0,0,-.8)]]);
const DEER=merge([[ball,'#a26a42',at(0,1.15,0,.3,.33,.62)],[cyl,'#a26a42',at(0,1.6,.55,.12,.7,.12,.5)],[ball,'#a26a42',at(0,1.98,.82,.17,.17,.28)],[smallBall,'#2b2230',at(0,1.95,1.1,.06)],[ball,'#fff',at(0,1.25,-.62,.13)],...[-1,1].flatMap(q=>[[cyl,'#7b4d30',at(q*.17,.45,.38,.05,.95,.05)],[cyl,'#7b4d30',at(q*.17,.45,-.38,.05,.95,.05)],[cyl,'#e8d6b8',at(q*.2,2.35,.75,.025,.6,.025,0,0,-q*.5)],[cyl,'#e8d6b8',at(q*.32,2.55,.8,.02,.35,.02,.4,0,q*.4)],[ball,'#a26a42',at(q*.2,2.08,.68,.05,.1,.05,0,0,-q*.9)]])]);
const LAMP=merge([[cyl,'#28335c',at(0,1.5,0,.07,3,.07)],[box,'#28335c',at(0,3.25,0,.42,.08,.42)],[box,'#fff',at(0,3.36,0,.5,.12,.5)]]),LIT=merge([[box,'#fff',at(0,3.02,0,.28,.38,.28)]]);
const crowdGeo=(a,b,k,hr)=>merge([[cyl,'#2b3150',at(-.09,.35,0,.075,.7,.08)],[cyl,'#2b3150',at(.09,.35,0,.075,.7,.08)],[smallBall,'#1b2036',at(-.09,.05,.05,.08,.06,.14)],[smallBall,'#1b2036',at(.09,.05,.05,.08,.06,.14)],[ball,a,at(0,.98,0,.215,.4,.165)],[ball,k,at(0,1.52,0,.15,.185,.16)],[ball,hr,at(0,1.54,-.035,.16,.18,.15)],[new T.SphereGeometry(1,14,8,0,2*PI,0,PI/2),b,at(0,1.58,0,.172,.18,.175)],[smallBall,'#fff',at(0,1.79,0,.055)],[cyl,b,at(0,1.33,0,.12,.09,.12)],[smallBall,'#2b1a14',at(-.055,1.53,.147,.019)],[smallBall,'#2b1a14',at(.055,1.53,.147,.019)],[smallBall,'#8a2a30',at(0,1.445,.142,.035,.02,.02)],[ball,a,at(-.27,1.42,0,.06,.25,.06,0,0,.35)],[ball,a,at(.27,1.42,0,.06,.25,.06,0,0,-.35)],[smallBall,k,at(-.35,1.66,0,.055)],[smallBall,k,at(.35,1.66,0,.055)]]);
function pool(geo,n,mat=vmat,shadow=true){const m=new T.InstancedMesh(geo,mat,n);m.castShadow=shadow;m.receiveShadow=shadow;m.frustumCulled=false;m.count=0;scene.add(m);return m}
const I={t0:pool(TREES[0],420),t1:pool(TREES[1],420),t2:pool(TREES[2],420),h0:pool(HOUSES[0],30),h1:pool(HOUSES[1],30),h2:pool(HOUSES[2],30),win:pool(lights,90,glow,false),rock:pool(ROCK,240),man:pool(SNOWMAN,12),deer:pool(DEER,12),lamp:pool(LAMP,60),lit:pool(LIT,60,glow,false),c0:pool(crowdGeo('#e8504c','#ffd052','#f0bd95','#2a1c18'),24),c1:pool(crowdGeo('#3f8fe0','#ffffff','#f7cba8','#5a3424'),24),mark:pool(ROCK,14),s0:pool(ROCK,40),s1:pool(ROCK,40),s2:pool(ROCK,40),s3:pool(ROCK,40),prop:pool(ROCK,110),c2:pool(crowdGeo('#f0b13a','#3a7d5c','#dda27c','#d8d8de'),24)};

/* ---------- 눈밭 ---------- */
function snowTexture(){const c=document.createElement('canvas');c.width=c.height=256;const g=c.getContext('2d');g.fillStyle='#fff';g.fillRect(0,0,256,256);for(let i=0;i<2600;i++){const v=205+random()*50;g.fillStyle=`rgba(${v-14},${v-4},255,${.1+random()*.24})`;g.fillRect(random()*256,random()*256,1+random()*2,1+random()*2)}for(let i=0;i<150;i++){const x=random()*256,y=random()*256,q=10+random()*26,G=g.createRadialGradient(x,y,0,x,y,q),a=.03+random()*.06;G.addColorStop(0,`rgba(150,176,212,${a})`);G.addColorStop(1,'rgba(150,176,212,0)');g.fillStyle=G;g.fillRect(x-q,y-q,q*2,q*2)}const t=new T.CanvasTexture(c);t.wrapS=t.wrapT=T.RepeatWrapping;t.colorSpace=T.SRGBColorSpace;t.anisotropy=8;return t}
const CL=30,ROWS=15,COLS=60,AHEAD=11,snowMat=new T.MeshLambertMaterial({vertexColors:true,map:snowTexture()}),us=[...Array(COLS+1)].map((_,i)=>{const k=i/COLS*2-1;return Math.sign(k)*pow(abs(k),1.75)*110});
const chunks=[...Array(AHEAD+3)].map(()=>{const g=new T.BufferGeometry(),n=(ROWS+1)*(COLS+1),ix=[];for(const[k,s]of[['position',3],['normal',3],['color',3],['uv',2]])g.setAttribute(k,new T.BufferAttribute(new Float32Array(n*s),s));
 for(let r=0;r<ROWS;r++)for(let c=0;c<COLS;c++){const a=r*(COLS+1)+c,b=a+COLS+1;ix.push(a,a+1,b,b,a+1,b+1)}g.setIndex(ix);const m=new T.Mesh(g,snowMat);m.receiveShadow=true;m.frustumCulled=false;scene.add(m);return{m,i:null,items:[]}});
const cSnow=col('#ffffff'),cBlue=col('#cfe0fa'),cRock=col('#767d92'),tmpC=col('#fff'),out2=col('#fff'),cDeep=col('#6f8fb8');
function build(ch,i){ch.i=i;const g=ch.m.geometry,p=g.attributes.position,n=g.attributes.normal,c=g.attributes.color,uv=g.attributes.uv;let k=0;
 for(let r=0;r<=ROWS;r++){const d=i*CL+r*CL/ROWS,q=path(d);for(let j=0;j<=COLS;j++,k++){const x=q+us[j],e=.7,y=ground(x,d),dx=(ground(x+e,d)-ground(x-e,d))/(2*e),dd=(ground(x,d+e)-ground(x,d-e))/(2*e),l=1/hypot(dx,1,dd);
  p.setXYZ(k,x,y,-d);n.setXYZ(k,-dx*l,l,dd*l);{const F=LD.floor,out=unit((abs(us[j])-LD.edge+noise(x/2.6,d/4.2)*1.5)/1.5)*(d>V0-10?unit((abs(us[j])-14)/3):1);tmpC.copy(F[0]).lerp(F[1],unit(.35-fbm(x/14,d/14)*.9)*.75);if(out)tmpC.lerp(out2.copy(F[2]).lerp(F[3],unit(noise(x/7,d/7)*.9+.45)),out)}const st=unit((hypot(dx,dd+SLOPE)-.72+noise(x/2.3,d/2.3)*.18)*3.2);tmpC.lerp(cRock,st*.9);{const h=drop(us[j],d);if(h>.5){const f=noise(x/1.7,d/2.6)*.6+noise(x/.8+4,d/1.1)*.4;out2.copy(cRock).multiplyScalar(.46+.22*noise(x/3,d/5));tmpC.copy(out2).lerp(white,ease((f-.16+unit((h-40)/50)*.4)*3.4)*.9).lerp(out2.copy(now.hor).lerp(cDeep,.4),unit((h-24)/95)*.62)}}c.setXYZ(k,tmpC.r,tmpC.g,tmpC.b);uv.setXY(k,x/7,d/7)}}
 for(const a of[p,n,c,uv])a.needsUpdate=true;
 const it=ch.items=[],d0=i*CL;let s=i*50;const put=(t,u,d,sc,ry,dy=0)=>{if(u&&drop(u,d)>.8||S&&S.town&&d<V0-8&&/rock|prop|mark|s\d/.test(t))return;it.push([t,path(d)+u,d,sc,ry,dy])};
 if(d0>=V0-6){for(let a=0;a<3;a++)for(const q of[-1,1]){const d=d0+a*10+5,h=floor(hash(++s)*3);put('h'+h,q*(10.5+hash(s+3)*1.5),d,1.15+hash(s+9)*.35,q<0?PI/2:-PI/2);if(a%2===0)put('lamp',q*5.4,d-5,1.2,0);for(let b=0;b<2;b++)put('c'+floor(hash(s*3+b)*3),q*(4.4+hash(s+b*7)*.9),d+b*3-2,.85+hash(s+b)*.35,q<0?PI/2+.3:-PI/2-.3)}for(let a=0;a<14;a++){const q=hash(++s)<.5?-1:1;put('t'+floor(hash(s+1)*3),q*(18+hash(s+2)*40),d0+hash(s+4)*CL,1.2+hash(s+5),hash(s)*6)}return}
 const pr=S?S.total/TOTAL:0,top=unit((.24-pr)/.16)*lerp(.25,1,BIG),low=unit((pr-.62)/.2),every=pr<.2?99:low>.5?4:7;const cabin=SLOPE>.4?0:((i%every)+every)%every===(every===99?-1:2)?(hash(i+3)<.5?-1:1):0;
 if(cabin){put('h'+(((i%3)+3)%3),cabin*9.6,d0+15,1.02,cabin<0?PI/2-.45:-PI/2+.45,-.35);put('lamp',cabin*5.9,d0+19,.8,0)}
 for(let a=0;a<46*LD.dens;a++){const q=hash(++s)<.5?-1:1,z=hash(s+.3),u=q*(6.2+(LD.big-1)*1.8+z*z*62),d=d0+hash(s+.6)*CL;if(cabin===q&&abs(d-d0-15)<8&&abs(u)<17)continue;if(noise(u/16+q*9,d/22)<-.28||hash(s+.47)<top*.86)continue;put('t'+floor(hash(s+.1)*3),u,d,(.75-top*.3+hash(s+.8)*1.05)*LD.big,hash(s+.9)*6)}
 {const[n,u0,w,s0,sw,along]=LD.prop;if(along?((i%7)+7)%7<2:hash(i+77)>.5)for(let a=0;a<n;a++){const q=hash(i*7+a*3.1)<.5?-1:1;if(cabin===q&&w<20)continue;put('prop',q*(u0+hash(i+a*1.7)*w),d0+(a+hash(i*2+a)*.8)/n*CL,s0+pow(hash(i*3+a),2)*sw,along?0:hash(i+a*5)*6,-.12)}}
 for(let a=0;a<(4+top*5)*LD.rocks;a++){const q=hash(++s)<.5?-1:1;put('rock',q*(5.2+pow(hash(s+.2),2)*30),d0+hash(s+.7)*CL,.35+pow(hash(s+.4),2)*2.2,hash(s)*6,-.2)}
 {const[side,u,dy,sc]=LD.mk,m=((i%4)+4)%4;if(side?m===0:((i%8)+8)%8===4)put('mark',side?(hash(i*3)<.5?-1:1)*(u+hash(i+6)*3)*(side===2?1+hash(i)*.5:1):0,d0+13,sc*(side?.85+hash(i+1)*.3:1),side?hash(i)*(side===2?6:.8):0,dy)}
 if(i>1&&i%3===2)for(const[t,u,sc,ry,dd=15]of LD.cast[(i-2)/3%LD.cast.length])put(t,u,d0+dd,sc,ry,-.05)}
function place(){const n={};for(const k in I)n[k]=0;crowd.length=0;const y=V(0,1,0),p=V(),sc=V();
 for(const ch of chunks)for(const[t,x,d,s,ry,dy]of ch.items){const m=I[t];if(n[t]>=m.instanceMatrix.count)continue;M.compose(p.set(x,ground(x,d)+dy,-d),Q.setFromAxisAngle(y,ry),sc.set(s,s,s));if(t[0]==='c')crowd.push([t,n[t],x,ground(x,d),-d,s,ry]);m.setMatrixAt(n[t]++,M);if(t[0]==='h')I.win.setMatrixAt(n.win++,M);if(t==='lamp')I.lit.setMatrixAt(n.lit++,M)}
 for(const k in I){I[k].count=n[k];I[k].instanceMatrix.needsUpdate=true}}
const crowd=[];
function terrain(d,all){const f=floor(d/CL)-2;let ch=false;const need=new Set([...Array(AHEAD+3)].map((_,i)=>f+i));for(const c of chunks)if(!all&&need.has(c.i))need.delete(c.i);else c.free=true;
 for(const c of chunks)if(c.free){c.free=false;const i=need.values().next().value;if(i===undefined)continue;need.delete(i);build(c,i);ch=true}if(ch)place()}

/* ---------- 먼 풍경: 골짜기 마을과 봉우리 ---------- */
const far=new T.Group(),peaks=new T.Group();scene.add(far);far.add(peaks);peaks.scale.setScalar(.42);
// 먼 봉우리는 먼저 그리고 깊이를 지워서, 골짜기 마을이 언제나 그 앞에 보이게 한다
const wipe=new T.Mesh(new T.PlaneGeometry(.001,.001),new T.MeshBasicMaterial({colorWrite:false}));wipe.renderOrder=-4;wipe.frustumCulled=false;wipe.onAfterRender=q=>q.clearDepth();scene.add(wipe);
let VG,VT,VH,VW,VC;const valley=new T.Group();far.add(valley);
{const g=new T.PlaneGeometry(2400,1500,60,40).rotateX(-PI/2),p=g.attributes.position,c=[];for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),r=hypot(x,z);p.setY(i,unit((r-150)/500)*(fbm(x/170,z/170)*46+unit((r-300)/700)*60));const w=noise(x/60,z/60);tmpC.copy(cSnow).lerp(col(w>.25?'#5f8a86':'#d5e4fa'),w>.25?unit((w-.25)*5)*.75*unit((r-90)/60):.45);c.push(tmpC.r,tmpC.g,tmpC.b)}g.setAttribute('color',new T.Float32BufferAttribute(c,3));g.computeVertexNormals();valley.add(new T.Mesh(g,vmat));VG=g;VG.y0=Float32Array.from({length:p.count},(_,i)=>p.getY(i));
 const riv=[];for(let i=0;i<=70;i++){const z=-420+i*13,x=70*sin(z/110)+46;riv.push(x-9,1.2,z,x+9,1.2,z)}const rg=new T.BufferGeometry(),ix=[];for(let i=0;i<70;i++)ix.push(i*2,i*2+2,i*2+1,i*2+1,i*2+2,i*2+3);rg.setAttribute('position',new T.Float32BufferAttribute(riv,3));rg.setIndex(ix);rg.computeVertexNormals();valley.add(new T.Mesh(rg,new T.MeshLambertMaterial({color:0x7fc0ea,side:2})));
 const H3=HOUSES.map(h=>new T.InstancedMesh(h,vmat,40)),w=new T.InstancedMesh(lights,glow,120),n=[0,0,0];let k=0;for(let i=0;i<78;i++){const a=i*2.399,r=13+sqrt(i)*11.5,x=cos(a)*r*1.15,z=sin(a)*r;if(abs(x-(70*sin(z/110)+46))<17)continue;const j=i%3,s=2+hash(i)*.9;M.compose(V(x,0,z),Q.setFromAxisAngle(V(0,1,0),floor(hash(i+5)*4)*PI/2+hash(i)*.5),V(s,s,s));H3[j].setMatrixAt(n[j]++,M);w.setMatrixAt(k++,M)}VH=H3;VW=w;H3.forEach((m,i)=>{m.count=n[i];m.frustumCulled=false;valley.add(m)});w.count=k;w.frustumCulled=false;valley.add(w);
 const church=new T.Mesh(merge([[box,'#f1e6d2',at(0,9,0,12,18,18)],...roof(16,8,20,'#fff',18).map(a=>a),[box,'#f1e6d2',at(0,16,12,8,32,8)],[new T.ConeGeometry(1,1,4),'#3b6f8f',at(0,41,12,7,20,7,0,PI/4)],[box,'#ffd678',at(0,24,16.2,3,5,.4)],[ball,'#ffd678',at(0,52,12,1)]]),vmat);church.position.set(-6,0,-4);VC=church;valley.add(church);
 const tr=new T.InstancedMesh(merge([[new T.ConeGeometry(1.3,2.4,7),'#1f5e4c',at(0,1.6,0)],[new T.ConeGeometry(.95,2.2,7),'#f3f8ff',at(0,2.7,0)],[new T.ConeGeometry(.8,1.8,7),'#2a7259',at(0,3.1,0)],[new T.ConeGeometry(.45,1.1,7),'#f6faff',at(0,4,0)]]),vmat,260);for(let i=0;i<260;i++){const a=hash(i)*2*PI,r=130+hash(i+300)*260,s=2+hash(i+7)*2;M.compose(V(cos(a)*r,0,sin(a)*r),Q.identity(),V(s,s,s));tr.setMatrixAt(i,M)}VT=tr;{const inL=[],out=[];for(let i=0;i<260;i++){const a=hash(i)*2*PI,q=130+hash(i+300)*260,m=new T.Matrix4();tr.getMatrixAt(i,m);(hypot(cos(a)*q/330,(sin(a)*q+370)/215)<1.05?inL:out).push(m)}out.concat(inL).forEach((m,i)=>tr.setMatrixAt(i,m));tr.dry=out.length}tr.frustumCulled=false;valley.add(tr)}

/* ---------- 눈가루, 구름, 연기 ---------- */
// 캔버스에 그리면 iOS가 옅은 곳의 색을 바꿔 얼룩이 지므로 점마다 직접 채운다
function dot(){const n=64,a=new Uint8Array(n*n*4).fill(255);for(let i=0;i<n*n;i++){const r=unit((hypot(i%n-31.5,floor(i/n)-31.5)-2)/29);a[i*4+3]=255*(r<.45?lerp(1,.85,r/.45):lerp(.85,0,(r-.45)/.55))}const t=new T.DataTexture(a,n,n);t.magFilter=T.LinearFilter;t.minFilter=T.LinearMipmapLinearFilter;t.generateMipmaps=t.needsUpdate=true;return t}
const DOT=dot();
class Dust{constructor(n,size,color,o=.95){this.n=n;this.k=0;this.a=[...Array(n)].map(()=>({l:0}));this.g=new T.BufferGeometry();this.g.setAttribute('position',new T.BufferAttribute(new Float32Array(n*3).fill(-9e4),3));this.p=new T.Points(this.g,new T.PointsMaterial({map:DOT,size,color,transparent:true,opacity:o,depthWrite:false}));this.p.frustumCulled=false;scene.add(this.p)}
 add(x,y,z,vx,vy,vz,l,gr=9){Object.assign(this.a[this.k=(this.k+1)%this.n],{x,y,z,vx,vy,vz,l,gr})}
 step(dt){const p=this.g.attributes.position;this.a.forEach((a,i)=>{if(a.l>0){a.l-=dt;a.vy-=a.gr*dt;a.x+=a.vx*dt;a.y+=a.vy*dt;a.z+=a.vz*dt;p.setXYZ(i,a.x,a.l>0?a.y:-9e4,a.z)}});p.needsUpdate=true}}
const spray=new Dust(700,.15,0xffffff),spray2=new Dust(260,.5,0xe6f0ff,.4),puff=new Dust(220,2.6,0xffffff,.5),spark=new Dust(60,.1,0xffb04a,1),stars=new Dust(260,.42,0xffe27a,1),smoke=new Dust(60,1.6,0xdfe6f5,.35);
const flakes=new T.Points(new T.BufferGeometry(),new T.PointsMaterial({map:DOT,size:.085,color:0xffffff,transparent:true,opacity:.9,depthWrite:false}));flakes.geometry.setAttribute('position',new T.BufferAttribute(new Float32Array(700*3).map(()=>random()*30),3));flakes.frustumCulled=false;scene.add(flakes);
const clouds=[...Array(86)].map((_,i)=>{const s=new T.Sprite(new T.SpriteMaterial({map:DOT,transparent:true,opacity:0,depthWrite:false,fog:false}));s.visible=false;scene.add(s);s.k=i;return s});
const balls=new T.InstancedMesh(jag(new T.SphereGeometry(1,14,10),.07,2),new T.MeshLambertMaterial({color:0xffffff,emissive:0x9db4dc,emissiveIntensity:.55}),260);balls.count=0;balls.frustumCulled=false;balls.castShadow=true;scene.add(balls);
class Works{constructor(){this.a=[...Array(7)].map(()=>{const g=new T.BufferGeometry(),d=[];for(let i=0;i<90;i++){const v=V(random()-.5,random()-.5,random()-.5).normalize().multiplyScalar(i%3?1:.6);d.push(v.x,v.y,v.z)}g.setAttribute('position',new T.Float32BufferAttribute(d,3));const p=new T.Points(g,new T.PointsMaterial({map:DOT,size:3.4,transparent:true,depthWrite:false,fog:false,blending:T.AdditiveBlending}));p.visible=false;p.t=9;p.frustumCulled=false;scene.add(p);return p})}
 fire(p){const f=this.a.find(a=>a.t>1.8);if(!f)return;f.t=0;f.position.set(p.x+(random()-.5)*80,p.y+18+random()*42,p.z-90-random()*50);f.material.color.set(['#ffd86b','#ff7fb0','#7fe8ff','#b4ff8a','#c9a2ff'][floor(random()*5)]);if(random()<.4)snd.boom()}
 step(dt){for(const f of this.a){f.t+=dt;const k=f.t/1.8;f.visible=k<1;if(k<1){f.scale.setScalar(24*(1-pow(1-k,3)));f.position.y-=dt*2.4*k;f.material.opacity=1-k*k}}}}
const works=new Works();
// 스키 자국
const TR=90,trail=[-1,1].map(()=>{const g=new T.BufferGeometry(),ix=[];g.setAttribute('position',new T.BufferAttribute(new Float32Array(TR*6),3));for(let i=0;i<TR-1;i++)ix.push(i*2,i*2+1,i*2+2,i*2+2,i*2+1,i*2+3);g.setIndex(ix);const m=new T.Mesh(g,new T.MeshBasicMaterial({color:0x8fb0e2,transparent:true,opacity:.36,side:2,depthWrite:false,polygonOffset:true,polygonOffsetFactor:-2,polygonOffsetUnits:-2}));m.frustumCulled=false;scene.add(m);return m}),marks=[];

/* ---------- 주인공 ---------- */
const KINDS=[
 {name:'민준',hi:'안녕! 나는 민준이야',skin:'#f0bd95',hair:'#2a1c18',coat:'#f2622a',coat2:'#ffd052',pants:'#24304f',hat:'#d8343f',scarf:'#1fa98d',pack:'#3d62b8'},
 {name:'서연',hi:'안녕! 나는 서연이야',skin:'#f7cba8',hair:'#86552f',coat:'#58b4ec',coat2:'#d9f1ff',pants:'#a9d8f5',hat:'#d9f1ff',scarf:'#d9f1ff',pack:'#8fd0f5',long:1,ice:1},
 {name:'박 대장',hi:'허허허, 메리 크리스마스!',skin:'#e3a983',hair:'#f2f2f5',coat:'#d01f2e',coat2:'#ffffff',pants:'#c01c2a',hat:'#d01f2e',scarf:'#ffffff',pack:'#8a5f3a',beard:1,santa:1}];
const std=(c,r=.8)=>new T.MeshStandardMaterial({color:c,roughness:r,metalness:0});
const mesh=(geo,mat,x=0,y=0,z=0,sx=1,sy=sx,sz=sx,rx=0,ry=0,rz=0)=>{const m=new T.Mesh(geo,mat);m.position.set(x,y,z);m.scale.set(sx,sy,sz);m.rotation.set(rx,ry,rz);m.castShadow=true;return m};
const capGeo=r=>new T.CapsuleGeometry(r,.3,8,16);
const lathe=p=>new T.LatheGeometry(new T.SplineCurve(p.map(a=>new T.Vector2(...a))).getPoints(26),28);
const FUR=jag(new T.IcosahedronGeometry(1,2),.3,3);
const COAT=lathe([[.001,-.17],[.2,-.17],[.212,-.1],[.19,.06],[.212,.24],[.236,.4],[.205,.52],[.1,.6],[.085,.66]]);
function link(m,a,b){const d=b.clone().sub(a),l=d.length();m.position.copy(a).addScaledVector(d,.5);m.scale.y=max(.4,l/.3*.9);m.quaternion.setFromUnitVectors(V(0,1,0),d.multiplyScalar(1/max(l,1e-6)))}
function knee(a,b,l,dir){const d=a.distanceTo(b)/2,h=sqrt(max(.0004,l*l-d*d));return a.clone().add(b).multiplyScalar(.5).addScaledVector(dir,h)}
// 눈 결정 무늬: 드레스 자락과 망토에 쓴다
function flakeTex(base,line,n,edge){const c=document.createElement('canvas');c.width=c.height=512;const g=c.getContext('2d'),G=g.createLinearGradient(0,0,0,512);base.forEach((b,i)=>G.addColorStop(i/(base.length-1),b));g.fillStyle=G;g.fillRect(0,0,512,512);g.strokeStyle=line;g.lineCap='round';
 const flake=(x,y,r)=>{g.lineWidth=max(1.5,r*.09);for(let a=0;a<6;a++){g.save();g.translate(x,y);g.rotate(a*PI/3);g.beginPath();g.moveTo(0,0);g.lineTo(0,-r);for(const[p,l]of[[.45,.3],[.72,.22]])for(const q of[-1,1]){g.moveTo(0,-r*p);g.lineTo(q*r*l,-r*(p+l*.75))}g.stroke();g.restore()}};
 for(let i=0;i<n;i++){const v=pow(hash(i*3+2),.7);flake(hash(i*5+1)*512,30+v*450,10+v*34*hash(i+8)+6)}g.fillStyle='#fff';for(let i=0;i<260;i++){g.globalAlpha=.35+hash(i)*.6;g.beginPath();g.arc(hash(i+3)*512,hash(i+77)*512,.8+hash(i+5)*1.9,0,7);g.fill()}g.globalAlpha=1;if(edge){g.fillStyle=edge;g.fillRect(0,496,512,16)}const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=8;return t}
// 매 순간 모양이 바뀌는 천. f(가로 0~1, 세로 0~1)이 점의 자리를 준다
function cloth(nu,nv,mat){const g=new T.BufferGeometry(),n=(nu+1)*(nv+1),uv=new Float32Array(n*2),ix=[];for(let j=0,k=0;j<=nv;j++)for(let i=0;i<=nu;i++,k++){uv[k*2]=i/nu;uv[k*2+1]=1-j/nv;if(i<nu&&j<nv)ix.push(k,k+nu+1,k+1,k+1,k+nu+1,k+nu+2)}g.setAttribute('position',new T.BufferAttribute(new Float32Array(n*3),3));g.setAttribute('uv',new T.BufferAttribute(uv,2));g.setIndex(ix);const m=new T.Mesh(g,mat);m.frustumCulled=false;m.castShadow=true;
 m.shape=f=>{const p=g.attributes.position;for(let j=0,k=0;j<=nv;j++)for(let i=0;i<=nu;i++,k++){const v=f(i/nu,j/nv);p.setXYZ(k,v[0],v[1],v[2])}p.needsUpdate=true;g.computeVertexNormals()};return m}
class Hero{
 constructor(k){const c=this.k=k,G=()=>new T.Group();this.root=G();this.pivot=G();this.pivot.position.y=1;this.in=G();this.in.position.y=-1;this.root.add(this.pivot);this.pivot.add(this.in);
  const skin=std(c.skin,.65);skin.emissive.set(c.skin);skin.emissiveIntensity=.24;const hair=std(c.hair,.75),coat=std(c.coat,.6),coat2=std(c.coat2,.6),pants=std(c.pants,.7),hat=std(c.hat,.95),dark=std('#1b2036',.35),wh=std('#ffffff',.5),grip=std(c.ice?'#d9f1ff':'#262b40',.6),pack0=std(c.pack,.85);
  this.hip=G();this.in.add(this.hip);this.hip.add(mesh(ball,pants,0,0,.01,.185,.17,.155),mesh(ball,pants,-.08,-.05,.06,.115,.13,.12),mesh(ball,pants,.08,-.05,.06,.115,.13,.12));
  const t=this.torso=G();this.in.add(t);t.add(mesh(COAT,coat,0,0,0,c.santa?1.1:c.ice?.9:1,1,c.santa?.92:c.ice?.66:.72),...(c.ice||c.santa?[]:[mesh(new T.TorusGeometry(.207,.014,8,32),coat2,0,-.13,0,1,.73,1,PI/2),mesh(new T.TorusGeometry(.222,.022,8,32),coat2,0,.27,0,1,.73,1.6,PI/2)]),mesh(ball,coat,0,.55,.1,.13,.09,.09));
  for(const q of[-1,1]){t.add(mesh(ball,c.ice?coat2:coat,q*.2,.475,0,.092,.09,.092));if(!c.ice&&!c.santa)t.add(mesh(box,coat2,q*.1,.03,-.15,.075,.012,.012,0,0,q*.35))}
  const PR=[[-.17,.2],[-.1,.212],[.06,.19],[.24,.212],[.4,.236],[.52,.205],[.6,.1]],rad=y=>{let i=0;while(i<5&&PR[i+1][0]<y)i++;return lerp(PR[i][1],PR[i+1][1],(y-PR[i][0])/(PR[i+1][0]-PR[i][0]))};if(!c.ice&&!c.santa)for(let i=0;i<22;i++){const y=-.15+i*.032;t.add(mesh(box,coat2,0,y,-rad(y)*.72-.002,.013,.036,.012));if(y>.02&&y<.5)for(const q of[-1,1])t.add(mesh(box,pack0,q*.115,y,-sqrt(rad(y)**2-.0132)*.72-.004,.034,.038,.02))}
  if(c.ice)this.dressIce(t,wh,coat,coat2);else if(c.santa)this.dressSanta(t,wh);else{const pack=std(c.pack,.85);t.add(mesh(ball,pack,0,.27,.2,.155,.235,.105),mesh(ball,pack,0,.17,.275,.11,.1,.055),mesh(capGeo(.05),coat2,0,.5,.21,1,.85,1,0,0,PI/2));}
  const s=std(c.scarf,.95);if(!c.ice)t.add(mesh(new T.TorusGeometry(.1,c.santa?.055:.045,12,24),s,0,.62,0,1.05,.95,1.1,PI/2));this.tail=c.ice||c.santa?[]:[...Array(6)].map((_,i)=>{const m=mesh(new T.BoxGeometry(.095,.022,.115),i===5?coat2:s);t.add(m);return m});
  const h=this.head=G();h.position.y=.65;t.add(h);h.add(mesh(cyl,skin,0,-.01,0,.07,.12,.07),mesh(ball,skin,0,.175,0,.172,.21,.19),mesh(ball,skin,0,.08,-.045,.122,.105,.128));
  for(const q of[-1,1])h.add(mesh(ball,skin,q*.172,.15,.005,.026,.045,.032));
  h.add(mesh(ball,skin,0,.13,-.196,.021,.025,.026),mesh(ball,skin,0,.16,-.186,.013,.035,.014));
  h.add(mesh(ball,hair,0,.19,.035,.182,.2,.178));                         // 뒷머리
  for(const q of[-1,1])h.add(mesh(ball,hair,q*.158,.19,-.06,.024,.07,.05));
  if(c.long){h.add(mesh(ball,hair,0,.08,.08,.165,.2,.12));for(const q of[-1,1])h.add(mesh(ball,hair,q*.155,.12,-.055,.028,.14,.045));for(let i=0;i<4;i++)h.add(mesh(ball,hair,-.09+i*.06,.262,-.166+abs(i-1.5)*.012,.042,.026,.022,0,0,.35))}
  else if(!c.beard)for(let i=0;i<5;i++)h.add(mesh(ball,hair,-.1+i*.05,.262,-.165+abs(i-2)*.01,.032,.03,.022,0,0,-.5));
  if(c.beard){h.add(mesh(ball,hair,0,.03,-.09,.118,.1,.098),mesh(ball,hair,0,-.05,-.1,.07,.085,.06));for(const q of[-1,1])h.add(mesh(ball,hair,q*.036,.102,-.196,.045,.017,.02,0,0,-q*.28),mesh(ball,hair,q*.135,.1,-.06,.036,.09,.06))}
  this.locks=c.long?[...Array(7)].map((_,i)=>{const m=mesh(ball,c.ice&&i===6?wh:hair,0,0,0,(c.ice?.082:.056)-i*.006,(c.ice?.07:.05)-i*.005,c.ice?.066:.075);t.add(m);return m}):[];
  const iris=std('#2b1a14',.2);
  this.eyes=[-1,1].map(q=>{const e=G();e.position.set(q*.066,.185,-.168);e.add(mesh(ball,wh,0,0,0,.034,.031,.02),mesh(ball,iris,-q*.003,-.001,-.012,.0205,.0245,.012),mesh(smallBall,wh,-q*.003+.007,.009,-.0235,.0065),mesh(capGeo(.0055),iris,0,.029,-.012,1,c.long?.2:.17,1,0,0,PI/2));h.add(e);return e});
  this.smiles=[-1,1].map(q=>{const m=mesh(new T.TorusGeometry(.027,.0075,8,16,PI),iris,q*.066,.175,-.184);h.add(m);return m});
  const brow=c.beard?std('#d9d9e0'):hair;this.brows=[-1,1].map(q=>{const b=mesh(capGeo(c.beard?.013:.0085),brow,q*.068,.238,-.176,1,.16,1,0,0,PI/2);h.add(b);return b});
  const pink=std('#f0907c',.9);for(const q of[-1,1])h.add(mesh(ball,pink,q*.1,.118,-.143,.026,.016,.012));
  this.mouth=mesh(ball,std('#7a1f2b',.8),0,.066,-.172,.03,.01,.014);this.lips=mesh(new T.TorusGeometry(.036,.006,8,16,PI),std('#a8443f'),0,.092,-.182,1,.7,1,0,0,PI);h.add(this.mouth,this.lips);
  if(c.santa)h.add(mesh(ball,hair,0,-.02,-.115,.125,.12,.075),mesh(ball,hair,-.06,-.1,-.12,.062,.085,.05,0,0,-.25),mesh(ball,hair,.06,-.1,-.12,.062,.085,.05,0,0,.25),mesh(ball,hair,0,-.15,-.125,.06,.1,.05));
  if(c.beard)this.mouth.position.z=this.lips.position.z=-.192;
  // 털모자와 고글
  if(c.ice)this.crown(h,hair,wh);else if(c.santa)this.santaHat(h,hat,wh);else{h.add(mesh(new T.SphereGeometry(1,28,14,0,PI*2,0,PI*.5),hat,0,.27,.012,.192,.185,.206),mesh(new T.TorusGeometry(.185,.03,12,32),c.long?coat:hat,0,.285,.012,1,1.07,1.25,PI/2));this.pom=mesh(jag(new T.IcosahedronGeometry(1,2),.3,3),wh,0,.48,.02,.062);h.add(this.pom);
  h.add(mesh(new T.TorusGeometry(.187,.014,8,30),dark,0,.345,.012,1,1.07,1.6,PI/2-.1));const lens=new T.MeshStandardMaterial({color:'#ff9340',roughness:.1,metalness:.55});h.add(mesh(ball,dark,0,.368,-.172,.128,.052,.04,.25),mesh(ball,lens,0,.369,-.186,.112,.04,.036,.25));}
  const limb=(r,m)=>[-1,1].map(()=>{const a=mesh(capGeo(r),m);this.in.add(a);return a});this.up=limb(c.ice?.058:c.santa?.08:.072,c.ice?coat2:coat);this.fore=limb(c.ice?.05:c.santa?.068:.06,c.ice?coat2:coat);this.thigh=limb(.098,pants);this.shin=limb(.076,pants);
  this.hand=[-1,1].map(q=>{const g=G();g.add(mesh(ball,grip,0,0,0,.056,.064,.066),mesh(ball,grip,-q*.045,.015,-.03,.022,.026,.036));this.in.add(g);return g});this.cuff=[-1,1].map(()=>{const m=c.santa?mesh(new T.CapsuleGeometry(.045,.04,8,16),coat2,0,0,0,1.75,.9,1.75):mesh(cyl,c.ice?coat:coat2,0,0,0,c.ice?.056:.064,.05,c.ice?.056:.064);this.in.add(m);return m});
  this.pole=[-1,1].map(()=>{const g=G();g.add(mesh(cyl,std('#e9eefc',.3),0,-.45,0,.011,1.12,.011),mesh(cyl,dark,0,.06,0,.02,.16,.02),mesh(cyl,std('#ff5a5f'),0,-.92,0,.045,.014,.045));this.in.add(g);return g});
  this.foot=[-1,1].map(q=>{const g=G();g.add(mesh(ball,dark,0,.085,-.05,.066,.07,.145),mesh(cyl,dark,0,c.ice?.13:.17,.01,c.ice?.06:.074,c.ice?.1:.2,c.ice?.065:.08));if(!c.ice)g.add(mesh(box,coat2,0,.15,-.07,.1,.022,.05),mesh(box,coat2,0,.22,-.055,.12,.022,.06));const s=this['ski'+q]=G(),m=std('#ffcf2e',.3);s.add(mesh(box,m,0,.018,-.08,.098,.024,1.6),mesh(box,std('#e23b3b',.4),0,.032,-.08,.032,.006,1.56));for(let i=0;i<6;i++)s.add(mesh(box,m,0,.028+i*i*.0075,-.9-i*.05,.098-i*.011,.022,.068,.12+i*.13));g.add(s);this.in.add(g);return g});
  this.cup=G();this.cup.add(mesh(cyl,wh,0,.02,0,.05,.1,.05),mesh(cyl,std('#5b3222'),0,.068,0,.043,.008,.043));this.in.add(this.cup);
  this.stick=G();this.stick.add(mesh(cyl,std('#6b4630'),0,.5,0,.011,1.1,.011));this.marsh=mesh(cyl,std('#ffffff'),0,1.04,0,.055,.095,.055);this.stick.add(this.marsh);this.in.add(this.stick);this.blink=2;this.lag=0}
 dressIce(t,wh,coat,coat2){const silver=new T.MeshStandardMaterial({color:'#f4fbff',roughness:.15,metalness:.35,emissive:'#9fd8ff',emissiveIntensity:.25});
  // 반짝이는 허리띠와 어깨의 흰 털, 가슴의 얼음 장식
  t.add(mesh(new T.TorusGeometry(.178,.014,8,36),silver,0,.02,0,1,.74,1.4,PI/2),mesh(new T.TorusGeometry(.13,.05,10,30),wh,0,.555,0,1.38,.98,.95,PI/2+.1));
  for(let i=0;i<5;i++)t.add(mesh(new T.OctahedronGeometry(1),silver,(i-2)*.052,.4-abs(i-2)*-.028,-.162+abs(i-2)*.008,.016,.03-abs(i-2)*.004,.01));t.add(mesh(new T.OctahedronGeometry(1),std('#2f8fe0',.15),0,.535,-.155,.026,.034,.014));
  this.skirt=cloth(40,9,new T.MeshStandardMaterial({map:flakeTex(['#58b4ec','#7cc8f3','#c4e9fd','#f3fbff'],'rgba(255,255,255,.85)',34,'#ffffff'),roughness:.42,metalness:.08,side:T.DoubleSide}));
  this.cape=cloth(18,12,new T.MeshStandardMaterial({map:flakeTex(['#bfe4fa','#a6daf8','#d3effd','#ffffff'],'rgba(255,255,255,.95)',30,'#ffffff'),roughness:.35,transparent:true,opacity:.8,side:T.DoubleSide,depthWrite:true}));this.in.add(this.skirt,this.cape)}
 crown(h,hair,wh){const silver=new T.MeshStandardMaterial({color:'#f4fbff',roughness:.12,metalness:.4,emissive:'#a9dcff',emissiveIntensity:.35});h.add(mesh(ball,hair,0,.262,.02,.187,.152,.19),mesh(ball,hair,-.05,.33,-.045,.135,.085,.12,.3,0,.25),mesh(ball,hair,.07,.32,-.04,.115,.08,.115,.3,0,-.35),mesh(ball,hair,0,.3,.13,.13,.11,.09));
  h.add(mesh(new T.TorusGeometry(.165,.009,8,36,PI),silver,0,.345,-.02,1,1,1,PI/2+PI-.32));for(let i=0;i<7;i++){const a=(i-3)*.33,k=1-abs(i-3)*.2;h.add(mesh(new T.OctahedronGeometry(1),silver,sin(a)*.166,.36+.03*k,-.02-cos(a)*.158,.016,.022+.045*k,.012,.1,-a,0))}this.pom=mesh(ball,wh);this.pom.visible=false;h.add(this.pom)}
 dressSanta(t,wh){const black=std('#17181d',.4),gold=new T.MeshStandardMaterial({color:'#f2c14b',roughness:.25,metalness:.6}),sack=std('#8f6440',.95),fur=(x,y,z,k)=>mesh(FUR,wh,x,y,z,k);
  t.add(mesh(ball,this.up0=std(this.k.coat,.6),0,.12,-.04,.225,.215,.2));
  t.add(mesh(new T.CylinderGeometry(.226,.262,.2,30,1,true),std(this.k.coat,.6),0,-.2,0,1,1,.9));t.children[t.children.length-1].material.side=T.DoubleSide;
  for(let i=0;i<20;i++){const a=i/20*2*PI;t.add(fur(sin(a)*.262,-.3,cos(a)*.236,.046))}for(let i=0;i<9;i++){const y=-.27+i*.085,z=-(y<.33&&y>-.06?.232-pow((y-.12)/.21,2)*.05:.19)-.004;if(abs(y-.03)>.05)t.add(fur(0,y,y>.4?-.17+(y-.4)*.3:z,.036))}
  t.add(mesh(new T.CylinderGeometry(.243,.243,.062,32,1),black,0,.035,-.012,1,1,.93));t.add(mesh(box,gold,0,.035,-.243,.105,.085,.02),mesh(box,black,0,.035,-.251,.066,.048,.014));
  // 선물 자루
  t.add(mesh(ball,sack,.02,.2,.31,.235,.27,.19),mesh(ball,sack,.0,.4,.27,.14,.13,.12),mesh(cone,sack,-.01,.56,.25,.085,.14,.075,PI),mesh(new T.TorusGeometry(.066,.016,8,20),gold,0,.5,.255,1,.9,1,PI/2));
  for(const[x,y,z,c,b,a]of[[-.06,.62,.27,'#2f9e62','#ffd84d',.3],[.07,.6,.24,'#3f7fe0','#ffffff',-.25]])t.add(mesh(box,std(c,.6),x,y,z,.105,.105,.105,.2,a,a),mesh(box,std(b,.5),x,y,z,.11,.111,.026,.2,a,a));
  t.add(mesh(new T.TorusGeometry(.2,.02,8,26,PI),sack,.0,.36,.03,1.02,.86,1,0,PI/2,-.35))}
 santaHat(h,hat,wh){h.add(mesh(new T.SphereGeometry(1,28,14,0,PI*2,0,PI*.5),hat,0,.27,.012,.19,.2,.204));for(let i=0;i<22;i++){const a=i/22*2*PI;h.add(mesh(FUR,wh,sin(a)*.186,.285+cos(a)*-.012,.012+cos(a)*.203,.05))}
  const g=this.tip=new T.Group();g.position.set(0,.4,.03);h.add(g);let x=0,y=0,z=0;for(let i=0;i<9;i++){const u=i/8;g.add(mesh(ball,hat,x,y,z,lerp(.152,.045,pow(u,.8))));x+=.012+.022*u;y+=lerp(.045,-.055,u);z+=.02+.03*u}this.pom=mesh(FUR,wh,x+.01,y-.02,z,.072);g.add(this.pom);
  for(const q of[-1,1])h.add(mesh(new T.TorusGeometry(.048,.006,8,24),new T.MeshStandardMaterial({color:'#f2c14b',roughness:.25,metalness:.6}),q*.066,.182,-.196));h.add(mesh(cyl,std('#f2c14b',.3),0,.19,-.205,.004,.04,.004,0,0,PI/2))}
 // 치마는 두 다리를 감싸고, 망토는 바람에 날린다
 drape(o,t,hy,hz,kn,an,t2){const w=o.wind||0,mx=(an[0].x+an[1].x)/2,ay=min(an[0].y,an[1].y)-.07,sx=abs(an[0].x-an[1].x)/2,kz=min(kn[0].z,kn[1].z),kx=max(abs(kn[0].x),abs(kn[1].x)),ky=(kn[0].y+kn[1].y)/2,az0=min(an[0].z,an[1].z),az1=max(an[0].z,an[1].z),top=hy+.15,wz=hz-.01,vk=unit((top-ky)/max(.05,top-ay));
  this.skirt.shape((u,v)=>{const a=u*2*PI,sq=1-.45*v,s1=Math.sign(sin(a))*pow(abs(sin(a)),1-.2*v),c0=cos(a),c1=c0<0?-pow(-c0,sq):c0,y=lerp(top,ay,v),m=v<vk?ease(v/max(.01,vk)):1,fr=v<vk?lerp(wz-.125,kz-.15,m):lerp(kz-(o.sit?.2:.15),az0-(o.sit?.27:.2),(v-vk)/max(.01,1-vk)),bk=lerp(wz+.125,max(az1,wz)+.2+.14*w,pow(v,.8))+(v>.5?this.lag*-.004:0),rx=lerp(.17,max(kx+.17,sx+.22),ease(v*1.7))+.05*v,f=1+(.05*sin(a*9)+.035*sin(a*5+t*(5+w*6)+v*3)*(.4+w))*v;
   return[mx*v+s1*rx*f,y+(o.sit?.02:0)+.02*v*sin(a*9+1),(fr+bk)/2+c1*(bk-fr)/2*f]});
  const M=t2.matrix,p=V();this.cape.shape((u,v)=>{const q=u*2-1,wd=lerp(.2,.4+.08*w,ease(v*1.2));p.set(q*.2,.5-abs(q)*.035,.1-abs(q)*.07).applyMatrix4(M);const L=v*(o.sit?.62:.98),lift=o.sit?.12:.38+.42*w,wv=sin(t*(5+w*5)-v*4+q*1.3)*.07*v*(.35+w);
   return[p.x*(wd/.2)*(1+.04*sin(q*9+t*3)*v)+sin(t*2.3-v*2)*.03*v,max(.06,p.y-L*(1-lift*.62)-this.lag*.035*v+wv*.6),p.z+.07*ease(v*3)+L*lift+(1-q*q)*.06*v+wv+.02*cos(q*13)*v]})}
 pose(o,t,dt){const c=o.c,hy=lerp(.9,.43,c)+(o.hop||0),hz=.3*c;this.hip.position.set(0,hy,hz);const t2=this.torso;t2.position.set(0,hy+.12,hz-.01);t2.rotation.set(-(.1+.66*c)*(o.sit?-.12:1)+(o.bend||0),o.twist||0,0);t2.updateMatrix();
  this.head.rotation.set((.08+.52*c)*(o.sit?.1:1)-(o.bend||0)*.8+(o.nod||0),o.look||0,(o.tilt||0));this.lag+=(max(-9,min(9,o.vy||0))-this.lag)*min(1,dt*7);const w=o.wind||0;
  if(this.tip)this.tip.rotation.set(-.1*w-this.lag*.03+.05*sin(t*7)*w,0,.06*sin(t*5)*w-.1);else this.pom.position.set(sin(t*9)*.007*w,.48-max(-3,min(3,this.lag))*.006,.02+.015*w);
  const flow=(list,x,y,z,a,len,ph,sx)=>{let p=V(x,y,z);list.forEach((m,i)=>{const v=sin(t*(6+w*7)-i*.85+ph)*(.12+.1*w),d=V(sx+v*.7,-sin(a)*(1-.1*i)+v*.5+this.lag*.05,cos(a)+.2).normalize();m.position.copy(p).addScaledVector(d,len/2);m.quaternion.setFromUnitVectors(V(0,0,1),d);p=p.addScaledVector(d,len)})};
  flow(this.tail,.08,.62,.08,1.05-w*.65,.105,0,.55);flow(this.locks,this.k.ice?0:-.02,this.k.ice?.78:.72,this.k.ice?.225:.17,(this.k.ice?1:1.25)-w*(this.k.ice?.12:.7),this.k.ice?.088:.075,1.5,this.k.ice?-.05:-.12);
  this.blink-=dt;if(this.blink<-.13)this.blink=1.6+random()*3;this.smiles.forEach(m=>m.visible=!!o.happy);const lid=this.blink<0?.1:o.wow?1.25:1;this.eyes.forEach(e=>{e.visible=!o.happy;e.scale.y=lid});this.brows.forEach((b,i)=>{b.position.y=.238+(o.wow?.02:0);b.rotation.z=PI/2+(i?-1:1)*(o.effort?-.4:o.wow?.25:.06)});const open=o.wow?1:o.happy?.7:o.effort?.3:0;this.mouth.visible=open>0;this.lips.visible=!open;this.mouth.scale.set(.022+.014*open,.006+.03*open,.014);
  const KN=[],AN=[];for(let i=0;i<2;i++){const q=i?1:-1,f=o.feet[i],fx=f[0]*.75,an=V(fx,f[1]+.18,f[2]+.01),hp=V(q*.095,hy-.03,hz),kn=knee(hp,an,.4,V(q*.22,.1,-1).normalize());KN.push(kn);AN.push(an);link(this.thigh[i],hp,kn);link(this.shin[i],kn,an);this.foot[i].position.set(fx,f[1],f[2]);this.foot[i].rotation.set(f[3]||0,f[4]||0,f[5]||0);this['ski'+q].visible=!o.sit;
   const sh=V(q*.21,.47,0).applyMatrix4(t2.matrix),hd=V(o.hands[i][0]*.85,o.hands[i][1]*(o.sit?1.08:1.24),o.hands[i][2]);if(sh.distanceTo(hd)>.57)hd.sub(sh).setLength(.57).add(sh);const el=knee(sh,hd,.295,V(q*.8,-.55,.35).normalize());link(this.up[i],sh,el);link(this.fore[i],el,hd);this.hand[i].position.copy(hd);const cu=this.cuff[i];cu.position.copy(hd).lerp(el,.2);cu.quaternion.copy(this.fore[i].quaternion);const P=this.pole[i];P.visible=!o.sit&&!o.free;P.position.copy(hd);P.rotation.set(o.pole??-.75,0,q*(o.poleOut??.12))}
  if(this.skirt)this.drape(o,t,hy,hz,KN,AN,t2);
  this.cup.visible=this.stick.visible=!!o.sit;if(o.sit){this.cup.position.copy(this.hand[0].position).add(V(0,.05,-.05));this.stick.position.copy(this.hand[1].position);this.stick.rotation.set(-1.32+sin(t*1.2)*.03,.32,0,'YXZ')}}}
let heroes=KINDS.map(k=>{const h=new Hero(k);h.root.visible=false;scene.add(h.root);return h}),hero=heroes[0];

/* ---------- 모닥불 쉼터 ---------- */
const camp=new T.Group();camp.visible=false;scene.add(camp);const flames=[];let fireL,tent,hut;
{const pad=mesh(new T.CylinderGeometry(4.6,8,2.4,36),new T.MeshLambertMaterial({color:0xf4f8ff}),0,-1.2,0);pad.receiveShadow=true;camp.add(pad);
 const w=std('#7a4d31'),e=std('#d9a673');for(let i=0;i<5;i++)camp.add(mesh(cyl,w,cos(i*1.26)*.2,.12,1.55+sin(i*1.26)*.2,.07,.8,.07,1.1,i*1.26,0));
 const g=new T.Group();g.position.set(0,.24,-.25);g.add(mesh(cyl,w,0,0,0,.24,2.3,.24,0,0,PI/2),mesh(cyl,e,-1.16,0,0,.225,.02,.225,0,0,PI/2),mesh(cyl,e,1.16,0,0,.225,.02,.225,0,0,PI/2),mesh(ball,new T.MeshLambertMaterial({color:0xffffff}),-.8,.2,0,.38,.09,.22));camp.add(g);
 for(let i=0;i<9;i++)camp.add(mesh(jag(new T.IcosahedronGeometry(1,1),.4,i),std('#70778b'),cos(i*.7)*.62,.06,1.55+sin(i*.7)*.62,.15,.12,.15));
 for(const[c,s]of[['#ff5a1f',1],['#ff9a2b',.72],['#ffe27a',.42]])for(let i=0;i<3;i++){const f=new T.Mesh(cone,new T.MeshBasicMaterial({color:c,transparent:true,opacity:.92}));f.k=[s,i];camp.add(f);flames.push(f)}
 fireL=new T.PointLight(0xffa050,0,16,1.6);fireL.intensity=0;scene.add(fireL);
 for(const q of[0,1]){const s=mesh(box,std('#ffcf2e',.3),1.75+q*.22,.8,-.7,.14,1.7,.04,.08,0,q*.12-.06);camp.add(s)}
 tent=new T.Mesh(merge([[new T.ConeGeometry(1.5,1.9,4,1),'#e4573d',at(-2.55,.9,-1.7,1,1,1.15,0,PI/4)],[new T.ConeGeometry(1.52,.8,4,1),'#ffffff',at(-2.55,1.52,-1.7,.66,1,.76,0,PI/4)]]),vmat);tent.castShadow=true;camp.add(tent);hut=new T.Group();const hm=new T.Mesh(HOUSES[1],vmat);hm.castShadow=true;hut.add(hm,new T.Mesh(lights,glow));hut.position.set(-2.4,-.35,-6.2);hut.rotation.y=.35;hut.scale.setScalar(.85);hut.visible=false;camp.add(hut)}

/* ---------- 산마다 다른 실제 같은 풍경 ---------- */
const pal=a=>a.map(x=>col(x)),pole=new T.CylinderGeometry(1,1,1,7);
// 나무: 가지와 눈을 그린 그림을 세 방향으로 겹쳐 세운다
function picture(w,h,edge,draw){const c=document.createElement('canvas');c.width=w;c.height=h;const g=c.getContext('2d');g.fillStyle=edge;g.fillRect(0,0,w,h);g.lineCap='round';let k=1;draw(g,w,h,()=>hash(k++*1.37));const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=4;return new T.MeshLambertMaterial({map:t,alphaTest:.42})}
const shade=(c,k)=>{const q=col(c).multiplyScalar(k);return'#'+q.getHexString()};
function firPic(seed,dark,light,snow,slim=1){return picture(256,512,'rgba(40,60,55,.012)',(g,w,h,R0)=>{const R=()=>R0()*.999+0*seed;for(let i=0;i<seed*7;i++)R0();g.strokeStyle='#4a382c';g.lineWidth=11;g.beginPath();g.moveTo(w/2,h);g.lineTo(w/2,h*.2);g.stroke();
 for(let k=46;k>=0;k--){const t=k/46,y=14+t*(h-74),W=(5+pow(t,.86)*w*.45)*slim*(.78+R()*.34);for(let b=0;b<9+t*13;b++){const q=R()*2-1,x1=w/2+q*W,dr=8+abs(q)*W*.36+R()*9,x0=w/2+q*W*.18,y1=y+dr;
  g.strokeStyle=shade(R()<.5?dark:light,.62+R()*.45+(1-abs(q))*-.12);g.lineWidth=2+R()*3;g.beginPath();g.moveTo(x0,y);g.quadraticCurveTo((x0+x1)/2,y+dr*.35,x1,y1);g.stroke();
  for(let n=0;n<5;n++){const u=.35+n*.16,nx=x0+(x1-x0)*u,ny=y+dr*u*u*.9;g.lineWidth=1.3;g.beginPath();g.moveTo(nx,ny);g.lineTo(nx+(R()-.5)*9,ny+5+R()*8);g.stroke()}
  if(R()<snow){g.strokeStyle=R()<.35?'#c9d6e6':'#f4f8fc';g.lineWidth=2+R()*4.4*snow;const u0=.35+R()*.25;g.beginPath();g.moveTo(x0+(x1-x0)*u0,y+dr*u0*u0-2);g.quadraticCurveTo(x0+(x1-x0)*.8,y+dr*.6-3,x1,y1-3);g.stroke()}}}})}
function barePic(seed,bark,rime,spread=1){return picture(384,512,rime?'rgba(236,243,250,.012)':'rgba(90,76,66,.012)',(g,w,h,R)=>{for(let i=0;i<seed*11;i++)R();const go=(x,y,a,l,t)=>{if(t<.55||l<5)return;const nx=x+cos(a)*l,ny=y+sin(a)*l;g.strokeStyle=shade(bark,.75+R()*.4);g.lineWidth=t;g.beginPath();g.moveTo(x,y);g.lineTo(nx,ny);g.stroke();
  if(rime&&t<9){g.strokeStyle=R()<.3?'#cfdcec':'#f7fbff';g.lineWidth=max(1.8,t*.8+1.2);g.beginPath();g.moveTo(x,y-1.5);g.lineTo(nx,ny-1.5);g.stroke()}else if(!rime&&R()<.5&&abs(cos(a))>.45){g.strokeStyle='#eef3f9';g.lineWidth=max(1,t*.45);g.beginPath();g.moveTo(x,y-t*.4);g.lineTo(nx,ny-t*.4);g.stroke()}
  const n=t>10?2:R()<.55?3:2;for(let i=0;i<n;i++)go(nx,ny,a+((i-(n-1)/2)*.62+(R()-.5)*.5)*spread,l*(.7+R()*.2),t*(.6+R()*.12))};go(w/2,h,-PI/2,h*.2,17)})}
function card(w,h){const P=[],N=[],U=[];for(let i=0;i<6;i++){const a=i*PI/3,x=cos(a)*w/2,z=sin(a)*w/2;for(const[s,y,u,v]of[[-1,0,0,0],[1,0,1,0],[1,h,1,1],[-1,0,0,0],[1,h,1,1],[-1,h,0,1]]){P.push(x*s,y-.12,z*s);N.push(0,.94,.34);U.push(u,v)}}const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('normal',new T.Float32BufferAttribute(N,3));g.setAttribute('uv',new T.Float32BufferAttribute(U,2));return g}
const FIR=card(3.3,5.6),TALL=card(3,6.6),OAK=card(4.4,5.4);
const PIC={fir:firPic(1,'#24402f','#3b5a41',.34),fir2:firPic(4,'#1f392b','#34533c',.5,.86),snowy:firPic(2,'#2c4638','#46644d',.85),snowy2:firPic(6,'#263f33','#3f5c48',.95,.84),birch:barePic(1,'#8b7f76',0,.8),oak:barePic(3,'#54463d',0,1.12),rime:barePic(2,'#6d675f',1,1.05),rime2:barePic(5,'#6d675f',1,.86),thin:firPic(8,'#33473a','#50634c',.3,.6)};
// 바위: 매끈한 공을 능선 무늬로 깎고, 위를 보는 면에만 눈을 얹는다
function stone(seed,cols,{sx=1,sy=1,rough=.5,snow=.62,seg=26,ice=0}={}){const g=new T.SphereGeometry(1,seg,Math.round(seg*.7)),p=g.attributes.position,C=pal(cols.length<3?[cols[0],cols[0],cols[0]]:cols);for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),a=1-abs(noise(x*1.7+seed,z*1.7+y*1.1)),b=noise(x*4+seed*3+y*3,z*4-y*2),e=1-abs(noise(x*7-y*4+seed,z*7+y*5)),k=1+rough*((a-.65)*.9+b*.26+(e-.6)*.24);p.setXYZ(i,x*k*sx,(ice?Math.sign(y)*pow(abs(y),.6):y)*k*sy,z*k*sx)}g.computeVertexNormals();
 return merge([[g,(nx,ny,nz,y)=>{const s=unit((ny-snow+noise(nx*5+seed,nz*5+y)*.2)*6);return tmpC.copy(C[0]).lerp(C[1],unit(noise(nx*3+y*2.4,nz*3+seed)*.9+.5)).lerp(C[2],unit(noise(y*5+seed,nx*2)*1.3-.1)).lerp(white,s).clone()}]])}
const FENCE=merge([...[-2,0,2].flatMap((z,i)=>[[pole,'#6b5a4a',at(0,.5,z,.085,1.3,.085,0,0,(hash(i)-.5)*.12)],[pole,'#eef3f8',at(0,1.17,z,.1,.07,.1)]]),[pole,'#7a6856',at(0,.55,0,.05,4.3,.05,PI/2)],[pole,'#7a6856',at(0,.95,0,.05,4.3,.05,PI/2)],[box,'#eef3f8',at(0,1.01,0,.07,.04,4.1)]]);
const LOGS=merge([[0,.32,-.36],[0,.32,.36],[0,.95,0]].flatMap(([x,y,z])=>[[cyl,'#5d4636',at(x,y,z,.34,2.6,.34,0,0,PI/2)],[cyl,'#b99a76',at(1.31,y,z,.3,.02,.3,0,0,PI/2)],[cyl,'#b99a76',at(-1.31,y,z,.3,.02,.3,0,0,PI/2)]]).concat([[ball,'#f1f5fa',at(0,1.27,0,1.25,.12,.36)]]));
const CAIRN=merge([[1,.2,.24],[.82,.6,.22],[.64,.98,.19],[.47,1.3,.16],[.31,1.57,.13],[.17,1.78,.12]].map(([w,y,h],i)=>[stone(i,['#6f7276','#85888b','#5b5e62'],{snow:2,rough:.3,seg:12}),(x,yy,z)=>col(['#73767a','#888b8e','#606367'][i%3]),at((hash(i)-.5)*.1,y,0,w,h,w*.9)]).concat([[ball,'#f1f5fa',at(0,1.9,0,.2,.06,.18)]]));
// 눈길 표시 막대와 이정표
const POLE=merge([[pole,'#8a6a4c',at(0,1.1,0,.06,2.3,.06)],[pole,'#c43a35',at(0,1.9,0,.068,.4,.068)],[box,'#7b5d42',at(.42,1.5,0,.95,.26,.06,0,0,.03)],[box,'#f1f5fa',at(.42,1.65,0,.97,.05,.1,0,0,.03)]]);
/* 먼 산: 능선 잡음으로 만든 지형 하나. 바위, 눈, 숲은 화면 점마다 경사와 높이를 보고 칠한다. */
const mtU={dir:skyU.dir,sun:skyU.sun,hor:skyU.hor,sky:{value:now.sky},gnd:{value:now.gnd},si:{value:1},hi:{value:1}};
const ridge=(x,y)=>pow(1-abs(noise(x,y)),1.6),deg=PI/180;
// u: 정면에서 몇 도 옆인지, D: 거리. 봉우리 하나의 중심에서 얼마나 떨어졌는지를 0~1로 돌려준다
const away=(u,D,u0,D0,rx,rz=rx)=>hypot((u-u0)*deg*D0/rx,(D-D0)/rz);
function range(o){const A=440,B=104,g=new T.BufferGeometry(),n=(A+1)*(B+1),P=new Float32Array(n*3),H=new Float32Array(n),X=new Float32Array(n),ix=[];let k=0,lo=9,hi=-9;const ang=a=>{const q=a/A*2-1;return Math.sign(q)*pow(abs(q),1.8)*1.8},dist=b=>720+pow(b/B,1.05)*1250;
 for(let b=0;b<=B;b++)for(let a=0;a<=A;a++,k++){const an=ang(a)-PI/2,D=dist(b),x=cos(an)*D,z=sin(an)*D;let f=o.freq/1000,am=1,s=0,w=1;const wx=fbm(x*f*.8+o.seed,z*f*.8)*.45,wz=fbm(x*f*.8-o.seed,z*f*.8+9)*.45;for(let i=0;i<6;i++){let v=noise(x*f+wx+o.seed*3.1+i*7.7,z*f+wz-i*3.3);v=o.soft?v*.5+.5:pow(1-abs(v),1.7);s+=v*am*w;w=o.soft?1:unit(v*1.35);f*=2.05;am*=o.gain}
  P[k*3]=x;P[k*3+2]=z;H[k]=s;lo=min(lo,s);hi=max(hi,s);if(a<A&&b<B){const q=k,r=k+A+1;ix.push(q,q+1,r,r,q+1,r+1)}}
 k=0;for(let b=0;b<=B;b++)for(let a=0;a<=A;a++,k++){const t=b/B,D=dist(b),x=P[k*3],z=P[k*3+2],s=pow(unit((H[k]-lo)/(hi-lo)),o.pow),env=lerp(o.foot,1,ease(unit(t/.62)))*ease(unit(t/.12));let y=s*env*o.low;y=o.shape(ang(a)/deg,D,y,x,z);if(y.length){X[k]=y[1];y=y[0]}H[k]=y/o.h;P[k*3+1]=-250+y}
 g.setAttribute('position',new T.BufferAttribute(P,3));g.setAttribute('ht',new T.BufferAttribute(H,1));g.setAttribute('ex',new T.BufferAttribute(X,1));g.setIndex(ix);g.computeVertexNormals();
 const u={...mtU,rock:{value:col(o.rock)},rock2:{value:col(o.rock2)},wood:{value:col(o.wood||'#26382f')},line:{value:o.line},strata:{value:o.strata||0},streak:{value:o.streak||0},cover:{value:o.snow},haze:{value:o.haze}};
 return new T.Mesh(g,new T.ShaderMaterial({side:2,fog:false,uniforms:u,vertexShader:'attribute float ht,ex;varying vec3 p,n;varying float h,e;void main(){e=ex;p=position;n=normal;h=ht;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
 fragmentShader:`varying vec3 p,n;varying float h,e;uniform vec3 dir,sun,hor,sky,gnd,rock,rock2,wood;uniform float si,hi,line,cover,haze,strata,streak;
 float r(vec3 a){a=fract(a*.3183099+.1);a*=17.;return fract(a.x*a.y*a.z*(a.x+a.y+a.z));}
 float v(vec3 a){vec3 i=floor(a),f=fract(a);f=f*f*(3.-2.*f);return mix(mix(mix(r(i),r(i+vec3(1,0,0)),f.x),mix(r(i+vec3(0,1,0)),r(i+vec3(1,1,0)),f.x),f.y),mix(mix(r(i+vec3(0,0,1)),r(i+vec3(1,0,1)),f.x),mix(r(i+vec3(0,1,1)),r(i+vec3(1,1,1)),f.x),f.y),f.z);}
 float f3(vec3 a){return v(a)*.55+v(a*2.1)*.29+v(a*4.3)*.16;}
 void main(){vec3 N=normalize(n);if(N.y<0.)N=-N;vec3 q=vec3(p.x*.06,p.y*.02,p.z*.06);float a=f3(q),b=f3(q+vec3(.35,0,0)),c=f3(q+vec3(0,.35,0)),d=f3(q+vec3(0,0,.35));
 vec3 m=normalize(N-vec3(b-a,(c-a)*.5,d-a)*1.25);float g=f3(vec3(p.x*.03,p.y*.11,p.z*.03));
 float s=smoothstep(-.03,.1,mix(N.y,m.y,.55)-(1.-cover-e)+(a-.5)*.3+(h-.5)*.14);
 vec3 col=mix(rock,rock2,smoothstep(.3,.7,g))*(.7+.6*a);col*=1.-streak*smoothstep(.45,.75,f3(vec3(p.x*.11,p.y*.012,p.z*.11)))*.4;float bd=h+(a-.5)*.05;col=mix(col,vec3(.72,.56,.36),strata*step(e,-.1)*smoothstep(.84,.86,bd)*smoothstep(.925,.905,bd)*.75);col=mix(col,vec3(.93,.955,.99),s);
 float t=v(p*.33),w=smoothstep(.05,-.05,h-line+(a-.5)*.32)*smoothstep(.3,.5,N.y+.12);col=mix(col,mix(wood*(.55+t*.9),vec3(.86,.9,.95),smoothstep(.62,.85,t)*.55),w*.93);
 vec3 L=sun*si*max(dot(m,dir),0.)*.42+mix(gnd,sky,m.y*.5+.5)*hi*.3;col*=L;
 float far=smoothstep(700.,2000.,length(p.xz));col=mix(col,hor,clamp(haze*(.25+.75*far)+.45*exp(-max(h,0.)*7.)*haze,0.,.9));gl_FragColor=vec4(col,1.);
 #include <colorspace_fragment>
 }`}))}
const DAY=[['#2f6fb4','#bdd7ee'],['#465f92','#f0b993'],['#070d20','#26364f'],['#8d9cae','#d6dde5']];
// 소나무: 굽은 붉은 줄기와 층층이 얹힌 솔잎
function sonamu(seed){return picture(384,512,'rgba(38,58,44,.012)',(g,w,h,R)=>{for(let i=0;i<seed*13;i++)R();const q=R()<.5?-1:1,X=t=>w/2+q*(sin(t*3.6)*26-t*16),Y=t=>h-t*h*.8;for(let i=0;i<40;i++){const t=i/40;g.strokeStyle=shade(t>.35?'#a5603f':'#6b4836',.75+R()*.35);g.lineWidth=20*(1-t*.72);g.beginPath();g.moveTo(X(t),Y(t));g.lineTo(X(t+.03),Y(t+.03));g.stroke()}
 const tuft=(x,y,a,b)=>{for(let i=0;i<a*b*.16;i++){const c=R()*6.3,d=sqrt(R()),px=x+cos(c)*d*a,py=y+sin(c)*d*b;g.strokeStyle=shade(R()<.5?'#2f4d35':'#456a45',.6+R()*.5-(py-y)/b*.18);g.lineWidth=1.5+R()*1.4;g.beginPath();g.moveTo(px,py);g.lineTo(px+(R()-.5)*15,py-4-R()*9);g.stroke()}for(let i=0;i<a*.75;i++){const px=x+(R()*2-1)*a*.86;g.strokeStyle=R()<.3?'#cbd8e6':'#f5f9fd';g.lineWidth=3+R()*4;const py=y-b*.62*sqrt(max(0,1-pow((px-x)/a,2)))-R()*5;g.beginPath();g.moveTo(px,py);g.lineTo(px+(R()-.5)*18,py+1);g.stroke()}};
 for(const[t,d,a]of[[.46,-1,74],[.55,1,84],[.68,-1,82],[.78,1,72],[.9,-.3,70],[1,.2,56]]){const x=X(t),y=Y(t),ex=x+d*(58+R()*26),ey=y-14-R()*12;g.strokeStyle='#8a5238';g.lineWidth=6;g.beginPath();g.moveTo(x,y);g.quadraticCurveTo((x+ex)/2,y+6,ex,ey);g.stroke();tuft(ex,ey-8,a,27+R()*8)}})}
const PINE=card(4.6,5.6);Object.assign(PIC,{pine:sonamu(1),pine2:sonamu(4),rimefir:firPic(3,'#4a6156','#6b8274',1.25,.92),birchw:barePic(4,'#ece8df',0,.62)});
// 북한산성 성곽
const WALL=merge([...[0,1,2].flatMap(j=>[...Array(6)].map((_,i)=>[jag(box,.05,i+j*9),['#8f8a80','#a39d92','#7c776e'][floor(hash(i*3+j*7)*3)],at((hash(i+j*5)-.5)*.06,.2+j*.46,-1.95+i*.78+(j%2)*.12,.8,.45,.76)])),...[-1.75,-.58,.58,1.75].flatMap(z=>[[box,'#958f85',at(0,1.72,z,.55,.55,.8)],[box,'#f3f7fb',at(0,2.03,z,.62,.1,.86)]]),[box,'#f3f7fb',at(.28,1.47,0,.3,.08,4.6)]]);
// 돌하르방
const HARU=(()=>{const c='#5a5b5e',d='#6b6c70',e='#434447',L=[[cyl,c,at(0,.75,0,.46,1.5,.38)],[ball,c,at(0,1.35,0,.52,.35,.42)],[ball,d,at(0,1.95,0,.42,.5,.4)],[cyl,e,at(0,2.3,0,.5,.12,.47)],[ball,e,at(0,2.42,0,.37,.3,.35)],[ball,'#f1f5fa',at(0,2.62,0,.3,.13,.28)],[ball,d,at(0,1.92,.4,.11,.2,.12)],[ball,e,at(0,1.67,.36,.17,.035,.06)]];for(const q of[-1,1])L.push([ball,d,at(q*.18,2.06,.32,.14,.15,.11)],[ball,e,at(q*.18,2.06,.41,.06,.07,.04)],[ball,d,at(q*.44,1.93,0,.07,.26,.1)],[cyl,d,at(q*.4,1.05,.2,.11,.75,.11,0,0,q*.35)],[ball,d,at(q*.17,q>0?.95:1.18,.38,.2,.1,.08)]);return merge(L)})();
// 히말라야: 오색 깃발 룽다, 야크
const FLAGS=merge([...[-1,1].flatMap(q=>[[pole,'#7d6650',at(q*3.4,3.4,0,.08,10.4,.08)],[stone(q+3,['#5d6066','#777b82','#4a4d52'],{snow:.6}),(x,y,z)=>y>.6?white:col('#666a70'),at(q*3.4,-1.2,0,.7,1,.7)]]),...[...Array(26)].flatMap((_,i)=>{const t=(i+.5)/26*2-1,x=t*3.4,y=8.4-1.1*(1-t*t);return[[box,['#2b62b8','#f4f4f0','#c9362f','#2f8f4e','#eebb2f'][i%5],at(x,y-.3,.02*sin(i*2),.23,.4,.03,.12*sin(i*1.7),0,t*.36)],[box,'#d8d2c4',at(x,y,0,.29,.03,.03,0,0,t*.38)]]})]);
const YAK=merge([[ball,'#3a2a22',at(0,1.12,0,.48,.5,.95)],[ball,'#2c201a',at(0,.78,0,.5,.4,.92)],[ball,'#3a2a22',at(0,1.5,.35,.36,.34,.42)],[ball,'#33251e',at(0,1.2,1.05,.24,.28,.34)],[ball,'#8d7a6c',at(0,1.08,1.32,.14,.12,.1)],[ball,'#c9362f',at(0,1.62,-.05,.4,.08,.4)],...[-1,1].flatMap(q=>[[pole,'#2c201a',at(q*.26,.3,.5,.1,.6,.1)],[pole,'#2c201a',at(q*.26,.3,-.5,.1,.6,.1)],[pole,'#d9d2c2',at(q*.3,1.45,1.02,.045,.36,.045,0,0,-q*1.2)],[pole,'#d9d2c2',at(q*.47,1.64,1.02,.035,.32,.035,0,0,-q*.15)]])]);
// 천지: 짙푸른 물과 가장자리 얼음
const lake=(()=>{const c=document.createElement('canvas');c.width=c.height=512;const g=c.getContext('2d'),G=g.createRadialGradient(256,256,40,256,256,256);G.addColorStop(0,'#123f73');G.addColorStop(.6,'#1f5d94');G.addColorStop(.86,'#4d93bd');G.addColorStop(1,'#dcebf5');g.fillStyle=G;g.fillRect(0,0,512,512);for(let i=0;i<220;i++){const a=hash(i)*6.3,d=256*(.7+.3*sqrt(hash(i+500)));g.fillStyle=`rgba(240,247,252,${.35+hash(i+90)*.55})`;g.beginPath();g.ellipse(256+cos(a)*d,256+sin(a)*d,6+hash(i+7)*24,3+hash(i+9)*7,0,0,7);g.fill()}const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;const m=new T.Mesh(new T.CircleGeometry(1,64).rotateX(-PI/2),new T.MeshLambertMaterial({map:t}));m.scale.set(330,1,215);m.position.set(0,1.6,-370);valley.add(m);return m})();
// 에베레스트 꼭대기에서 바람에 날리는 눈
function plume(){const c=document.createElement('canvas');c.width=512;c.height=128;const g=c.getContext('2d');g.fillRect(0,0,512,128);for(let i=0;i<130;i++){const u=pow(hash(i),1.3),x=u*480,q=5+u*34,y=74-u*22+(hash(i+40)-.5)*u*56,G=g.createRadialGradient(x,y,0,x,y,q);G.addColorStop(0,`rgba(255,255,255,${.3*(1-u)})`);G.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=G;g.fillRect(x-q,y-q,q*2,q*2)}const t=new T.CanvasTexture(c);const m=new T.Mesh(new T.PlaneGeometry(420,105),new T.MeshBasicMaterial({alphaMap:t,transparent:true,depthWrite:false,fog:false}));const a=-4.5*deg;m.position.set(sin(a)*1760+205,-250+812,-cos(a)*1760);return m}
/* ---------- 산마다 하나뿐인 상징 ---------- */
const flip=g=>{const f=g.clone(),x=f.index.array;for(let i=0;i<x.length;i+=3){const t=x[i];x[i]=x[i+1];x[i+1]=t}const n=f.attributes.normal;for(let i=0;i<n.count;i++)n.setXYZ(i,-n.getX(i),-n.getY(i),-n.getZ(i));return f};
// 기와지붕: 처마 끝이 들린 곡선
const giwa=(L,w,d,hh,y,x0=0,z0=0,curl=.55)=>{const g=new T.PlaneGeometry(w,d,16,12).rotateX(-PI/2),p=g.attributes.position;for(let i=0;i<p.count;i++){const a=abs(p.getX(i))/(w/2),b=abs(p.getZ(i))/(d/2);p.setY(i,hh*pow(1-b,1.35)+curl*pow(a,3)*(.35+.65*b)+.12*b*b)}g.computeVertexNormals();
 const f=(nx,ny,nz,yy,x,z)=>noise(x*.8+3,z*.9)>-.22&&abs(z-z0)<d*.43?white:col(sin(x*7)>0?'#3c424b':'#59616c');L.push([g,f,at(x0,y,z0)],[flip(g),'#6b4a38',at(x0,y-.12,z0)],[box,'#e9edf2',at(x0,y+hh+.1,z0,w*.8,.2,.34)]);return L};
const hanok=(wall,wood)=>{const L=[[box,'#a09a90',at(0,.3,0,5,.6,4.9)],[box,wall,at(0,1.65,0,4.4,2.1,4)]];for(const x of[-2.1,-.72,.72,2.1])L.push([cyl,wood,at(x,1.65,2.12,.12,2.2,.12)]);L.push([box,wood,at(0,2.62,2.1,4.7,.2,.24)],[box,wood,at(0,.72,2.25,4.7,.12,.7)]);for(const x of[-1.41,0,1.41])L.push([box,'#ead9b0',at(x,1.6,2.03,1.05,1.5,.06)],...[-.26,0,.26].map(k=>[box,wood,at(x+k,1.6,2.07,.04,1.5,.03)]),[box,wood,at(x,1.75,2.07,1.05,.05,.03)]);return merge(giwa(L,6.6,6.2,1.55,2.75))};
const hanokLit=merge([-1.41,0,1.41].map(x=>[box,'#fff',at(x,1.6,2.045,.98,1.4,.05)]));
const HANOK=[hanok('#f1eadc','#6a4330'),hanok('#e9dfcd','#4f3528'),hanok('#f4efe4','#7a4a33')];
// 제주 초가: 검은 돌벽과 새끼줄로 묶은 둥근 지붕
const bead=new T.IcosahedronGeometry(1,1),choga=(k,lo)=>merge([...[...Array(lo?0:18)].map((_,i)=>[jag(box,.12,i+k*20),['#3b3c3f','#4d4e52','#2c2d30'][i%3],at(-1.9+(i%6)*.76,.35+floor(i/6)*.62,1.95,.8,.66,.5)]),[box,'#3f4043',at(0,1,0,4.5,2,3.7)],[box,'#6d4c36',at(0,.95,2.1,1.1,1.6,.25)],[new T.SphereGeometry(1,lo?18:36,lo?7:18,0,2*PI,0,PI/2),(nx,ny,nz,y,x,z)=>y>2.75&&noise(x*.9+k,z*.9)>-.2?white:col(abs(sin(x*2.6))>.9||abs(sin(z*2.6))>.9?'#7a6032':'#c4a35c'),at(0,1.75,0,3.2,1.7,2.95)],[cyl,'#a5864a',at(0,1.74,0,3.2,.16,2.95)]]);
const chogaLit=merge([[box,'#fff',at(1.3,1.3,2.22,.6,.5,.05)]]);
// 서울 아파트
const apt=(w,hh,c)=>{const L=[[box,c,at(0,hh/2,0,w,hh,2.6)],[box,'#f4f8fc',at(0,hh+.1,0,w+.1,.3,2.7)],[box,c,at(w*.3,hh+.6,0,.9,1,.9)]];for(let y=1;y<hh-.4;y+=1)L.push([box,'#5b7187',at(0,y,0,w*.86,.42,2.68)]);return merge(L)};
const aptLit=merge([...Array(9)].map((_,i)=>[box,'#fff',at((hash(i)-.5)*2.6,1+floor(hash(i+9)*7),1.36,.55,.36,.04)]));
// 남산 서울타워와 롯데월드타워
const SEOUL=merge([[stone(3,['#6d7f6c','#8a9a86','#55684f'],{sy:.5,snow:.62,rough:.3}),(nx,ny)=>ny>.72?white:col('#5e735c'),at(-58,-4,-30,40,44,34)],[cyl,'#f3f5f7',at(-58,36,-30,2.6,38,2.6)],[cyl,'#e4e9ee',at(-58,56,-30,6.6,3,6.6)],[cyl,'#43566b',at(-58,59,-30,7.4,3.4,7.4)],[cyl,'#f3f5f7',at(-58,62.500,-30,6,3.4,6)],[cyl,'#d8dde3',at(-58,67,-30,2.2,6,2.2)],[cyl,'#e34a3b',at(-58,76,-30,.9,14,.9)],[cyl,'#ffffff',at(-58,88,-30,.6,12,.6)],
 [new T.CylinderGeometry(.42,1,1,12),'#a9c6da',at(88,52,-70,10,104,10)],...[...Array(12)].map((_,i)=>[cyl,'#e9f2f8',at(88,8+i*8,-70,lerp(9.9,4.6,i/12),.6,lerp(9.900,4.600,i/12))]),[box,'#d8e6ef',at(85.500,106,-70,1.4,14,5)],[box,'#d8e6ef',at(90.500,106,-70,1.4,14,5)]]);
// 신흥사 통일대불
const BUDDHA=(()=>{const b='#6f6a4c',d='#5b583f';return merge([[cyl,'#b9b2a6',at(-62,4,-20,20,8,20)],[cyl,'#a59d90',at(-62,9.500,-20,17,3,17)],[ball,b,at(-62,15,-17,17,5.4,12)],[ball,b,at(-73,15,-13,7,4.600,7)],[ball,b,at(-51,15,-13,7,4.600,7)],[ball,b,at(-62,27,-22,9.600,14,7.600)],[ball,b,at(-62,35,-22,12,5,7)],[ball,d,at(-72,26,-20,3.600,10,4.200,.2,0,-.2)],[ball,d,at(-52,26,-20,3.600,10,4.200,.2,0,.2)],[ball,b,at(-62,18.500,-10,6,3,4)],[cyl,b,at(-62,40,-22,3.200,5,3.200)],[ball,b,at(-62,47,-21.500,5.600,7,5.800)],[ball,'#38382e',at(-62,50.500,-22.500,5.800,5,6)],[ball,'#38382e',at(-62,56,-22.500,2.800,2.600,2.800)],[box,d,at(-67.600,45,-22,1,6,2)],[box,d,at(-56.400,45,-22,1,6,2)],[ball,white.clone?'#f4f8fc':'',at(-62,38.500,-22,11,1.800,6)],
 ...giwa([[box,'#8c4a35',at(30,7,-40,30,14,16)],[box,'#2f6b57',at(30,14.500,-40,32,2,18)]],42,28,9,15,30,-40,4)])})();
const JEJU=merge([[HARU,(nx,ny,nz,y)=>col(ny>.75&&y>27?'#f1f5fa':y>25.500?'#45464a':'#5f6064'),at(-58,0,-10,12.500)],[HARU,(nx,ny,nz,y)=>col(ny>.75&&y>21?'#f1f5fa':y>20?'#45464a':'#5f6064'),at(86,0,-30,10)],...[...Array(70)].flatMap((_,i)=>{const x=-120+(i%10)*9+hash(i)*3,z=38+floor(i/10)*9;return[[bead,'#2f6b3a',at(x,2.600,z,3.200,2.800,3.200)],...[0,1,2].map(k=>[bead,'#ff8f1f',at(x+cos(k*2.1+i)*2.600,3+hash(i+k),z+sin(k*2.100+i)*2.600,.8)])]})]);
// 장백폭포: 바위 벽 사이로 얼어붙은 물줄기
const FALLS=merge([[stone(21,['#8b7f70','#a5988a','#6b6053'],{sy:1,rough:.9,snow:.7,seg:34}),(nx,ny,nz,y)=>ny>.6?white:col(noise(y*.16,nx*3)>0?'#8f8374':'#6f6457'),at(-134,14,-74,36,62,28,0,.5)],[stone(22,['#8b7f70','#a5988a','#6b6053'],{rough:.9,snow:.7,seg:34}),(nx,ny,nz,y)=>ny>.6?white:col(noise(y*.16,nx*3)>0?'#94887a':'#73685b'),at(-52,10,-82,32,54,26,0,-.3)],[stone(23,['#7a6e60'],{rough:.6,snow:.7,seg:24}),(nx,ny,nz,y)=>ny>.55?white:col('#6b6053'),at(-92,18,-92,30,40,18)],...[...Array(11)].map((_,i)=>[cyl,['#f4fbff','#cfe9f8','#ffffff','#b9def3'][i%4],at(-92+(i-5)*2.100+hash(i)*1.200,33-hash(i+4)*3,-48+abs(i-5)*-1.300,1.500+hash(i+2)*.9,72-abs(i-5)*4-hash(i+7)*8,1.600,-.26)]),[ball,'#f6fbff',at(-92,2,-28,22,5,13)],[ball,'#cfeaf8',at(-92,4,-28,13,6,9)]]);
// 에베레스트: 베이스캠프 천막과 눈이 그려진 하얀 불탑
const dome=(a,b)=>merge([[new T.SphereGeometry(1,16,6,0,2*PI,0,PI/2),(nx,ny,nz,y,x,z)=>col(abs(x)<.32||abs(z)<.32?b:a),at(0,0,0,2.400,2.100,2.400)],[new T.SphereGeometry(1,12,8,0,2*PI,0,PI/2),b,at(0,0,1.700,1.050,1.150,1.300)],[smallBall,'#2c3040',at(0,.5,2.940,.55,.62,.1)],[cyl,'#f1f6fb',at(0,.04,0,2.900,.18,2.900)]]);
const DOMES=[dome('#ffc21f','#ff8a1f'),dome('#ff7a24','#ffd24a'),dome('#2f8fd8','#ffd24a')],domeLit=merge([[smallBall,'#fff',at(0,.5,2.970,.46,.52,.09)]]);
const STUPA=(()=>{const L=[[box,'#f3f1ea',at(-56,3,-20,40,6,40)],[box,'#eae6db',at(-56,8,-20,31,5,31)],[ball,'#fbfaf5',at(-56,12,-20,15,15,15)],[box,'#e5b23a',at(-56,30,-20,10,8,10)]];for(const[x,z,ry]of[[0,5.100,0],[5.100,0,PI/2],[-5.100,0,PI/2]]){for(const e of[-1,1]){const dx=ry?0:e*2.300,dz=ry?e*2.300:0;L.push([ball,'#ffffff',at(-56+x+dx,31,-20+z+dz,ry?.4:1.700,.95,ry?1.700:.4)],[ball,'#1c2a66',at(-56+x*1.050+dx,30.900,-20+z*1.050+dz,ry?.4:.7,.8,ry?.7:.4)],[box,'#1c2a66',at(-56+x+dx,32.600,-20+z+dz,ry?.4:3.400,.45,ry?3.400:.4)])}}for(let i=0;i<9;i++)L.push([box,'#d9a42e',at(-56,35+i*1.700,-20,8-i*.8,1.300,8-i*.8)]);L.push([cone,'#f2c94c',at(-56,54,-20,2.200,8,2.200)]);
 for(let a=0;a<6;a++)for(let i=1;i<14;i++){const t=i/14,an=a*PI/3+.3,rr=t*46;L.push([box,['#2b62b8','#f4f4f0','#c9362f','#2f8f4e','#eebb2f'][i%5],at(-56+cos(an)*rr,50*(1-t)*(1-.35*t)+2,-20+sin(an)*rr,2.200,2.400,.3,0,-an)])}return merge(L)})();
// 백두산 호랑이
const TIGER=(()=>{const b=(nx,ny,nz,y,x,z)=>ny<-.55?col('#f7efe2'):col(sin(z*15+noise(x*3,y*4)*2.200)>.5?'#1d1714':'#e8842a'),L=[[ball,b,at(0,1.020,-.05,.36,.4,.92)],[ball,b,at(0,1.080,.55,.37,.42,.42)],[ball,b,at(0,1.380,1.080,.32,.3,.32)],[ball,'#f7efe2',at(0,1.260,1.340,.18,.13,.14)],[smallBall,'#c8606a',at(0,1.340,1.470,.055,.04,.04)]];for(const q of[-1,1])L.push([ball,'#e8842a',at(q*.22,1.670,1,.1,.11,.06)],[ball,'#1d1714',at(q*.22,1.670,.970,.12,.13,.04)],[smallBall,'#ffd23f',at(q*.12,1.440,1.350,.05)],[smallBall,'#14110f',at(q*.12,1.440,1.390,.026)],[ball,'#f7efe2',at(q*.2,1.280,1.220,.13,.12,.12)],[cyl,b,at(q*.2,.450,.62,.115,.95,.13)],[cyl,b,at(q*.2,.450,-.68,.12,.95,.14)],[ball,'#f7efe2',at(q*.2,.06,.7,.13,.08,.17)],[ball,'#f7efe2',at(q*.2,.06,-.6,.13,.08,.17)],...[0,1,2].map(i=>[box,'#1d1714',at(q*(.1+i*.055),1.610-i*.06,1.230-i*.03,.03,.1,.05,0,0,q*.5)]));for(let i=0;i<7;i++)L.push([ball,i%2?'#1d1714':'#e8842a',at(0,1.080+i*i*.018,-.980-i*.13+i*i*.006,.07,.07,.1)]);return merge(L)})();
// 제주 조랑말과 감귤나무
const PONY=merge([[ball,'#8a5532',at(0,1.050,0,.36,.38,.75)],[ball,'#8a5532',at(0,1.450,.68,.2,.44,.24,.55)],[ball,'#7c4a2b',at(0,1.790,1.020,.15,.16,.32,.5)],[ball,'#3a241a',at(0,1.620,.5,.07,.42,.2,.6)],[ball,'#3a241a',at(0,1.950,.880,.08,.12,.16)],[ball,'#3a241a',at(0,.9,-.820,.1,.42,.12,-.15)],...[-1,1].flatMap(q=>[[cyl,'#7c4a2b',at(q*.18,.4,.45,.075,.85,.08)],[cyl,'#7c4a2b',at(q*.18,.4,-.45,.08,.85,.09)],[ball,'#8a5532',at(q*.09,1.990,.86,.04,.11,.04)]])]);
const GYUL=merge([[cyl,'#5b4230',at(0,.4,0,.12,.9,.12)],[jag(new T.IcosahedronGeometry(1,3),.35,4),(nx,ny,nz,y)=>ny>.62?white:col(noise(nx*5,y*5)>0?'#2d6a38':'#3d8046'),at(0,1.450,0,1.150,1,1.150)],...[...Array(34)].map((_,i)=>{const y=1-2*(i+.5)/34,a=i*2.400,rr=sqrt(1-y*y);return[bead,i%3?'#ff8a14':'#ffa632',at(cos(a)*rr*1.160,1.420+y*.92,sin(a)*rr*1.160,.135)]}).filter((_,i)=>i>3)]);
// 설악산 흔들바위, 북한산성 문
const SHAKY=merge([[stone(31,['#9a9186','#b3aa9d','#7d756a'],{sy:.5,rough:.35,snow:.75}),(nx,ny)=>ny>.8?white:col('#9a9186'),at(0,.3,0,2.500,1.300,2)],[stone(32,['#a89f93'],{rough:.12,snow:2,seg:34}),(nx,ny,nz,y)=>ny>.86?white:col(noise(nx*4,y*2)>0?'#aba296':'#8f867a'),at(.1,2.050,0,1.350,1.300,1.300)]]);
const GATE=(()=>{const L=[];for(const q of[-1,1])for(let j=0;j<11;j++)for(let i=0;i<4;i++)L.push([jag(box,.05,i+j*9+q),['#8f8a80','#a39d92','#7c776e'][floor(hash(i*3+j*7+q)*3)],at(q*(5.200+i*.92+(j%2)*.1),.3+j*.75,0,.96,.74,2.600)]);L.push([box,'#8f8a80',at(0,8.700,0,17.500,.9,2.700)],[box,'#f3f7fb',at(0,9.200,0,17.600,.14,2.800)]);for(const x of[-5.500,-1.900,1.900,5.500])L.push([cyl,'#a13a2c',at(x,10.700,.9,.22,3,.22)],[cyl,'#a13a2c',at(x,10.700,-.9,.22,3,.22)]);L.push([box,'#2f7a63',at(0,12,0,12.400,.5,2.400)],[box,'#1e2a38',at(0,11.300,1.150,3,1,.12)],[box,'#e9d9a8',at(0,11.300,1.220,2.400,.12,.05)]);return merge(giwa(L,17,7,2.200,12.300,0,0,1.300))})();
// 사람: 키 1.75m, 팔다리에 관절이 있다. foot/knee/hand/elbow 는 [왼쪽, 오른쪽]
const limb=(a,b,r1,r2,c,L=new T.Matrix4())=>{const p=V(...a).applyMatrix4(L),e=V(...b).applyMatrix4(L),v=e.clone().sub(p),l=v.length();return[[new T.CylinderGeometry(r2,r1,l,12),c,new T.Matrix4().compose(p.clone().add(e).multiplyScalar(.5),new T.Quaternion().setFromUnitVectors(V(0,1,0),v.normalize()),V(1,1,1))],[smallBall,c,at(e.x,e.y,e.z,r2*1.02)]]};
const TORSO=new T.LatheGeometry([[.0,.8],[.2,.8],[.205,.86],[.185,1],[.215,1.22],[.21,1.34],[.165,1.45],[.08,1.52],[0,1.53]].map(([a,b])=>new T.Vector2(a,b)),20);
const person=(o,root=new T.Matrix4())=>{const{coat,trim='#20242e',pants='#262b38',hat,skin='#e9b68f',pack,lean=.12,foot,knee,hand,elbow,helmet,goggles,sticks=[]}=o,U=at(0,.88,0,1,1,1,lean).multiply(at(0,-.88,0)),up=(...m)=>U.clone().multiply(at(...m)),L=[[TORSO,coat,up(0,0,0,1,1,.76)],[cyl,trim,up(0,.9,0,.198,.05,.152)],[cyl,trim,up(0,1.52,0,.105,.09,.1)],
 [ball,skin,up(0,1.68,.01,.118,.145,.125)],[smallBall,skin,up(0,1.665,.135,.022,.028,.024)],[ball,hat,up(0,1.735,-.015,.138,.118,.146)],[cyl,trim,up(0,1.725,-.01,.141,.03,.148)]];
 if(goggles)L.push([ball,'#f4f6f8',up(0,1.7,.085,.108,.05,.058)],[ball,goggles,up(0,1.7,.098,.094,.04,.055)]);else for(const k of[-1,1])L.push([smallBall,'#1b1714',up(k*.043,1.69,.122,.014,.019,.01)]);
 L.push([box,'#8d4a3f',up(0,1.612,.112,.045,.012,.02)]);if(!helmet)L.push([smallBall,'#fff',up(0,1.87,-.015,.045)]);
 if(pack)L.push([ball,pack,up(0,1.2,-.225,.17,.27,.12)],[box,pack,up(0,1.1,-.23,.3,.32,.17)],[cyl,trim,up(0,1.48,-.235,.065,.36,.065,0,0,PI/2)],...[-1,1].map(k=>[box,trim,up(k*.115,1.26,.152,.035,.34,.02,-.14)]));
 [-1,1].forEach((k,i)=>{const hip=V(k*.095,.86,0),f=foot[i],n=knee[i];L.push(...limb([hip.x,hip.y,hip.z],n,.098,.074,pants),...limb(n,[f[0],f[1]+.1,f[2]],.074,.06,pants),[cyl,trim,at(f[0],f[1]+.12,f[2],.068,.1,.068)],[ball,trim,at(f[0],f[1]+.045,f[2]+.055,.062,.052,.135)],
  ...limb([k*.195,1.4,0],elbow[i],.07,.056,coat,U),...limb(elbow[i],hand[i],.056,.044,coat,U),[ball,trim,up(...hand[i],.055,.062,.055)],[ball,coat,up(k*.185,1.405,0,.076,.072,.076)]);const t=sticks[i];if(t){const a=V(...hand[i]).applyMatrix4(U),dir=V(t[0]-a.x,t[1]-a.y,t[2]-a.z).normalize().multiplyScalar(.1);L.push(...limb([a.x-dir.x,a.y-dir.y,a.z-dir.z],t,.013,.009,'#cfd6dd'))}});
 return L.map(([g,c,m])=>[g,c,root.clone().multiply(m)])};
// 원정대: 비탈을 올라오는 세 사람, 허리를 잇는 밧줄
const CLIMB=(()=>{const g=.68,L=[],W3=[];[['#d8322c','#ffd23f',-.1],['#f2a81d','#f4f6f8',.1],['#2468c4','#ff7a2a',-.06]].forEach(([coat,hat,dx],k)=>{const z=1.9-k*1.9,m=k%2?-1:1,f=a=>[a[0],a[1]*1,a[2]],st=[[-.11,.2*g,.2],[.11,-.24*g,-.24]],kn=[[-.12,.6,.24],[.11,.42,.02]],flipx=a=>[[-a[1][0],a[1][1],a[1][2]],[-a[0][0],a[0][1],a[0][2]]],p=m<0?flipx:a=>a;
 L.push(...person({coat,hat,pants:'#232838',pack:['#2f6f8f','#b8382e','#e0912a'][k],lean:.3,helmet:1,goggles:'#f08a24',foot:p(st),knee:p(kn),elbow:p([[-.3,1.18,.06],[.31,1.16,.02]]),hand:p([[-.27,1.1,.3],[.28,1.02,.26]]),sticks:p([[-.36,.46*g,.46],[.36,.4*g,.4]])},at(dx,z*g,z)));W3.push(V(dx,.92+z*g,z+.1))});
 for(let k=0;k<2;k++){const a=W3[k],b=W3[k+1];let o=null;for(let i=0;i<=8;i++){const t=i/8,c=a.clone().lerp(b,t);c.y-=.5*4*t*(1-t)*.62;c.x+=.1;if(o)L.push(limb([o.x,o.y,o.z],[c.x,c.y,c.z],.014,.014,'#ff5a8a')[0]);o=c}}return merge(L)})();
// 길가에서 손을 흔드는 등산객
const HIKER=(()=>{const q=(coat,hat,wave,z,dx,ry)=>person({coat,hat,pants:'#3b4252',pack:'#3f7a5a',lean:.03,foot:[[-.11,0,.02],[.12,0,-.03]],knee:[[-.105,.47,.05],[.11,.47,.02]],elbow:[[-.31,1.2,.02],wave?[.38,1.5,.04]:[.3,1.17,.02]],hand:[[-.3,1,.2],wave?[.36,1.8,.1]:[.27,.98,.2]],sticks:[[-.36,0,.3],wave?null:[.36,0,.3]]},at(dx,0,z,1,1,1,0,ry));return merge([...q('#e2574c','#2f4d7a',1,0,0,0),...q('#2f8f86','#f2c14e',0,-.35,.95,-.35)])})();
const BEAR=(()=>{const a='#2b2422',b='#3a312d',L=[[ball,a,at(0,.72,-.1,.42,.42,.78)],[ball,a,at(0,.86,.38,.4,.42,.42)],[ball,b,at(0,1.02,.86,.27,.26,.28)],[ball,'#8a6f58',at(0,.94,1.1,.13,.11,.15)],[smallBall,'#12100f',at(0,.985,1.235,.05,.04,.035)]];for(const k of[-1,1])L.push([ball,a,at(k*.2,1.24,.8,.09,.09,.05)],[smallBall,'#0f0d0c',at(k*.105,1.08,1.09,.026)],[cyl,a,at(k*.23,.3,.42,.14,.62,.15)],[cyl,a,at(k*.23,.3,-.52,.15,.62,.16)],[ball,b,at(k*.23,.06,.5,.15,.08,.2)],[ball,b,at(k*.23,.06,-.44,.15,.08,.2)],[ball,'#f3ead6',at(k*.12,.8,.755,.15,.05,.06,0,0,k*.55)]);return merge(L)})();
// 정자, 석탑, 제주 방사탑
const JEONGJA=merge(giwa([[box,'#a09a90',at(0,.2,0,4.2,.4,3.8)],[box,'#8a5a3c',at(0,.75,0,3.8,.14,3.4)],...[-1.6,1.6].flatMap(a=>[-1.4,1.4].map(b=>[cyl,'#a13a2c',at(a,1.75,b,.12,2.7,.12)])),...[-1.4,1.4].map(b=>[box,'#8a5a3c',at(0,1.25,b,3.2,.08,.08)]),[box,'#2f7a63',at(0,3.05,0,3.7,.25,3.3)]],5.6,5.2,1.35,3.2));
const PAGODA=merge([[box,'#b5b0a6',at(0,.25,0,2,.5,2)],[box,'#c4bfb5',at(0,.62,0,1.6,.28,1.6)],...[0,1,2].flatMap(i=>{const w=1.15-i*.24,y=1.1+i*.86;return[[box,'#bdb7ac',at(0,y,0,w,.62-i*.05,w)],[box,'#a8a297',at(0,y+.38,0,w*1.55,.15,w*1.55)],[box,'#f3f7fb',at(0,y+.48,0,w*1.5,.07,w*1.5)]]}),[cyl,'#a8a297',at(0,3.75,0,.09,.6,.09)],[ball,'#bdb7ac',at(0,3.9,0,.2,.13,.2)]]);
const BANGSA=merge([...[...Array(7)].flatMap((_,j)=>[...Array(9)].map((_,i)=>{const w=.95-j*.075,a=(i+j*.5)/9*2*PI;return[jag(box,.14,i+j*9),['#3b3c3f','#4d4e52','#2c2d30'][floor(hash(i*3+j*5)*3)],at(cos(a)*w,.15+j*.3,sin(a)*w,.66-j*.03,.34,.5,0,-a+PI/2)]})),[ball,'#eef3f8',at(0,2.15,0,.56,.16,.56)],[stone(40,['#4d4e52','#3b3c3f','#5a5b5e'],{sy:1.6,rough:.4,snow:.9}),(nx,ny)=>ny>.75?white:col('#4d4e52'),at(0,2.6,0,.3,.34,.26)]]);
// 정상 표지석: 산 이름과 높이를 새긴 돌
const marker=new T.Group();marker.visible=false;scene.add(marker);const mkC=document.createElement('canvas');mkC.width=512;mkC.height=640;const mkT=new T.CanvasTexture(mkC);mkT.colorSpace=T.SRGBColorSpace;let mkFlag;
{const g=new T.Mesh(merge([[stone(17,['#8f8a82'],{sx:1.050,sy:1.250,rough:.12,snow:.9,seg:30}),(nx,ny,nz,y)=>ny>.8?white:col(noise(nx*4,y*3)>0?'#99948b':'#837e75'),at(0,1.420,-.1,.9,1.150,.34)],[stone(18,['#a49e94'],{sy:.5,rough:.4,snow:.7}),(nx,ny)=>ny>.7?white:col('#a49e94'),at(0,.12,0,1.450,.8,.95)]]),vmat);g.castShadow=true;const p=new T.Mesh(new T.PlaneGeometry(1.450,1.810),new T.MeshLambertMaterial({map:mkT,transparent:true,polygonOffset:true,polygonOffsetFactor:-4}));p.position.set(0,1.450,.4);marker.add(g,p);
 // 백운대 꼭대기의 태극기
 mkFlag=new T.Group();const c=document.createElement('canvas');c.width=600;c.height=400;const x=c.getContext('2d');x.fillStyle='#fff';x.fillRect(0,0,600,400);x.translate(300,200);const an=Math.atan2(2,3);x.save();x.rotate(an);x.fillStyle='#cd2e3a';x.beginPath();x.arc(0,0,100,PI,0);x.fill();x.fillStyle='#0047a0';x.beginPath();x.arc(0,0,100,0,PI);x.fill();x.fillStyle='#cd2e3a';x.beginPath();x.arc(-50,0,50,0,7);x.fill();x.fillStyle='#0047a0';x.beginPath();x.arc(50,0,50,0,7);x.fill();x.restore();x.fillStyle='#111';
 for(const[a,b,bars]of[[-1,-1,[1,1,1]],[1,1,[0,0,0]],[1,-1,[0,1,0]],[-1,1,[1,0,1]]]){x.save();x.translate(a*166.4,b*110.900);x.rotate(a*b>0?an+PI/2:-an+PI/2);if(b>0)x.rotate(PI);bars.forEach((f,i)=>{const y=(i-1)*25;if(f)x.fillRect(-50,y-8.300,100,16.600);else{x.fillRect(-50,y-8.300,45.800,16.600);x.fillRect(4.200,y-8.300,45.800,16.600)}});x.restore()}
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;const f=cloth(16,8,new T.MeshLambertMaterial({map:t,side:2}));mkFlag.f=f;mkFlag.add(mesh(cyl,new T.MeshLambertMaterial({color:0xdfe5ea}),0,2.600,0,.035,5.200,.035),mesh(ball,new T.MeshLambertMaterial({color:0xe9b83c}),0,5.250,0,.09),f);mkFlag.position.set(1.250,0,-.35);marker.add(mkFlag)}
function carve(a,b){const g=mkC.getContext('2d');g.clearRect(0,0,512,640);g.textAlign='center';const n=[...a],two=n.length>4,cx=256;g.shadowColor='rgba(255,255,255,.35)';g.shadowOffsetY=3;g.fillStyle='#b3231c';const lines=two?a.split(' '):[a];lines.forEach((l,i)=>{let z=lines.length>1?124:150;g.font=`900 ${z}px "AppleMyungjo","Apple SD Gothic Neo",serif`;while(g.measureText(l).width>400)g.font=`900 ${z-=6}px "AppleMyungjo","Apple SD Gothic Neo",serif`;g.fillText(l,cx,(lines.length>1?230:290)+i*128)});g.fillStyle='#1f1c19';g.font='800 92px -apple-system,sans-serif';g.fillText(b,cx,480,400);mkT.needsUpdate=true}
function monument(d,a,b){carve(a,b);const u=CF[1]?min(2.500,CF[1][0]-.75):3.100,x=path(d)+u;marker.position.set(x,ground(x,d)-.1,-d);marker.scale.setScalar(CF[1]&&CF[1][0]<3?.72:1.050);marker.rotation.y=-.28;marker.d=d;mkFlag.visible=C===COURSES[0]&&S.total===0;marker.visible=true}
// 설악산 케이블카
const cable=new T.Group();cable.visible=false;scene.add(cable);const wires=[0,1].map(i=>{const m=mesh(cyl,new T.MeshBasicMaterial({color:0x2b3240}),0,0,0,.05,1,.05);m.castShadow=false;cable.add(m);return m}),CAR=merge([[box,'#d8302c',at(0,-2.900,0,2.300,1.100,3)],[box,'#22384f',at(0,-1.900,0,2.260,.95,2.960)],[box,'#f5f7fa',at(0,-1.280,0,2.400,.3,3.100)],[box,'#f5f7fa',at(0,-2.350,0,2.340,.12,3.040)],...[-1,1].flatMap(x=>[-1,1].map(z=>[box,'#f5f7fa',at(x*1.120,-1.900,z*1.460,.14,1,.14)])),[box,'#3b4452',at(0,-.55,0,.16,1.300,.16)],[box,'#3b4452',at(0,.05,0,.3,.25,1.500)]]),cars=[0,1,2].map(()=>{const m=new T.Mesh(CAR,vmat);cable.add(m);return m});
/* sky: 테마 네 가지의 [하늘 위, 지평선]. floor: 코스 눈, 그늘, 코스 바깥 두 색.
   range.shape: 실제 산의 대표 모습. 북한산 백운대·인수봉·만경대, 설악산 울산바위, 한라산 백록담과 오름, 백두산 천지 둘레 봉우리, 에베레스트와 눕체. */
const LAND=[
 {trees:[[PINE,PIC.pine],[PINE,PIC.pine2],[OAK,PIC.oak]],big:1.05,dens:.8,rocks:.7,rk:['#a39c90','#bdb6a9','#878176'],cliff:'#a39c90',sky:[['#3f83c6','#bdd7ee'],DAY[1],DAY[2],DAY[3]],fog:2500,
  cast:[[['man',5.3,.8,-.5]],[['s2',-4.7,1.05,.4]],[['s0',0,1,0]],[['deer',6.5,.95,-1.2]],[['s1',-9.5,1,.5]]],s0:GATE,s1:JEONGJA,s2:HIKER,s3:PAGODA,home:[HANOK,hanokLit],town:[[apt(4.200,9,'#eceff2'),apt(3.400,12,'#dfe4e9'),apt(5,7,'#f3ebe0')],aptLit,SEOUL],tag:[['백운대',0,1420,492],['인수봉',8.6,1340,455],['만경대',-7.6,1390,440]],peak:'백운대',floor:['#ffffff','#dfe8f3','#eef2f6','#b3a78c'],edge:6.2,vale:['#e4e9ec','#4c5c48'],vt:[PINE,PIC.pine],prop:[1,6.7,.5,1,0,1],pg:WALL,mg:SNOWMAN,dg:DEER,mark:stone(12,['#aba498','#c4bdb0','#8e877c'],{sy:.95,rough:.35,snow:.8,seg:30}),mk:[1,17,0,3.6],zone:['백운대','인수봉 아래','깔딱고개','소나무 숲','마을 어귀'],
  range:{seed:3,h:500,low:300,freq:1.7,gain:.42,pow:1.3,foot:.5,rock:'#a9a196',rock2:'#cbc4b8',wood:'#3c4a38',line:.76,snow:.2,haze:.3,streak:1,
   shape(u,D,y,x,z){const c=ridge(x*.012,z*.012)-.6,dome=(u0,D0,w,h,p,q,k)=>h*pow(unit(1-pow(away(u,D,u0,D0,w*(1+c*k)),p)),q)*(1+c*k*.25);return max(y,dome(1,1420,760,392,1.7,.9,.25),dome(0,1420,190,492,2,.72,.4),dome(8.6,1340,135,458,2.3,.66,.06),dome(-7.6,1390,185,446,1.6,.95,.8),dome(-14,1450,170,372,2,.8,.5),dome(16.5,1450,190,366,2,.8,.4))}}},
 {trees:[[PINE,PIC.pine2],[TALL,PIC.fir2],[TALL,PIC.thin]],big:1.15,dens:.75,rocks:1.8,rk:['#8b8379','#a89f93','#6d665d'],cliff:'#847c72',sky:[['#2a65ad','#bdd7ee'],['#40588c','#f4b083'],DAY[2],DAY[3]],fog:2500,
  cast:[[['s0',5.2,1.05,-.3]],[['s2',4.6,1.05,-.4]],[['s3',6.4,1,-.3]],[['deer',6.5,.95,-1.2]],[['s1',5.4,1,-.7]]],s0:SHAKY,s1:BEAR,s2:HIKER,s3:PAGODA,cable:1,home:[HANOK,hanokLit],town:[HANOK,hanokLit,BUDDHA],tag:[['울산바위',1.5,1300,452],['대청봉',-9,1850,612]],peak:'대청봉',floor:['#fdfeff','#d9e4f1','#e9edf2','#a39c92'],edge:6,vale:['#dfe5ea','#3d4b40'],vt:[PINE,PIC.pine2],prop:[1,13,30,1.6,2.4,0],pg:stone(5,['#8b8379','#aaa195','#6d665d'],{sy:2.1,rough:.95,snow:.7}),mg:POLE,dg:DEER,mark:stone(9,['#91887d','#b0a699','#6f675e'],{sy:2.7,rough:1.05,snow:.75,seg:30}),mk:[1,20,0,4.4],zone:['대청봉','공룡능선','울산바위','비선대','마을 어귀'],
  range:{seed:24,h:640,low:290,freq:1.8,gain:.48,pow:1.4,foot:.5,rock:'#857b70',rock2:'#b9ad9f',wood:'#38453a',line:.445,snow:.24,haze:.3,streak:1,
   shape(u,D,y,x,z){const far=610*pow(unit(1-away(u,D,-9,1850,900,330)),.7)*(.82+.3*ridge(x*.006,z*.006));
    // 울산바위: 병풍처럼 이어진 여러 개의 바위 봉우리
    let t=0;for(const[c,w,h]of[[-17,2.4,.6],[-13.6,1.9,.78],[-11,1.5,.7],[-8.3,1.8,.95],[-5.6,1.3,.8],[-3.2,1.7,1],[-.4,1.3,.82],[2,1.6,.93],[4.7,1.3,.78],[7,1.9,1.02],[9.8,1.4,.84],[12.2,1.8,.93],[15.2,1.6,.74],[18,2.2,.6]])t=max(t,h*pow(unit(1-pow(abs(u-c)/w,2.6)),.45));const cr=ridge(u*1.9,D*.02),wall=262+190*t*(.8+.24*cr),d=abs(D-1300-18*sin(u*.7))/(48+18*cr),talus=292*unit(1-abs(D-1300)/330)*unit(1.25-abs(u)/24);return max(y,far,talus,d<1&&t>.05?wall*pow(1-pow(d,4),.3):0)}}},
 {trees:[[TALL,PIC.rimefir],[FIR,PIC.rimefir],[OAK,PIC.rime]],big:.95,dens:.8,rocks:.7,rk:['#3c3d40','#525357','#2c2d30'],cliff:'#4a4b4e',sky:[['#2c74bd','#bfdcf0'],['#4a5c94','#f6bd9b'],DAY[2],['#8b9bb0','#dbe2ea']],fog:2500,
  cast:[[['s1',-3.05,.85,.35],['s1',3.5,.95,-.35]],[['s0',5.6,1,0,6],['s0',6.8,.85,2,11],['s0',5.9,.95,1,19]],[['deer',5.2,1,-1]],[['s3',5.4,1,0]],[['s2',4.6,1.05,-.4]]],s0:GYUL,s1:HARU,s2:HIKER,s3:BANGSA,home:[[choga(0),choga(1),choga(2)],chogaLit],town:[[choga(0,1),choga(1,1),choga(2,1)],chogaLit,JEJU],tag:[['백록담',1,1500,540],['오름',13,1060,352]],peak:'백록담',floor:['#ffffff','#d6e2f2','#f1f5fa','#d3deea'],edge:6,vale:['#e6ecf2','#7f8f84'],vt:[TALL,PIC.rimefir],prop:[2,6,9,.7,.9,0],pg:stone(6,['#3a3b3e','#515256','#2a2b2e'],{rough:.8,snow:.55}),mg:HARU,dg:PONY,mark:[TALL,PIC.rimefir],mk:[1,12,0,1.7],sea:1,zone:['백록담','윗세오름','병풍바위','구상나무 숲','마을 어귀'],
  range:{seed:37,h:585,low:260,freq:1.2,gain:.34,soft:1,pow:1.2,foot:.6,rock:'#55534f',rock2:'#77736c',wood:'#6d7d74',line:.5,snow:.68,haze:.36,streak:.7,
   shape(u,D,y,x,z){const d=away(u,D,1,1560,900,560),sh=492*pow(unit(1-d),.66)*(1+.05*fbm(x*.008,z*.008)),c=away(u,D,1,1500,170,130),cr=ridge(x*.02,z*.02);
    // 백록담: 완만한 산 위에 솟은 분화구 벽, 가운데가 옴폭하다
    const crag=c<1?538*pow(1-pow(c,2.6),.16)*(.965+.045*cr)*(1-.05*exp(-pow((u-1.4)/2.4,2))):0,or=(u0,D0,w,h)=>{const e=away(u,D,u0,D0,w);return e<1?h-(h-190)*pow(e,1.35)-26*exp(-e*e*28):0};return max(y,sh,crag,or(-12.5,1000,150,345),or(13,1060,165,352),or(-4.5,900,105,300),or(20,960,150,340),or(-21,1040,170,356))}}},
 {trees:[[OAK,PIC.birchw],[TALL,PIC.thin],[OAK,PIC.birchw]],big:1.1,dens:.6,rocks:1,rk:['#8a8074','#a89d8e','#6a6158'],cliff:'#8f8474',sky:[['#2263b0','#b9d6ee'],['#40558c','#f3ae88'],DAY[2],DAY[3]],fog:2500,
  cast:[[['s0',3.5,1.05,-.75]],[['s2',3.3,1,-.4]],[['s3',-2.5,.8,0]],[['deer',3.9,.95,-1.2]],[],[['s1',3.6,1.1,-.7]]],s0:TIGER,s1:BEAR,s2:HIKER,s3:CAIRN,town:[HOUSES,lights,FALLS],tag:[['장군봉',9.5,1370,590],['천지',150,1,-400,1],['장백폭포',-92,74,-60,1]],peak:'백두산',floor:['#ffffff','#d8e3f0','#eaeef2','#b9ad9a'],edge:6,vale:['#e3e7ea','#a0927f'],vt:[TALL,PIC.thin],prop:[1,12,36,1.4,2.2,0],pg:stone(7,['#94897a','#b3a795','#71675b'],{sy:1.5,rough:.9,snow:.6}),mg:POLE,dg:DEER,mark:stone(15,['#978b7b','#b9ad9b','#74695c'],{sy:2,rough:1,snow:.66,seg:30}),mk:[1,21,0,4],lake:1,zone:['장군봉','천지 능선','장백폭포','자작나무 숲','마을 어귀'],
  range:{seed:41,h:600,low:250,freq:1.6,gain:.45,pow:1.4,foot:.5,rock:'#7d6f62',rock2:'#b3a48f',line:-1,snow:.36,haze:.28,streak:.1,
   shape(u,D,y,x,z){
    // 천지를 둥글게 둘러싼 봉우리들: 안쪽은 급한 벽과 돌비탈
    const D0=1420-pow(abs(u),1.4)*5;let t=.79+.03*noise(u*.5+3,1);for(const[c,w,h]of[[-22,3.4,.95],[-15.5,2.4,.93],[-11,1.7,.84],[-7.4,2,.94],[-3,1.6,.82],[.6,1.8,.88],[4.2,1.6,.83],[8.6,2.4,1],[13,1.8,.89],[17.5,2.6,.96],[24,3.6,.98]])t=max(t,h*(1-.095*pow(abs(u-c)/w,1.2)));const cr=ridge(u*.55,D*.007),top=590*t*(.955+.06*cr),q=D<D0?(D0-D)/560:(D-D0)/560;return max(y,q<1?top*(1-pow(q,.8)*(.74+.12*cr)+.05*noise(u*.9,D*.013)):0)}}},
 {trees:[[FIR,PIC.snowy],[TALL,PIC.snowy2],[FIR,PIC.fir]],big:.9,dens:0,rocks:1.2,rk:['#4d5158','#666b73','#3b3f45'],cliff:'#5f8fae',sky:[['#0f3f8c','#a5c9ea'],['#2f4480','#f3a883'],['#050a1a','#22344f'],['#7f91a8','#d3dce6']],fog:2500,
  cast:[[['s1',-1.75,1,0]],[['s0',1.95,.7,.15]],[['s3',-1.75,.7,0]],[['s2',1.8,.9,-.3]],[],[['man',1.95,.33,-.6]]],s0:YAK,s1:CLIMB,s2:HIKER,s3:CAIRN,home:[DOMES,domeLit],town:[DOMES,domeLit,STUPA],tag:[['에베레스트',-4.5,1760,815],['로체',3.6,1830,730],['눕체',11,1330,650]],peak:'에베레스트',floor:['#fbfeff','#c6dcf0','#e2eef8','#a9cbe2'],edge:5.8,vale:['#dce8f2','#7d8a94'],vt:stone(8,['#4d5158','#666b73','#3b3f45'],{rough:.8,snow:.5,seg:10}),prop:[4,9,38,1.3,2.8,0],pg:stone(4,['#7fb4d2','#a9d3e8','#5f98bc'],{sy:1.5,rough:.8,snow:.5,ice:1}),mg:DOMES[0],dg:YAK,mark:FLAGS,mk:[0,0,0,1],plume:1,zone:['정상 능선','힐러리 스텝','로체 사면','쿰부 빙폭','마을 어귀'],
  range:{seed:52,h:815,low:430,freq:1.5,gain:.46,pow:1.5,foot:.45,rock:'#3b3d44',rock2:'#5d6069',line:-1,snow:.5,haze:.2,strata:1,
   shape(u,D,y,x,z){const cr=ridge(x*.007,z*.007),c2=ridge(x*.018+4,z*.018),
    // 삼각뿔: 세 능선이 꼭대기에서 만난다
    pyr=(u0,D0,w,h,tw,k)=>{const X=(u-u0)*deg*D0/w,Z=(D-D0)/w;let m=0;for(let i=0;i<3;i++){const a=tw+i*2.094;m=max(m,X*cos(a)+Z*sin(a))}return h*(1-pow(max(0,m),.86)*k)*(1+(cr-.6)*.1*unit(m*4)+(c2-.6)*.05*unit(m*5))};
    const ev=pyr(-4.5,1760,360,815,.52,.5),west=pyr(-14,1640,330,625,.7,.5),lho=pyr(3.6,1830,300,728,.4,.5);let n=0;for(const[c,w,h]of[[6.6,3,.86],[9.6,2.6,1],[12.6,2.5,.93],[16.2,3.4,.98],[21,4.5,.86]])n=max(n,h*(1-.15*pow(abs(u-c)/w,1.1)));const q=abs(D-1330)/360,nup=n>0&&q<1?655*n*(1-pow(q,.78)*(.72+.3*c2))*(.95+.07*c2):0;const m=max(y,ev,west,lho,nup);return[m,m===ev?-.2:m===nup?.34:m===y?.3:.05]}}}];
LAND.forEach(l=>{l.sky=l.sky.map(pal);l.floor=pal(l.floor);l.vale=pal(l.vale);l.flake=['#ffffff',.085];l.rg=stone(l.rk.length+l.edge,l.rk,{sx:1.15,sy:.95,rough:.85,snow:.7})});let LD=LAND[0];const ranges=[];
function dress(m,x){if(Array.isArray(x)){m.geometry=x[0];m.material=x[1];m.receiveShadow=false}else{m.geometry=x;m.material=vmat;m.receiveShadow=true}}
const SHOT={chase:[[0,3.8,9.3],[0,.1,-7],0,.07],low:[[-6.6,.2,-4.6],[0,1.5,0],0,0],low2:[[5.8,.4,-6.4],[0,1.5,0],0,0],rise:[[-2,-1,7],[0,1.5,-3],0,.03],fly:[[-4,2.2,-6.6],[0,1,0],0,-.02],flee:[[1.3,2.3,-8],[0,1.6,1.5],0,.02],intro:[[1.9,1.8,-5.6],[0,1.5,0],0,0],party:[[0,1.9,-7],[0,1.1,0],0,.1],camp:[[1.1,2.2,6.3],[.3,.8,-.4],0,.12]};
// 산마다 다른 경사와 낭떠러지: 북한산은 완만한 숲길, 에베레스트는 양쪽이 모두 끊긴 칼날 능선
const EDGE=[{slope:.2,cf:[null,null],wall:[0,0],sway:1},{slope:.32,cf:[[4.3,46,.5],null],wall:[0,15],sway:.8},{slope:.42,cf:[[3.7,60,1],[8.5,40,-.05]],wall:[0,0],sway:.62},{slope:.54,cf:[[3.1,85,1.5],[4.8,60,.35]],wall:[0,0],sway:.46},{slope:.68,cf:[[2.7,120,1.5],[2.7,120,1.5]],wall:[0,0],sway:.36}];
function landOf(i){LD=LAND[i];{const e=EDGE[i];SLOPE=e.slope;CF=e.cf;WALL_UP=e.wall;SWAY=e.sway;FLAT=null; const z=lerp(9.3,8.2,unit((SLOPE-.25)/.43));SHOT.chase=[[0,max(3.8,SLOPE*z+2.3),z],[0,.1+max(0,SLOPE-.25)*.9,-7],0,.07-max(0,SLOPE-.25)*.17];SHOT.camp[0][1]=2.2}LD.trees.forEach((x,k)=>dress(I['t'+k],x));dress(I.prop,LD.pg);dress(I.mark,LD.mark);I.man.geometry=LD.mg;I.deer.geometry=LD.dg;I.rock.geometry=LD.rg;I.s0.geometry=LD.s0;I.s1.geometry=LD.s1;I.s2.geometry=LD.s2;I.s3.geometry=LD.s3;{const hm=LD.home||[HOUSES,lights],[a,b,c]=LD.town;hm[0].forEach((g,k)=>I['h'+k].geometry=g);I.win.geometry=hm[1];VH.forEach((m,k)=>m.geometry=a[k]);VW.geometry=b;VC.geometry=c}cRock.set(LD.cliff);
 dress(VT,LD.vt);VT.count=LD.lake?VT.dry:260;lake.visible=!!LD.lake;const p=VG.attributes.position,c=VG.attributes.color;for(let k=0;k<p.count;k++){const x=p.getX(k),z=p.getZ(k);p.setY(k,VG.y0[k]*(LD.lake?ease(unit((hypot(x/330,(z+370)/215)-1.02)/.5)):1));const w=noise(x/60,z/60),r=hypot(x,z);tmpC.copy(LD.floor[0]).lerp(LD.vale[0],unit((r-70)/110)).lerp(LD.vale[1],unit((w-.12)*4)*.8*unit((r-110)/80));c.setXYZ(k,tmpC.r,tmpC.g,tmpC.b)}c.needsUpdate=p.needsUpdate=true;VG.computeVertexNormals();
 ranges.forEach(g=>g&&(g.visible=false));if(!ranges[i]){const m=ranges[i]=range(LD.range);m.renderOrder=-5;m.frustumCulled=false;if(LD.plume)m.add(plume());peaks.add(m)}ranges[i].visible=true}
// 구름바다(구름마루)와 독수리(매바위봉)
const PUFF=(()=>{const c=document.createElement('canvas');c.width=512;c.height=256;const g=c.getContext('2d');for(const[o,a]of[[16,'#a8b8cd'],[7,'#d3deea'],[0,'#ffffff']])for(let i=0;i<26;i++){const u=hash(i+2),x=70+u*372,rr=(26+hash(i+5)*34)*(1-abs(u-.5)*.9),y=150-hash(i+9)*62*(1-abs(u-.5)*1.5)+o*1.6;const G=g.createRadialGradient(x,y,rr*.2,x,y,rr);G.addColorStop(0,a);G.addColorStop(.72,a);G.addColorStop(1,a+'00');g.fillStyle=G;g.beginPath();g.arc(x,y,rr,0,7);g.fill()}const G=g.createLinearGradient(0,150,0,215);G.addColorStop(0,'rgba(0,0,0,0)');G.addColorStop(1,'#000');g.globalCompositeOperation='destination-out';g.fillStyle=G;g.fillRect(0,0,512,256);
 // 거의 투명한 가장자리는 캔버스가 색을 잃어 무지개 점이 되므로 구름색으로 채운다. 아래쪽 줄부터 담는다.
 const p=g.getImageData(0,0,512,256).data,out=new Uint8Array(p.length);for(let y=0;y<256;y++)for(let x=0;x<512;x++){const a=(y*512+x)*4,b=((255-y)*512+x)*4,k=min(1,p[a+3]/70);for(let n=0;n<3;n++)out[b+n]=p[a+n]*k+[222,231,241][n]*(1-k);out[b+3]=p[a+3]}
 const t=new T.DataTexture(out,512,256);t.colorSpace=T.SRGBColorSpace;t.magFilter=T.LinearFilter;t.minFilter=T.LinearMipmapLinearFilter;t.generateMipmaps=true;t.needsUpdate=true;return t})();
const sea=[...Array(64)].map((_,i)=>{const s=new T.Sprite(new T.SpriteMaterial({map:PUFF,transparent:true,opacity:0,depthWrite:false,fog:false}));s.visible=false;s.k=i;scene.add(s);return s});
const eagle=new T.Group(),wings=[-1,1].map(q=>{const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute([0,0,-.35,q*1.5,.12,-.15,q*2.6,.1,.45,0,0,-.35,q*2.6,.1,.45,0,0,.5],3));const m=new T.Mesh(g,new T.MeshBasicMaterial({color:0x3a2a26,side:2}));eagle.add(m);return m});eagle.add(mesh(ball,new T.MeshBasicMaterial({color:0x4a342c}),0,0,0,.2,.18,.75),mesh(ball,new T.MeshBasicMaterial({color:0xffffff}),0,.04,-.75,.15));eagle.visible=false;scene.add(eagle);
const mist=[...Array(26)].map((_,i)=>{const s=new T.Sprite(new T.SpriteMaterial({map:PUFF,transparent:true,opacity:0,depthWrite:false,fog:false}));s.visible=false;s.k=i;scene.add(s);return s});
function backdrop(h,vy,vz){for(const s of mist){const i=s.k,q=i%2,c=CF[q],L=230,z=((hash(i+3)*L+S.d)%L+L)%L,d=S.d+L-z-12,m=c&&!S.town&&S.mode!=='pick'?brink(q,d):0;s.visible=m>.3&&d>S.d+8;if(!s.visible)continue;const x=path(d)+(q*2-1)*(c[0]+20+hash(i+7)*50),w=34+hash(i+9)*34;s.position.set(x+sin(S.t*.12+i)*4,base(d)-c[1]*(.62+hash(i+5)*.35),-d);s.scale.set(w*2,w*.8,1);s.material.opacity=.62*m*unit((d-S.d-8)/30)*unit((L-(d-S.d))/60);s.material.color.copy(white).lerp(now.hor,.3).multiplyScalar(lerp(1,.5,now.night))}const on=!!LD.sea&&!S.town&&S.mode!=='pick',k=unit(1.15-S.near*1.35);for(const s of sea){const i=s.k;s.visible=on&&k>.02;if(!s.visible)continue;const z=300+(i/64)*850,w=(80+hash(i+8)*90)*(.55+z/900);s.position.set(cam.position.x+(hash(i*1.7)-.5)*(260+z*1.25)+sin(S.t*.05+i)*14,cam.position.y-z*lerp(.215,.085,i/64)-hash(i+11)*10,h.z-z);s.scale.set(w*2,w,1);s.renderOrder=64-i;s.material.opacity=.96*unit(k*1.6-hash(i+2)*.6)*unit((S.air&&S.air.k==='legend')?1-S.night:1);s.material.color.copy(white).lerp(now.hor,.12+(i%3)*.16).multiplyScalar(lerp(1,.62,now.night))}
 cable.visible=!!LD.cable&&!S.town&&S.mode!=='pick';if(cable.visible){const L=320,a=Math.atan(SLOPE);wires.forEach((m,i)=>{const x=h.x-lerp(13,13,i)-i*4.500,d=S.d+L/2-20;m.position.set(x,base0(d)+15,-d);m.scale.y=L/cos(a);m.rotation.set(PI/2-a,0,0)});cars.forEach((m,i)=>{const lane=i%2,d=S.d-15+(((i*62+(lane?1:-1)*S.t*7-S.d)%186)+186)%186;m.position.set(h.x-13-lane*4.500,base0(d)+15,-d);m.rotation.z=.03*sin(S.t*1.300+i)})}
 eagle.visible=C===COURSES[1]&&!S.town&&S.mode==='ride';if(eagle.visible){const a=S.t*.33;eagle.position.set(h.x+cos(a)*13,cam.position.y+4.5+sin(S.t*.5)*1.4,h.z-34+sin(a)*12);eagle.rotation.set(0,-a,.35);const f=sin(S.t*5)*(sin(S.t*.6)>0?.45:.08);wings[0].rotation.z=-f;wings[1].rotation.z=f}}

/* ---------- 규칙 ---------- */
const METER=10,PACE=3;                             // 한 개에 10m, 한 개를 3초로 잡는다
const COURSES=[
 {name:'북한산',top:836,foot:100,n:30,grade:'쉬움',say:'서울이 내려다보여요',stops:[[0,'백운대',836],[4,'백운봉암문'],[8,'백운대피소',650],[14,'하루재'],[21,'도선사 입구'],[30,'우이동']],wind:4,speed:8.4},
 {name:'설악산',top:1708,foot:200,n:60,grade:'보통',say:'울산바위와 케이블카',stops:[[0,'대청봉',1708],[7,'소청봉'],[25,'희운각대피소'],[38,'양폭대피소',750],[47,'귀면암'],[54,'비선대'],[60,'설악동']],wind:6,speed:9},
 {name:'한라산',top:1947,foot:750,n:100,grade:'어려움',say:'백록담과 돌하르방',stops:[[0,'백록담',1947],[18,'구상나무 숲'],[37,'진달래밭대피소',1500],[55,'사라오름 입구'],[72,'속밭대피소'],[100,'성판악',750]],wind:7,speed:9.8},
 {name:'백두산',top:2744,foot:1700,n:150,grade:'힘듦',say:'천지와 백두산 호랑이',stops:[[0,'장군봉',2744],[18,'천문봉'],[46,'용문봉'],[79,'천지',2189],[99,'장백폭포'],[118,'소천지'],[135,'지하삼림'],[150,'북파 산문']],wind:8.5,speed:10.8},
 {name:'에베레스트',top:8849,foot:5364,n:200,grade:'최고',say:'세계 최고봉과 원정대',stops:[[0,'에베레스트 정상',8849],[6,'힐러리 스텝'],[26,'발코니',8400],[54,'사우스콜',7906],[92,'로체 사면'],[140,'캠프 2',6400],[164,'캠프 1',6000],[182,'쿰부 빙폭'],[200,'베이스캠프',5364]],wind:10,speed:12}];
const LEVELS=[{name:'여유',part:.5,rest:1.5},{name:'기본',part:.75,rest:1},{name:'도전',part:1,rest:1}],BEST=20; // BEST: 쉬지 않고 할 수 있는 개수;
let C=COURSES[2],LV=1,SIZE=20,SLOPES=5,TOTAL=100,GOAL=1000,HALF=50,BIG=.4;
// 쉬는 시간: 방금 운동한 시간에 비례, 30~90초. 절반을 넘기면 10초 더. 100개부터는 절반쯤에 산장에서 2분.
const need=()=>min(SIZE,TOTAL-(S.slope-1)*SIZE);  // 이번 세트 개수(마지막 세트는 짧을 수 있다)
const lodge=k=>TOTAL>=100&&k===Math.round(SLOPES/2);
const restOf=k=>lodge(k)?120:max(30,min(90,Math.round(SIZE*PACE*LEVELS[LV].rest/5)*5+(k>SLOPES/2?10:0)));
const rests=()=>[...Array(SLOPES-1)].map((_,i)=>restOf(i+1));
function setup(c,l){landOf(c);C=COURSES[c];LV=l;SIZE=Math.round(BEST*LEVELS[l].part);TOTAL=C.n;SLOPES=Math.ceil(TOTAL/SIZE);GOAL=TOTAL*METER;HALF=TOTAL>=60?TOTAL/2:0;BIG=unit((TOTAL-30)/170);BEND=C.wind;rail()}
const stopNow=()=>C.stops.filter(p=>p[0]<=S.total+.01).length-1,zone=()=>C.stops[stopNow()][1],HOME=()=>C.stops[C.stops.length-1][1];
// 지명 표지판: 위에서 내려왔다가 다시 올라간다. 점프나 캠프 중이면 끝난 뒤에 나온다
function hang(kind,i){const p=C.stops[i],n=C.stops[i+1];S.sign={t:0,kind,name:p[1],alt:kind!=='다음 장소'&&p[2]?`해발 ${comma(p[2])}m`:'',next:kind==='다음 장소'?`${comma(p[0]*METER-S.total*METER)}m 앞`:n?`다음 ${n[1]} ${comma((n[0]-S.total)*METER)}m`:''}}
let S;
const comma=n=>String(Math.round(n)).replace(/\B(?=(\d{3})+$)/g,',');
function reset(){V0=1e9;FLAT=null;camp.visible=false;S=null;$('title').classList.remove('on');marker.visible=false;S={mode:'ride',dash:9,side:1,pull:0,tempo:[],tsum:0,tcnt:0,sign:null,stop0:0,paused:false,slope:1,rep:0,total:0,route:THEME,next:0,restAll:30,campT:0,extra:0,lodge:false,t:0,d:20,dist:0,v:10,boost:0,strike:9,tuck:0,h:0,vy:0,air:null,ramp:null,queue:null,ring:null,aval:0,night:0,hr:112,shake:0,show:0,lastRep:-9,gap:0,rhythm:0,auto:false,autoT:0,wait:0,rest:0,hr0:150,titleT:0,shot:'chase',shotT:0,intro:2.6,end:0,town:false,near:0,sayT:0};terrain(S.d,true);$('auto').setAttribute('aria-pressed',false)}
/* ---------- 소리 ---------- */
let ac,wind,bus={},hiss;const opt={wind:1,vol:50,rep:'mel'};
const hz=n=>440*pow(2,(n-69)/12);
// 산마다 다른 스쿼트 멜로디: 으뜸음과 음계
const SONG=[60,62,57,65,59].map((root,i)=>({root,scale:i===2?[0,3,5,7,10]:[0,2,4,7,9]}));
function boot(ctx){ac=ctx;const out=ac.createDynamicsCompressor();out.threshold.value=-14;out.ratio.value=5;out.connect(ac.destination);const g=v=>{const n=ac.createGain();n.gain.value=v;n.connect(out);return n};bus={fx:g(1.8)};
 const b=ac.createBuffer(1,ac.sampleRate*2,ac.sampleRate),d=b.getChannelData(0);hiss=ac.createBuffer(1,ac.sampleRate,ac.sampleRate);const w=hiss.getChannelData(0);for(let i=0;i<w.length;i++)w[i]=random()*2-1;let q=0;for(let i=0;i<d.length;i++){q=q*.94+(random()*2-1)*.06;d[i]=q*3}
 const s=ac.createBufferSource(),f=ac.createBiquadFilter();wind=ac.createGain();s.buffer=b;s.loop=true;f.type='bandpass';f.frequency.value=600;f.Q.value=.5;wind.gain.value=0;wind.f=f;s.connect(f).connect(wind).connect(out);s.start()}
function audio(){if(APP)return;if(ac){if(ac.state==='suspended')ac.resume();return}try{boot(new(window.AudioContext||webkitAudioContext)())}catch(e){ac=null}}
document.addEventListener('visibilitychange',()=>{if(ac&&ac.suspend)document.hidden?ac.suspend():ac.resume()});
function note(to,f,t,len,vol,type='triangle',f2,rise=.012){const o=ac.createOscillator(),a=ac.createGain();o.type=type;o.frequency.setValueAtTime(f,t);if(f2)o.frequency.exponentialRampToValueAtTime(f2,t+len);a.gain.setValueAtTime(0,t);a.gain.linearRampToValueAtTime(vol,t+rise);a.gain.exponentialRampToValueAtTime(.0008,t+len);o.connect(a).connect(to);o.start(t);o.stop(t+len+.02)}
function puffs(to,t,len,vol,f,f2,type='bandpass'){const s=ac.createBufferSource(),b=ac.createBiquadFilter(),a=ac.createGain();s.buffer=hiss;b.type=type;b.Q.value=.8;b.frequency.setValueAtTime(f,t);if(f2)b.frequency.exponentialRampToValueAtTime(f2,t+len);a.gain.setValueAtTime(0,t);a.gain.linearRampToValueAtTime(vol,t+len*.25);a.gain.exponentialRampToValueAtTime(.0008,t+len);s.connect(b).connect(a).connect(to);s.start(t,random()*.3,len+.05)}
const tone=(f,at,len,vol,type,to)=>{if(ac)note(bus.fx,f,ac.currentTime+at,len,vol,type,to)};
// 구호와 숫자는 기기의 한국어 목소리로 말한다
const NUM=n=>{const a=['','하나','둘','셋','넷','다섯','여섯','일곱','여덟','아홉'],b=['','열','스물'];return n===20?'스물':(['','열','스물'][floor(n/10)]||'')+a[n%10]};
const CALL=['영차!','읏차!','좋아!','힘내!','으랏차!'];
const korean=()=>{try{return speechSynthesis.getVoices().find(v=>/^ko/i.test(v.lang))}catch(e){}};try{speechSynthesis.getVoices()}catch(e){}
function speak(s){if(APP){post({say:s});return true}const v=korean();if(!v)return false;speechSynthesis.cancel();const u=new SpeechSynthesisUtterance(s);u.voice=v;u.lang='ko-KR';u.rate=1.25;u.pitch=1.1;speechSynthesis.speak(u);return true}
const snd={rep(n=S.rep,left=99){if(!ac||opt.rep==='off')return;const g=SONG[COURSES.indexOf(C)],t=ac.currentTime,F=bus.fx,i=(max(1,n)-1)%10,f=hz(g.root+12+g.scale[i%5]+12*floor(i/5));
  let said=false;if(opt.rep==='num')said=speak(NUM(n));if(opt.rep==='call')said=speak(left===0?'해냈다!':left===3?'세 개 남았다!':left===1?'마지막 하나!':n%10===0?'좋았어!':CALL[n%5]);
  const v=said?.3:1;puffs(F,t,.34,.13,900,3200);note(F,120,t,.14,.2,'sine',52);note(F,f,t+.03,.55,.15*v,'sine');note(F,f*4,t+.03,.09,.05*v,'sine');note(F,f*1.5,t+.1,.5,.06*v,'sine')},
 dash(){if(!ac)return;const t=ac.currentTime;puffs(bus.fx,t+.12,.3,.09,2600,1500);puffs(bus.fx,t+.22,1.3,.11,380,1300)},
 gate(){[7,12,16].forEach((n,i)=>tone(hz(SONG[COURSES.indexOf(C)].root+12+n),i*.05,.3,.06,'sine'))},jump(){if(ac)puffs(bus.fx,ac.currentTime,.9,.16,500,4200);[0,4,7,12].forEach((n,i)=>tone(hz(SONG[COURSES.indexOf(C)].root+12+n),.08+i*.08,.45,.08,'sine'))},land(){tone(130,0,.3,.3,'sine',45);if(ac)puffs(bus.fx,ac.currentTime,.5,.22,1800,400)},
 legend(){[0,4,7,12,16,19,24].forEach((n,i)=>{const f=hz(SONG[COURSES.indexOf(C)].root+7+n);tone(f,i*.17,1.4,.07,'sine');tone(f/2,i*.17,1.4,.045,'triangle')})},boom(){tone(90,0,.7,.14,'sine',35)},bell(){tone(1319,0,.9,.06,'sine');tone(880,.14,.9,.05,'sine')},rumble(){tone(60,0,2.5,.2,'triangle',32);if(ac)puffs(bus.fx,ac.currentTime,3.5,.16,220,90,'lowpass')}};
function title(s,t=1.5){$('title').textContent=s;$('title').classList.add('on');S.titleT=t}
function say(s,t=.8){$('say').textContent=s;S.sayT=t}
const GRUNT=['읏차!','으랏차!','영차!','쿵!','허잇!'],TRICKS=['스키 잡기!','한 바퀴 회전!','공중제비!','공중 스쿼트!'];
/* 밀고 미끄러지기: 한 개를 하면 폴을 앞에 짚고, 폴과 한쪽 스키로 눈을 밀어 부드럽게 빨라진 뒤 낮은 자세로 미끄러진다.
   미는 발은 왼쪽, 오른쪽 번갈아 바뀐다. */
const DASH=['쭉!','슝!','좋아!','시원하다!','달려!'];
const kick=()=>S.dash<6?ease((S.dash-.12)/.5)*exp(-max(0,S.dash-.62)/.95):0;
const shove=()=>ease((S.dash-.16)/.26)*(1-ease((S.dash-.5)/.5));   // 스키로 미는 정도
function dash(){S.dash=0;S.side=-S.side;snd.dash()}
function squat(){if(S.mode!=='ride'||S.paused||S.rep>=need())return;S.intro=0;S.rep++;S.total++;S.strike=0;snd.rep(S.rep,need()-S.rep);say(DASH[S.total%5]+' +'+METER+'m',1);{const i=stopNow();if(i>S.stop0&&S.total<TOTAL){S.stop0=i;hang('지금 여기',i)}}
 const gap=S.t-S.lastRep;S.rhythm=S.gap&&abs(gap-S.gap)<.7&&gap<7?S.rhythm+1:0;S.gap=gap<9?gap:0;if(S.gap){S.tempo.push(gap);S.tsum+=gap;S.tcnt++}S.lastRep=S.t;S.boost=min(11,S.boost+4+(S.rhythm>1?2:0));dash();S.hr=min(158,S.hr+2.2);
 const e=$('n');e.classList.remove('pop');void e.offsetWidth;e.classList.add('pop');
 if(S.total===TOTAL)launch('legend');else if(S.total===HALF)launch('cliff');else if(S.total===100)launch('big');else if(S.total%10===0)launch('jump');else if(S.total%5===0){S.ring=S.d+S.v*.55;snd.gate()}else if(S.rhythm>=3&&!S.sign&&!S.air&&S.titleT<=0)title('좋은 박자!',.7)}
function launch(k){if(S.air||S.ramp){S.queue=k;return}S.ramp={k,d:S.d+max(7,S.v*.42)};ramp.visible=true;ramp.scale.set(k==='jump'?1:1.5,k==='jump'?1:1.5,k==='jump'?1:1.3);const d=S.ramp.d,x=path(d)+weave(d);ramp.position.set(x,ground(x,d),-d);ramp.rotation.set(-Math.atan(SLOPE),0,0)}
const ramp=new T.Group();ramp.visible=false;scene.add(ramp);
{const s=new T.Shape();s.moveTo(-5.4,-.5);s.quadraticCurveTo(-1.6,-.1,0,1.25);s.lineTo(.5,1.1);s.lineTo(1.5,-1.2);s.lineTo(-5.4,-1.2);const g=new T.ExtrudeGeometry(s,{depth:3.6,bevelEnabled:true,bevelSize:.25,bevelThickness:.35,bevelSegments:3,curveSegments:14}).translate(0,0,-1.8).rotateY(PI/2);const m=new T.Mesh(g,new T.MeshLambertMaterial({color:0xf3f8ff}));m.castShadow=m.receiveShadow=true;ramp.add(m);for(const q of[-1,1])for(let i=0;i<3;i++){const r=new T.Mesh(ROCK,vmat);r.position.set(q*(2.1+hash(i)*.5),-.35,-i*1.2+1.6);r.scale.setScalar(.45+hash(i+q)*.4);r.castShadow=true;ramp.add(r)}}
const ring=new T.Group();ring.visible=false;scene.add(ring);for(let i=0;i<14;i++){const a=i/14*2*PI,m=new T.Mesh(new T.OctahedronGeometry(.17),new T.MeshBasicMaterial({color:i%2?0xffd23f:0xffffff}));m.position.set(cos(a)*1.9,1.5+sin(a)*1.9,0);ring.add(m)}
const weave=d=>SWAY*(1.9*sin(d/17)+.7*sin(d/9.1));
function takeoff(k){const n=floor(S.total/10)-1,tr=k==='jump'?n%4:k==='cliff'?2:k==='big'?1:4;S.air={k,t:0,dur:k==='jump'?2.1:k==='legend'?lerp(9,12.5,BIG):3.4,top:k==='jump'?5:k==='cliff'?14:k==='big'?18:lerp(50,120,BIG),tr};S.ramp=null;burst(36,1.5);if(k==='legend'){snd.legend();title(TOTAL>=100?'전설의 점프!':'완주 점프!',2.6);say('으아아아!',2)}else{snd.jump();title(k==='cliff'?'절벽 점프!':k==='big'?'100개 돌파!':TRICKS[tr],1.6);if(k==='big')works.fire(hero.root.position);say(k==='cliff'?'꺄아아!':'야호!',1.3)}shot(k==='legend'?'rise':n%2?'low2':'low')}
function land(){const k=S.air.k;S.air=null;S.h=0;S.shake=k==='jump'?.35:.8;snd.land();burst(k==='jump'?60:110,2.2);S.boost=min(18,S.boost+6);shot('chase');if(k==='cliff'){S.aval=8.5;title('눈사태다, 달려요!',2);say('으악, 도망쳐!',2);snd.rumble();shot('flee')}if(k==='legend'){S.end=.01;title(TOTAL+'개 완주!',3)}if(S.queue){const q=S.queue;S.queue=null;launch(q)}}
function shot(s){if(still&&s!=='camp'&&s!=='party')s='chase';S.shot=s;S.shotT=0}
function burst(n,p){if(still)n=6;const h=hero.root.position;for(let i=0;i<n;i++){const a=random()*2*PI;(i%3?spray:spray2).add(h.x+cos(a)*.5,h.y+.1,h.z+sin(a)*.5,cos(a)*3.4*p*random(),1+3.4*p*random(),sin(a)*3*p*random()-S.v*.55,.5+random()*.6)}}
function toCamp(){S.mode='camp';S.lodge=lodge(S.slope);S.rest=S.restAll=S.slope<SLOPES?restOf(S.slope):30;S.campT=0;S.extra=0;S.why=0;hut.visible=S.lodge;tent.visible=!S.lodge;S.hr0=APP?live.hr0||Math.round(S.hr):Math.round(max(S.hr,136));if(!APP)S.hr=S.hr0;S.aval=0;balls.count=0;ramp.visible=ring.visible=false;pick(S.route);snd.bell();$('title').classList.remove('on');S.sayT=0;const d=S.d;FLAT=d;terrain(d,true);camp.position.set(path(d),ground(path(d),d)+.35,-d);camp.visible=true;shot('camp');S.snap=true}
function more(auto){S.rest=max(0,S.rest)+15;S.restAll+=15;if(auto){S.extra++;S.why=1;snd.bell()}else S.why=0}
function fromCamp(){S.slope=S.slope<SLOPES?S.slope+1:1;S.rep=0;S.total=(S.slope-1)*SIZE;S.route=S.next;S.mode='ride';S.wait=0;S.boost=6;FLAT=null;S.d+=6;terrain(S.d,true);S.stop0=stopNow();hang('다음 장소',S.stop0+1);S.lastRep=-9;S.gap=0;S.tempo=[];S.air=S.ramp=S.queue=S.ring=null;S.h=0;S.paused=false;camp.visible=false;marks.length=0;say('잘 먹었다!',1.4);snd.gate();shot('chase');S.snap=true}
function go(k){audio();if(S.mode!=='ride'||S.air||S.ramp||S.end)return;let t=TOTAL;if(k==='cliff')t=HALF;if(k==='jump'){const ok=[];for(let x=10;x<TOTAL;x+=10)if(x!==HALF&&x!==100)ok.push(x);t=ok.find(x=>x>S.total)||ok[0]}if(!t)return;S.paused=false;S.wait=0;S.total=t-1;S.slope=floor((t-1)/SIZE)+1;S.rep=(t-1)%SIZE;squat()}
function pick(r){S.next=r;document.querySelectorAll('[data-r]').forEach(b=>b.setAttribute('aria-pressed',+b.dataset.r===r))}
function choose(i){hero.root.visible=false;hero=heroes[i];document.querySelectorAll('[data-p]').forEach(b=>b.setAttribute('aria-pressed',+b.dataset.p===i))}

function step(dt){
 if(S.titleT>0&&(S.titleT-=dt)<=0)$('title').classList.remove('on');S.sayT-=dt;if(S.paused)return;S.t+=dt;S.shotT+=dt;
 if(S.stop)return;
 if(S.mode==='camp'){S.rest-=dt;S.campT+=dt;S.hr+=(102-S.hr)*dt*.045*(1-.5*S.near);const h=camp.position;if(random()<dt*14)spark.add(h.x+(random()-.5)*.4,h.y+.6,h.z+1.5,(random()-.5)*.5,1.2+random(),(random()-.5)*.5,.9,-.4);if(random()<dt*3)smoke.add(h.x,h.y+1.2,h.z+1.5,.25,.9,-.1,2,0);if(S.rest<=0&&APP)S.rest=0;else if(S.rest<=0){if(S.hr0-S.hr<20&&S.extra<2)more(true);else fromCamp()}return}
 let k=1;if(S.air&&S.air.k==='legend'&&!still&&S.air.t>.4&&S.air.t<1.5)k=.4;const d=dt*k;S.intro-=dt;S.strike+=dt/.8;S.boost*=exp(-d/3.2);
 const goal=S.end?max(0,1-S.end/2.6):1;S.dash+=d;const kk=kick();S.v=(C.speed+S.boost+(S.air?0:9*kk))*goal;S.pull+=((still?.3:1)*kk-S.pull)*min(1,dt*3.2);S.d+=S.v*d;S.dist+=S.v*d;S.tuck+=((S.boost>4?1:.2)-S.tuck)*min(1,dt*4);S.hr+=(118-S.hr)*dt*.02;S.shake=max(0,S.shake-dt*1.3);{const full=S.total>=TOTAL||S.mode==='pick'||S.rep>=need(),aim=S.total*METER+(full?0:METER*.8*(1-exp(-max(0,S.strike*.8)/7)));S.show+=(aim-S.show)*(1-exp(-dt*2.2));S.near=S.show/GOAL}
 if(S.ramp&&S.d>=S.ramp.d)takeoff(S.ramp.k);if(S.ring&&S.d>=S.ring){S.ring=null;S.boost=min(18,S.boost+6);const h=hero.root.position;for(let i=0;i<40&&!still;i++){const a=i/40*2*PI;stars.add(h.x+cos(a)*1.4,h.y+1.3+sin(a)*1.4,h.z,cos(a)*2,sin(a)*2,-S.v*.8,.7,2)}}
 const old=S.h;if(S.air){const a=S.air;a.t+=d;const p=a.t/a.dur;if(p>=1)land();else{S.h=a.k==='legend'?a.top*pow(sin(PI*p),1.15)+1.2*(1-p):(a.top*4*p*(1-p)+1.2*(1-p));if(a.k==='legend'){S.night=ease((p-.12)/.25);if(p>.45&&!S.town){S.town=true;V0=S.d+S.v*(a.dur-a.t)-46;terrain(S.d,true)}if(p>.42&&S.shot==='rise'){shot('fly');S.snap=true};if(p>.8&&S.shot==='fly')shot('chase');if(p>.24&&random()<dt*2.6)works.fire(hero.root.position);if(!still&&random()<dt*50){const h=hero.root.position;stars.add(h.x+(random()-.5)*.8,h.y+random(),h.z+.6,(random()-.5),random()-.5,2,.9,1)}}}}S.vy=(S.h-old)/max(dt,.001);
 if(S.end){S.end+=dt;if(random()<dt*2)works.fire(hero.root.position);if(S.end>2.2&&S.shot!=='party'){shot('party');S.titleT=.01};if(S.end>5&&S.mode!=='end'){post({over:true});S.mode='end';S.auto=false;$('title').classList.remove('on');$('auto').setAttribute('aria-pressed',false)}}
 if(S.aval>0){S.aval-=dt;if(!still)S.shake=max(S.shake,.13);if(S.aval<3.6&&S.shot==='flee')shot('chase');if(S.aval<=0){title('빠져나왔어요!',1.4);say('휴, 살았다',1.4)}}
 if(!S.air&&S.v>2){const h=hero.root.position,tu=weave(S.d+.5)-weave(S.d-.5),n=still?0:(S.v*4+abs(tu)*160+70*kk)*dt;for(let i=0;i<n||random()<n-i;i++){const q=random()<.5?-1:1;(random()<.6?spray:spray2).add(h.x+q*.22,h.y+.05,h.z+.5,-tu*9+(random()-.5)*1.6,.8+random()*(1.4+abs(tu)*6),-S.v*.35,.3+random()*.45);if(i>12)break}
  if(!still&&S.dash<1){const m=shove(),q=S.side;for(let i=0;i<m*5;i++)(random()<.6?spray:spray2).add(h.x+q*(.42+random()*.2),h.y+.05,h.z+.35+random()*.4,q*(.8+random()*2.4),.7+random()*1.7,-S.v*.45+random()*2,.3+random()*.4)}}
 if(S.auto&&S.mode==='ride'&&(S.autoT+=dt)>2.4){S.autoT=0;squat()}
 if(S.rep>=need()&&S.total!==TOTAL&&!S.air&&!S.ramp&&!S.ring&&S.aval<=0){S.wait+=dt;if(S.wait>1.8&&(!APP||live.phase==='rest'))toCamp()}
}

/* ---------- 장면 맞추기 ---------- */
const off=V(0,3,6.5),look=V(0,0,-7);let vo=.07,roll=0;
function pose(dt){
 const r=hero.root,t=S.t,o={feet:[[-.2,0,0],[.2,0,0]],hands:[[-.5,.75,-.35],[.5,.75,-.35]],c:.3,wind:unit(S.v/22),vy:S.vy};r.visible=true;
 if(S.mode==='camp'||S.stop){r.position.copy(camp.position).add(V(.55,.0,-.2));r.rotation.set(0,PI-.22,0);hero.pivot.rotation.set(0,0,0);const b=breath(),bite=S.rest<1.6;Object.assign(o,{sit:1,c:.62,wind:.08,vy:0,feet:[[-.24,0,-.62,.1,.15],[.24,0,-.62,.1,-.15]],hands:[[-.26,.98+.02*sin(t*2),-.4],bite?[.12,1.08,-.45]:[.34,.82,-.5]],nod:-.06+.05*b.v,tilt:sin(t*.8)*.05,look:.12*sin(t*.5),happy:bite||(t%7<1.5),wow:false});hero.in.scale.set(1+.012*b.v,1+.03*b.v,1+.02*b.v);hero.marsh.material.color.set('#ffffff').lerp(col('#c9772e'),ease(1-S.rest/S.restAll));hero.pose(o,t,dt);return}
 const x=path(S.d)+weave(S.d),y=ground(x,S.d),e=.6,x2=path(S.d+e)+weave(S.d+e),yaw=-(x2-x)/e,air=S.air,p=air?air.t/air.dur:0;
 r.position.set(x,y+S.h+.03,-S.d);const pitch=Math.atan2(ground(x2,S.d+e)-y,e);r.rotation.set(air?lerp(pitch,0,ease(p*4))*(p>.85?1-(p-.85)*2:1):pitch,air?0:yaw*.9,air?0:yaw*.55,'YXZ');
 const k=S.strike;let squash=0;hero.pivot.rotation.set(0,0,0);
 if(S.end>1.6){r.rotation.set(0,yaw*(1-ease((S.end-1.6)/.8)),0);const b=S.end*3.4,q=abs(sin(b));Object.assign(o,{c:1-q*.95,hop:max(0,q-.8)*.8,free:1,happy:1,wind:.1,hands:[[-.62,1.25+.45*q,-.15],[.62,1.25+.45*q,-.15]],feet:[[-.3,0,0,0,.25],[.3,0,0,0,-.25]],tilt:sin(b*.5)*.18});squash=(q-.5)*.08}
 else if(air){const tr=air.tr,q=ease((p-.12)/.72),fl=sin(t*13)*.03;
  if(tr===0)Object.assign(o,{c:.85,feet:[[-.24,.34,-.1,.25,0,.12],[.24,.34,-.1,.25,0,-.12]],hands:[[-.95,1.35,.1],[.34,.42,-.22]],happy:1});
  if(tr===1){hero.pivot.rotation.y=q*2*PI;Object.assign(o,{c:.45,feet:[[-.2,.12,0],[.2,.12,0]],hands:[[-.8,.95,0],[.8,.95,0]],wow:1})}
  if(tr===2){hero.pivot.rotation.x=q*2*PI*(air.k==='cliff'?2:1);Object.assign(o,{c:.95,feet:[[-.2,.36,-.08,.15],[.2,.36,-.08,.15]],hands:[[-.42,.62,-.42],[.42,.62,-.42]],wow:1})}
  if(tr===3){const s=.5-.5*cos(ease((p-.1)/.75)*6*PI);Object.assign(o,{c:s,feet:[[-.26,.3*s,0,0,.2],[.26,.3*s,0,0,-.2]],hands:[[-.25,.9,-.72],[.25,.9,-.72]],free:1,effort:s>.4,happy:s<.4})}
  if(tr===4){const s=ease((p-.18)/.14)*(1-ease((p-.8)/.12));hero.pivot.rotation.set(-1.25*s+q*0,0,sin(t*1.3)*.16*s+ease((p-.5)/.2)*2*PI);Object.assign(o,{c:lerp(.6,.02,s),free:s>.5,feet:[[-.17,.05+fl,.1*s,.5*s],[.17,.05-fl,.1*s,.5*s]],hands:[[lerp(-.6,-.34,s),lerp(.9,1.5,s),-.25*s],[lerp(.6,.3,s),lerp(.9,1.75,s),-.3*s]],nod:.95*s,happy:s>.8,wow:s<.8})}
  o.wind=.9;squash=p<.12?.14*(1-p/.12):0}
 else{let c=lerp(.22,.6,S.tuck),push=0;if(k<1){c=k<.24?lerp(c,1,ease(k/.24)):k<.5?lerp(1,-.05,ease((k-.24)/.26)):lerp(-.05,c,ease((k-.5)/.5));push=sin(unit((k-.18)/.62)*PI);o.hop=.14*sin(unit((k-.36)/.3)*PI);o.effort=k<.45;squash=k<.24?-.14*sin(k/.24*PI/2):k<.55?.1*sin((k-.24)/.31*PI):0}
  const w=S.tuck,s=S.d*.37;
  {const u=S.dash,reach=ease(u/.2)*(1-ease((u-.16)/.26)),back=ease((u-.18)/.3)*(1-ease((u-.72)/.7)),m=shove(),low=ease((u-.45)/.5)*(1-ease((u-1.5)/1.2));
   push=back;c=lerp(.52,.64,w)-.06*reach+.14*low;o.hop=0;o.effort=u>.12&&u<.55;o.happy=u>.7&&u<1.5;o.bend=-.12*back-.06*low;squash=0;S.lean=[reach,back,m]}
  o.c=c;o.feet=[[-.2,o.hop||0,-.06*sin(s)],[.2,o.hop||0,.06*sin(s)]];o.hands=[-1,1].map(q=>[q*lerp(lerp(.56,.3,w),.5,push),lerp(lerp(.92,.62,w),.55,push)-c*.05,lerp(lerp(-.42,-.62,w),.34,push)]);o.pole=lerp(-1.05,-.5,1-w)*(1-push)-.9*push;o.poleOut=.16;if(S.lean){const[a,b,m]=S.lean,q=S.side,k=q>0?1:0;o.hands=o.hands.map(([x,y,z],i)=>[lerp(lerp(x,(i*2-1)*.34,a),(i*2-1)*.5,b),lerp(lerp(y,.98,a),.66,b),lerp(lerp(z,-.72,a),.46,b)]);o.pole=lerp(lerp(o.pole,-.12,a),-1.2,b);
   const f=o.feet[k],g=o.feet[1-k];f[0]+=q*.27*m;f[2]+=.3*m;f[3]=0;f[1]-=.05*m;f[4]=-q*.36*m;f[5]=-q*.1*m;g[0]-=q*.03*m;g[2]-=.1*m;hero.pivot.rotation.z=q*.1*m;o.twist+=q*.1*m;o.tilt-=q*.07*m}
  if(S.intro>0){o.look=PI*0;const u=min(1,S.intro*2);o.hands[1]=[.75,1.45+.02*sin(t),-.1];o.hands[1][0]+=.16*sin(t*11)*u;o.happy=1;o.c=.25}
  if(S.aval>0){o.wow=1;o.look=.35*sin(t*5)}}
 hero.in.scale.set(1-squash*.5,1+squash,1-squash*.5);hero.pose(o,t,dt)}
const C0=()=>C;
const breath=()=>{const t=S.campT%10;return t<4?{in:true,v:ease(t/4),n:Math.ceil(4-t)}:{in:false,v:1-ease((t-4)/6),n:Math.ceil(10-t)}};
const tv=V(),tq=V();
function draw(dt=1/60){
 const camping=S.mode==='camp'||S.stop;let a=MOOD[S.route],b=MOOD[2],n=S.night;if(camping&&S.route!==2){n=.62}mood(a,b,n);skyU.night.value=now.night;skyU.star.value=now.star;skyU.t.value=S.t;
 pose(dt);const h=hero.root.position;if(!camping)terrain(S.d);
 // 자국
 if(S.mode==='ride'&&!S.paused){const l=marks[0];if(!l||S.d-l.d>.55){marks.unshift({d:S.d,x:h.x,on:!S.air});if(marks.length>TR)marks.pop()}}
 trail.forEach((m,q)=>{const p=m.geometry.attributes.position;for(let i=0;i<TR;i++){const k=marks[i];if(!k||!k.on||camping){p.setXYZ(i*2,h.x,-9e4,h.z);p.setXYZ(i*2+1,h.x,-9e4,h.z);continue}const x=k.x+(q?.15:-.15);p.setXYZ(i*2,x-.055,ground(x,k.d)+.035,-k.d);p.setXYZ(i*2+1,x+.055,ground(x,k.d)+.035,-k.d)}for(let i=1;i<TR;i++)if(p.getY(i*2)<-1e4||p.getY(i*2-2)<-1e4){p.setXYZ(i*2,p.getX(i*2-2),p.getY(i*2-2),p.getZ(i*2-2));p.setXYZ(i*2+1,p.getX(i*2-1),p.getY(i*2-1),p.getZ(i*2-1))}p.needsUpdate=true});
 // 불
 if(!camping){fireL.position.set(h.x+1.5,h.y+3,h.z-3.5);fireL.intensity=S.town&&S.h<12?26*(1-S.h/12):0}else{fireL.position.copy(camp.position).add(tv.set(0,1.1,1.5));fireL.intensity=7+sin(S.t*17)*1.2+sin(S.t*29)*.8;for(const f of flames){const[s,i]=f.k,j=sin(S.t*(9+i*3)+i*2+s*5);const H2=(i===1?.92:.62)*(1+.14*j)*s;f.position.set((i-1)*.15*s+j*.02,.1+H2/2,1.55+cos(i*2)*.08*s+(1-s)*.22);f.scale.set(.17*s+.03,H2,.17*s+.03);f.rotation.z=j*.12}}
 // 눈사태
 if(S.aval>0){const u=ease(min(S.aval,8.5-S.aval)/1.1),g=(5.5+S.boost*.16)-1.9*u;balls.count=260;for(let i=0;i<260;i++){const ph=(S.t*(1.5+hash(i)*.8)+hash(i+9))%1,x=h.x+(hash(i+3)-.5)*22,d=S.d-g-hash(i+5)*9+ph*1.6,s=(.35+pow(hash(i+7),2)*1.25)*u,y=ground(x,d)+s*.3+sin(ph*PI)*1.9*hash(i+1)+hash(i+5)*hash(i+13)*5;M.compose(tv.set(x,y,-d),Q.setFromEuler(E.set(-S.t*5+i,i,0)),tq.set(s,s,s));balls.setMatrixAt(i,M);if(random()<dt*1.6&&!still)puff.add(x,y+s,-d,(random()-.5)*4,2+random()*3,-S.v,.6)}balls.instanceMatrix.needsUpdate=true}else balls.count=0;
 ramp.visible=ramp.visible&&-ramp.position.z>S.d-14&&!camping;marker.visible=marker.visible&&marker.d>S.d-10&&!S.town&&!camping;if(marker.visible&&mkFlag.visible)mkFlag.f.shape((u,v)=>[u*1.900,5.080-v*1.260-.1*u+.05*sin(u*7-S.t*7),.13*u*sin(u*8-S.t*8)]);ring.visible=!!S.ring;if(S.ring){const x=path(S.ring)+weave(S.ring);ring.position.set(x,ground(x,S.ring),-S.ring);ring.children.forEach((m,i)=>{m.rotation.y=S.t*4+i;m.scale.setScalar(1+.25*sin(S.t*8+i))})}
 for(const[t,i,x,y,z,s,ry]of crowd)if(abs(z-h.z)<70){const j=abs(sin(S.t*6+i*1.7))*.45;M.compose(tv.set(x,y+j,z),Q.setFromAxisAngle(tq.set(0,1,0),ry),V(s,s*(1+j*.15),s));I[t].setMatrixAt(i,M);I[t].instanceMatrix.needsUpdate=true}
 // 굴뚝 연기
 if(random()<dt*4)for(const k of['h0','h1','h2']){const m=I[k];if(m.count&&random()<.6){m.getMatrixAt(floor(random()*m.count),M);tv.set(1.2,5.8,-1.2).applyMatrix4(M);if(abs(tv.z-h.z)<90)smoke.add(tv.x,tv.y,tv.z,.3,1,-.1,2.6,0)}}
 // 카메라
 let s=SHOT[S.mode==='ride'&&S.intro>0&&S.shot==='chase'?'intro':S.shot]||SHOT.chase;const r=S.snap?1:1-exp(-dt*(S.shot==='chase'?3.1:4.4));S.snap=false;const orb=S.shot==='party'?sin(S.t*.5)*.5:S.shot==='fly'?S.shotT*.24:S.shot==='camp'?sin(S.t*.16)*.13:0;tv.set(...s[0]);tv.applyAxisAngle(tq.set(0,1,0),orb);if(S.shot==='chase'&&S.town&&!S.end)tv.y+=.5;off.lerp(tv,r);look.lerp(tv.set(...s[1]),r);vo+=(s[3]-vo)*r;
 const C=camping?camp.position:h,wx=camping?0:-(h.x-path(S.d))*.45*(S.shot==='chase'?1:0);const pl=S.shot==='chase'&&!camping?S.pull:0;cam.position.set(C.x+off.x+wx,C.y+off.y+pl*.16,C.z+off.z+pl);const cd=-cam.position.z,gy=ground(cam.position.x,cd)+.55;if(cam.position.y<gy)cam.position.y=gy;if(S.shake>0&&!still)cam.position.add(tv.set((random()-.5)*.35*S.shake,(random()-.5)*.35*S.shake,0));cam.up.set(0,1,0);cam.lookAt(tv.set(C.x+look.x+wx*.4,C.y+look.y,C.z+look.z));
 cam.fov=(camping?56:62+max(0,SLOPE-.25)*16)+(still||S.shot!=='chase'?0:unit((C0().speed+S.boost-11)/16)*7+4*kick());cam.setViewOffset(W,H,0,H*(vo+(S.shot==='chase'&&H<700?.05:0)),W,H);cam.updateProjectionMatrix();
 sky.position.copy(cam.position);far.position.set(cam.position.x*.98,base(S.d)+(S.h>20?0:0),-S.d);const q=ease(S.near);{const st=max(0,SLOPE-.25),z=lerp(600,1450,BIG),zz=z*pow(300/z,S.near);valley.position.set(lerp(-40,-6,q),-zz*(lerp(.172,.206,q)+st*.62),-zz);valley.scale.setScalar(lerp(.85,1.3,q));peaks.position.y=.42*(lerp(-30,-190,BIG)+q*55-st*70)}valley.visible=!S.town;
 fill.position.copy(cam.position).add(tv.set(0,3,0));fill.target.position.copy(h);fill.intensity=lerp(.75,1.15,now.night);sun.target.position.set(h.x,h.y-S.h,h.z-6);sun.position.copy(sun.target.position).addScaledVector(now.dir,60);steady(sun,48/1024);
 backdrop(h);
 // 떨어지는 눈
 flakes.material.size=lerp(LD.flake[1],.17,now.snow);flakes.material.color.set(LD.flake[0]).lerp(white,now.snow);const f=flakes.geometry.attributes.position,B=30;for(let i=0;i<f.count;i++){let y=f.getY(i)-dt*(1.3+hash(i))*(1+now.snow*1.4+max(0,SLOPE-.4)*2),x=f.getX(i)+sin(S.t+i)*dt*.4+max(0,SLOPE-.4)*(26+14*sin(S.t*.7))*dt*(.6+hash(i+2)*.8);f.setXYZ(i,((x-cam.position.x+15)%B+B)%B+cam.position.x-15,((y-cam.position.y+15)%B+B)%B+cam.position.y-15,((f.getZ(i)-cam.position.z+24)%B+B)%B+cam.position.z-24)}f.needsUpdate=true;
 // 구름바다
 const cl=S.air&&S.air.k==='legend'?1:0;for(const c of clouds){const i=c.k;c.visible=cl&&S.h>3;if(!c.visible)continue;const deep=i<70,gyy=h.y-S.h,yy=deep?gyy+58+hash(i)*16:gyy+16+hash(i)*30;const zz=deep?h.z+75-((hash(i+5)*150+S.d*.9)%150):h.z-3-hash(i+5)*16;c.position.set(h.x+(hash(i+20)-.5)*(deep?130:22),yy,zz);const z=deep?34+hash(i+2)*14:9+hash(i+2)*8;c.scale.set(z*1.7,z*.75,1);c.material.opacity=deep?ease((S.h-60)/14)*.6:.55*unit(1-abs(S.h-(yy-gyy))/14);c.material.color.copy(now.sky).lerp(white,.4)}
 if(!S.paused){spray.step(dt);spray2.step(dt);stars.step(dt);spark.step(dt);smoke.step(dt);puff.step(dt);works.step(dt)}
 if(S.mode!=='pick')R.render(scene,cam);hud(h)}

/* ---------- 글자 ---------- */
const pz=i=>{const e=$(i);e.classList.toggle('on',S.paused);e.setAttribute('aria-label',S.paused?'계속하기':'일시정지')};
const put=(i,v)=>{const e=$(i);v=String(v);if(e.textContent!==v)e.textContent=v};
function rail(){$('ticks').innerHTML=C.stops.slice(1).map(([k,n])=>`<i style="top:${k/TOTAL*100}%"></i><b style="top:${k/TOTAL*100}%">${n}</b>`).join('');$('dots').innerHTML='<i><u></u></i>'.repeat(SLOPES);$('cliff').disabled=!HALF}
const TIPS=['다리를 가볍게 털어 주세요.','물을 한 모금 마셔도 좋아요.','어깨에 힘을 빼 보세요.'];
// 심박수 구간: 이 값 아래면 그 이름과 색
const ZONE=[[115,'편안해요','#5cb8ff'],[140,'적당해요','#5fe08f'],[155,'힘차요','#ffb13d'],[999,'높아요','#ff7b7b']],MARKS=[0,31.25,62.5,81.25,100],zoneAt=v=>{const e=[ZONE[0][0]-25,ZONE[0][0],ZONE[1][0],ZONE[2][0],ZONE[2][0]+15];let i=0;while(i<3&&v>e[i+1])i++;return max(3,min(97,lerp(MARKS[i],MARKS[i+1],(v-e[i])/(e[i+1]-e[i]))))};
let beat=0,beatT=0;const hearts=document.querySelectorAll('.hb');
/* 심박 산: 심장이 힘들수록 스키 타는 사람이 산 위로 올라간다. 쉴 때는 반대로 골짜기로 내려온다 */
const SKIER='<svg class="skier" viewBox="0 0 24 24" aria-hidden="true"><g fill="none" stroke-linecap="round" stroke-linejoin="round"><g stroke="#0b1b40" stroke-width="6.500"><path d="M2 21.500h19q1.500 0 1.800-1.500M12.500 19l2-4.500-4.500-2.800 3-5M11.500 8.500l4.500 3"/><circle cx="14.500" cy="4" r="1.600"/></g><path d="M2 21.500h19q1.500 0 1.800-1.500" stroke="#ffc34d" stroke-width="2.200"/><path d="M12.500 19l2-4.500-4.500-2.800 3-5M11.500 8.500l4.500 3" stroke="#fff" stroke-width="3"/><circle cx="14.500" cy="4" r="1.800" fill="#ff5a4d" stroke="#ff5a4d" stroke-width="2"/></g></svg>';
const RH=42,ridgeY=t=>RH-6-(pow(t,1.25)*24+1.7*sin(t*19)+.7*sin(t*41+1)),valeY=t=>12+(t*t*(3-2*t))*(RH-19)+1.2*sin(t*17);
const miniFir=(x,y,k=1)=>`<path d="M${x} ${(y-9*k).toFixed(1)}l${3.2*k} ${5*k}h${-1.4*k}l${2.4*k} ${4*k}h${-8.4*k}l${2.4*k} ${-4*k}h${-1.4*k}z" fill="#3aa07c"/>`;
function hill(e,f,bands,extra=''){const n=60,pt=(a,b)=>{const p=[];for(let i=0;i<=n;i++){const t=lerp(a,b,i/n);p.push((t*150).toFixed(1)+' '+f(t).toFixed(1))}return p.join('L')};let a=0;
 e.innerHTML=`<svg viewBox="0 0 150 ${RH}" preserveAspectRatio="none" aria-hidden="true">${bands.map(([b,c])=>{const g=`<path d="M${a*150} ${RH}L${pt(a,b)}L${b*150} ${RH}z" fill="${c}"/>`;a=b;return g}).join('')}${extra}<path d="M${pt(0,1)}" fill="none" stroke="#fff" stroke-width="3.400" stroke-linecap="round"/></svg>${SKIER}`;
 const m=e.querySelector('.skier');let now=-1,lean=0;return(t,dir=1)=>{t=max(.05,min(.95,t));now=now<0||still?t:now+(t-now)*.12;lean=Math.atan((f(now+.03)-f(now-.03))/9*(e.clientWidth/150||1))/deg*.8;m.style.left=now*100+'%';m.style.top=f(now)/RH*100+'%';m.style.transform=`translate(-50%,-94%) rotate(${lean.toFixed(1)}deg) scaleX(${dir})`}}
const heartHill=hill($('hillh'),ridgeY,[[.3125,'#5cb8ff'],[.625,'#4fd282'],[.8125,'#ffb13d'],[1,'#ff6b6b']],miniFir(9,ridgeY(.06)+1)+miniFir(19,ridgeY(.127)+1,.75));
const coolHill=hill($('hillc'),valeY,[[.3,'#ff8a6b'],[.68,'#ffc34d'],[1,'#4fd282']],miniFir(137,valeY(.913)+1)+miniFir(144,valeY(.96)+1,.75));
/* 스쿼트 속도: 두 깃발 사이로 지나가면 딱 좋은 빠르기. 2.2초보다 짧으면 빠르고 4.2초보다 길면 느리다 */
const FAST=2.2,SLOW=4.2,gateY=t=>19+t*14+1.8*sin(t*9),flag=(x,c)=>{const y=gateY(x/150)+4;return`<path d="M${x} ${y}V${y-19}" stroke="#0b1b40" stroke-width="2.200"/><path d="M${x+.5} ${y-19}l13 4.500-13 4.500z" fill="${c}"/>`};
const tempoRun=hill($('hillt'),gateY,[[.33,'#9db6d8'],[.67,'#4fd282'],[1,'#ffb13d']],flag(49.500,'#ff5a4d')+flag(100.500,'#3f8fff'));
const TEMPO=[[FAST,'빨라요','#ffb13d'],[SLOW,'딱 좋아요','#5fe08f'],[99,'느려요','#b9cdec']];
const tempoAt=v=>v<=FAST?lerp(.95,.67,unit((v-1)/(FAST-1))):v<=SLOW?lerp(.67,.33,(v-FAST)/(SLOW-FAST)):lerp(.33,.05,unit((v-SLOW)/3));
function tempo(){const a=S.tempo.slice(-3),done=S.rep>=need(),idle=S.lastRep>0&&!done?S.t-S.lastRep:0;let v=a.length?a.reduce((x,y)=>x+y,0)/a.length:0;if(v&&idle>max(v,SLOW))v=min(9.9,idle);
 const z=v?TEMPO.find(z=>v<z[0]):[0,idle>SLOW?'기다려요':'재는 중','#c9d8f2'];put('tn',v?v.toFixed(1)+'초':'–');put('tz',v&&idle>7?'기다려요':z[1]);$('tempo').style.setProperty('--z',z[2]);$('hillt').classList.toggle('off',!v);tempoRun(v?tempoAt(v):.5);$('tempo').setAttribute('aria-label',v?`스쿼트 한 개에 ${v.toFixed(1)}초, ${z[1]}`:'스쿼트 속도 재는 중')}
function thump(){const d=S.t-beatT;beatT=S.t;if(still)return;if(d>0&&d<1)beat=(beat+d*S.hr/60)%1;const k=1+.24*exp(-beat*7)-.05*exp(-pow((beat-.45)*7,2));hearts.forEach(e=>e.style.transform=`scale(${k.toFixed(3)})`)}
const TAGS=[...document.querySelectorAll('.tag')];
const signOn=()=>S.sign&&S.sign.t>0&&S.sign.t<SIGN-.3,SIGN=1.6;let signAt=0;
// 나무판: 널빤지 세 장에 나이테, 옹이, 갈라진 틈, 쇠못, 위에 쌓인 눈을 그린다
{const c=$('wood'),W2=720,H2=400,g=c.getContext('2d');c.width=W2;c.height=H2;const top=34,ph=112,L=14,R2=W2-14;
 for(let k=0;k<3;k++){const y0=top+k*(ph+4),l=L+[6,0,9][k],rr=R2-[2,8,0][k],y1=y0+ph,edge=()=>{g.beginPath();g.moveTo(l,y0+3);for(let x=l;x<=rr;x+=12)g.lineTo(x,y0+noise(x/60,k*7)*3);for(let y=y0;y<=y1;y+=7)g.lineTo(rr+noise(y/9,k+3)*5,y);for(let x=rr;x>=l;x-=12)g.lineTo(x,y1+noise(x/50,k*5+2)*3);for(let y=y1;y>=y0;y-=7)g.lineTo(l+noise(y/9,k+9)*5,y);g.closePath()};
  g.save();g.shadowColor='rgba(10,14,30,.55)';g.shadowBlur=12;g.shadowOffsetY=7;edge();g.fillStyle='#6d4a2e';g.fill();g.restore();g.save();edge();g.clip();
  const b=[[166,121,79],[153,109,70],[173,129,86]][k],kx=[590,110,480][k],ky=y0+[70,36,78][k],im=g.getImageData(0,y0-6,W2,ph+12),D=im.data;
  for(let y=0;y<ph+12;y++)for(let x=0;x<W2;x++){const i=(y*W2+x)*4;if(!D[i+3])continue;const Y=y+y0-6,dx=(x-kx)/2.6,dy=Y-ky,d=hypot(dx,dy),push=26*exp(-d*d/900)*(dy<0?-1:1),v=Y-push+7*noise(x/210,Y/70+k*11)+2.2*noise(x/60,Y/16),ring=.5+.5*sin(v*.52+3*noise(x/330,v/26+k*5)),fine=noise(x/46,Y*1.15+k*31),pore=noise(x/15,Y*.95+k*77);
   let m=.8+.24*pow(ring,.7)+.13*fine-(pore>.42?.17:0);if(d<17)m*=.5+.35*(.5+.5*sin(d*1.5));else if(d<22)m*=.72;m*=.93+.12*noise(x/120,k*3.3);const gray=unit(.16+.3*noise(x/90,Y/40+k));const l3=(b[0]+b[1]+b[2])/3;for(let q=0;q<3;q++)D[i+q]=min(255,max(0,lerp(b[q],l3*1.08,gray*.55)*m))}
  g.putImageData(im,0,y0-6);
  // 갈라진 틈
  for(const[x0,yy,len]of[[l,y0+[30,82,52][k],[120,70,95][k]],[rr,y0+[88,24,40][k],-[80,130,60][k]]]){g.beginPath();g.moveTo(x0,yy-2.5);for(let t=0;t<=1;t+=.1)g.lineTo(x0+len*t,yy+noise(t*5+k,yy)*4-2.5*(1-t));for(let t=1;t>=0;t-=.1)g.lineTo(x0+len*t,yy+noise(t*5+k,yy)*4+2.5*(1-t));g.fillStyle='rgba(26,14,7,.85)';g.fill()}
  let q=g.createLinearGradient(0,y0,0,y1);q.addColorStop(0,'rgba(255,226,180,.5)');q.addColorStop(.045,'rgba(255,226,180,.06)');q.addColorStop(.8,'rgba(20,10,4,0)');q.addColorStop(1,'rgba(20,10,4,.62)');g.fillStyle=q;g.fillRect(0,y0-6,W2,ph+12);
  q=g.createLinearGradient(l,0,rr,0);q.addColorStop(0,'rgba(20,10,4,.5)');q.addColorStop(.035,'rgba(20,10,4,0)');q.addColorStop(.965,'rgba(20,10,4,0)');q.addColorStop(1,'rgba(20,10,4,.5)');g.fillStyle=q;g.fillRect(0,y0-6,W2,ph+12);g.restore();
  for(const x of[62,W2-62]){const y=y0+ph/2;g.fillStyle='rgba(15,8,4,.55)';g.beginPath();g.arc(x+1,y+3,9,0,7);g.fill();const n=g.createRadialGradient(x-3,y-3,1,x,y,8);n.addColorStop(0,'#d5d8dc');n.addColorStop(.5,'#7d8187');n.addColorStop(1,'#3a3c40');g.fillStyle=n;g.beginPath();g.arc(x,y,7.5,0,7);g.fill()}}
 // 눈
 g.save();g.shadowColor='rgba(20,30,60,.4)';g.shadowBlur=5;g.shadowOffsetY=4;const n=g.createLinearGradient(0,8,0,56);n.addColorStop(0,'#fff');n.addColorStop(1,'#c9d9ee');g.fillStyle=n;g.beginPath();g.moveTo(16,40);for(let x=16;x<=W2-16;x+=8){const e=min(1,(x-16)/40,(W2-16-x)/40);g.lineTo(x,38-(13+9*noise(x/75,4))*pow(max(0,e),.6))}for(let x=W2-16;x>=16;x-=8)g.lineTo(x,42+max(0,noise(x/34,9))*17);g.closePath();g.fill();g.restore()}
function board(){const e=$('sign'),dt=min(.1,max(0,S.t-signAt)),g=S.sign;signAt=S.t;const ok=g&&S.mode==='ride'&&!S.town&&!S.end;e.hidden=!ok;if(!ok)return;const busy=S.air||S.ramp||S.shot!=='chase'||S.intro>0||S.titleT>0;
 if(!g.t&&busy){e.hidden=true;return}if(g.t&&busy&&g.t<SIGN-.35)g.t=SIGN-.35;g.t+=dt;if(g.t>SIGN){S.sign=null;e.hidden=true;return}
 put('sk',g.kind+(g.alt?' · '+g.alt:''));put('sn',g.name);put('sx',g.next);const top=TV?76:$('left').getBoundingClientRect().bottom-$('phone').getBoundingClientRect().top+8,a=unit(g.t/.3),b=unit((g.t-SIGN+.35)/.35);e.style.top=top+'px';e.style.setProperty('--rope',top+'px');if(still){e.style.opacity=min(a,1-b);return}
 const y=1-(1+2.2*pow(a-1,3)+1.2*pow(a-1,2)),sw=3.2*exp(-g.t*1.7)*sin(g.t*6.5);e.style.transform=`translateX(-50%) translateY(${(-(y+b*b)*(top+150)).toFixed(1)}px) rotate(${sw.toFixed(2)}deg)`}
function hud(h){board();thump();$('ride').hidden=S.mode!=='ride';$('lift').hidden=S.mode!=='camp';$('end').hidden=S.mode!=='end';$('pick').hidden=S.mode!=='pick';
 {const on=S.mode==='ride'&&!S.town&&S.shot==='chase'&&!(S.air&&S.h>7)&&S.intro<=0,p=$('pin');p.hidden=!on||signOn();$('far').style.visibility=on?'hidden':'';if(on){tv.copy(valley.position).add(far.position);tv.y+=62*valley.scale.y;tv.project(cam);p.style.left=max(64,min(W-50-$('alt').offsetWidth-p.offsetWidth/2,(tv.x*.5+.5)*W))+'px';p.style.top=max(H*.35,min(H*.5,(-tv.y*.5+.5)*H))+'px';put('pinn',HOME());put('pinm',comma(max(0,GOAL-S.show))+'m');p.style.fontSize=lerp(14,21,S.near)+'px'}$('alt').style.opacity=signOn()?0:1;{const hh=$('rail').offsetHeight;let last=S.near*hh+4;const B=[...document.querySelectorAll('#ticks b')].map(b=>[b,parseFloat(b.style.top)/100*hh]);B.forEach(([b,y],i)=>{const ok=!(signOn()&&y+$('rail').offsetTop<$('sign').offsetTop+138)&&y>last+20&&(i===B.length-1||hh-y>=20);b.style.opacity=ok?1:0;if(ok)last=y})}put('alt','해발 '+comma(lerp(C.top,C.foot,S.near))+'m')}
 {const on=S.mode==='ride'&&!S.town&&S.shot==='chase'&&!(S.air&&S.h>7)&&S.intro<=0,low=TV?60:$('left').getBoundingClientRect().bottom-$('phone').getBoundingClientRect().top;const pn=$('pin'),used=pn.hidden?[]:[0,14,28].map(k=>[parseFloat(pn.style.left),parseFloat(pn.style.top)-k,pn.offsetWidth/2]);TAGS.forEach((e,i)=>{const g=LD.tag[i];e.hidden=!on||!g||signOn();if(e.hidden)return;if(e.textContent!==g[0])e.textContent=g[0];if(g[4])tv.set(g[1],g[2],g[3]).multiplyScalar(valley.scale.y).add(valley.position).add(far.position);else tv.set(sin(g[1]*deg)*g[2],-250+g[3],-cos(g[1]*deg)*g[2]).multiplyScalar(.42).add(peaks.position).add(far.position);tv.project(cam);let x=(tv.x*.5+.5)*W,y=(-tv.y*.5+.5)*H;const w=e.offsetWidth/2;if(g[4])y-=4;else{y=max(H*.115,104,y-6);if(abs(x-W/2)<62+w&&y<low+4)y=low+e.offsetHeight+3}e.hidden=x<-10||x>W+10;x=max(w+8,min(W-w-8,x));if(used.some(o=>abs(o[0]-x)<o[2]+w+4&&abs(o[1]-y)<20))e.hidden=true;else used.push([x,y,w]);e.style.left=x+'px';e.style.top=y+'px'})}
 const b=$('say');b.hidden=!(S.sayT>0&&S.mode==='ride'&&!(S.air&&S.titleT>0));if(!b.hidden){tv.set(h.x,h.y+2.25,h.z).project(cam);b.style.left=max(70,min(W-70,(tv.x*.5+.5)*W+(S.shot==='chase'?46:0)))+'px';b.style.top=max(H*.27,(-tv.y*.5+.5)*H-18)+'px'}
 if(S.mode==='ride'){put('where',`${C.name} · ${LEVELS[LV].name} · 총 ${S.total}개`);put('slope',`${zone()} · ${S.slope}/${SLOPES}세트`);$('toLift').disabled=S.slope>=SLOPES;put('n',S.total===TOTAL?TOTAL:S.rep);put('left',S.rep<need()?`${need()-S.rep}개 남음`:S.total===TOTAL?'모두 해냈어요!':'세트 완료!');tempo();{const v=Math.round(S.hr),z=ZONE.find(z=>v<z[0]);put('hrn',v);put('hrz',z[1]);$('info').style.setProperty('--z',z[2]);heartHill(zoneAt(v)/100);$('rhr').setAttribute('aria-label',`심박수 ${v}, ${z[1]}`)}put('togo',GOAL-S.show<1?'마을 도착!':comma(GOAL-S.show)+'m');put('tolab',GOAL-S.show<1?'':'마을까지');$('mark').style.top=$('fillr').style.height=S.near*100+'%';document.querySelectorAll('#dots u').forEach((u,i)=>u.style.width=(i+1<S.slope?100:i+1===S.slope?S.rep/need()*100:0)+'%');pz('pause');if(APP)$('rstop').style.visibility=$('pause').style.visibility=$('snd').style.visibility=live.phase==='done'?'hidden':''}
 if(S.mode==='camp'){const b=breath();put('sec',Math.max(0,Math.ceil(S.rest)));put('breath',`${b.in?'들이쉬세요':'내쉬세요'} ${b.n}`);$('ringb').style.transform=`scale(${.55+.45*b.v})`;put('lhr',Math.round(S.hr));{const v=Math.round(S.hr),g=APP?live.calm:S.hr0-20,ok=v<=g;$('rest').style.setProperty('--z',ok?'#5fe08f':ZONE.find(z=>v<z[0])[2]);put('drop',ok?'충분히 쉬었어요':'숨 고르는 중');put('goalt',ok?'출발해도 좋아요':`${v-g} 더 내려가면 돼요`);coolHill(S.hr0>g?(S.hr0-S.hr)/(S.hr0-g):1);put('lhr0','쉬기 시작 '+S.hr0);put('lhr1','목표 '+g)}put('camph',S.lodge?'산장에서 길게 쉬어요':'마시멜로가 익으면 출발');put('tip',S.why?'심박수가 아직 높아서 15초 더 쉬어요.':S.campT<10?`${S.tempo.length?`이번 세트는 1개에 ${(S.tempo.reduce((x,y)=>x+y,0)/S.tempo.length).toFixed(1)}초`:`${comma(S.total*METER)}m 내려왔어요`}. ${HOME()}까지 ${comma(GOAL-S.total*METER)}m`:TIPS[floor(S.campT/10)%3]);pz('lpause')}
 if(APP&&!live.hr){for(const i of['hrn','lhr'])put(i,'–');put('hrz','재는 중');put('drop','심박수를 재는 중');put('goalt','');put('lhr0','');put('lhr1','')}
 if(S.mode==='end'){put('endh',S.stop?'오늘은 여기까지':HOME()+' 도착!');{const w=S.tcnt?` · 1개 평균 ${(S.tsum/S.tcnt).toFixed(1)}초`:'';put('sum',S.stop?`${C.name} ${comma(S.total*METER)}m · 스쿼트 ${S.total}개${w}`:`${C.name} ${comma(GOAL)}m · 스쿼트 ${TOTAL}개${w}`)}}}
const tune=makeTune(R,DOTS,v=>{sharp=v;fit()},()=>{R.render(scene,cam)},TV?TV.hz||60:60,TV&&((v,n)=>post(v?{pace:`ski ${v} ${n}`}:{stuck:n===30})));
// 티비: 고른 산을 뒤에서 그려 보며 선명도를 정한다
let ready=false;function trial(){draw(1e-6);tune.pick()}
let before=0;function frame(n){const dt=min(.05,(n-before)/1000||0);before=n;if(!window.hold){tune.frame(n,S.mode!=='pick'&&!S.paused);if(stale)fit();step(dt);if(APP&&live.hr)S.hr=live.hr;draw(dt);if(APP)appFrame()}if(wind){const v=opt.wind*(hear?.075:S.paused||S.mode!=='ride'?0:.015+unit((S.v-9)/18)*.1+(S.air?.03:0));wind.gain.setTargetAtTime(v,ac.currentTime,.15);wind.f.frequency.setTargetAtTime(500+(hear?16:S.v)*45,ac.currentTime,.2)}requestAnimationFrame(frame)}
$('go').onclick=()=>{audio();S.paused=false;squat()};$('auto').onclick=()=>{audio();S.auto=!S.auto;S.autoT=2;$('auto').setAttribute('aria-pressed',S.auto)};
document.querySelectorAll('[data-go]').forEach(b=>b.onclick=()=>go(b.dataset.go));$('routes').onclick=e=>{const b=e.target.closest('[data-r]');if(b)pick(+b.dataset.r)};
$('toLift').onclick=()=>{audio();if(!S.air&&!S.ramp&&!S.end)toCamp()};$('skip').onclick=()=>{audio();APP?post({skip:true}):fromCamp()};$('pause').onclick=$('lpause').onclick=()=>{S.paused=!S.paused;post({pause:S.paused})};
$('more').onclick=()=>APP?post({more:15}):more(false);document.querySelectorAll('[data-hill]').forEach(b=>b.onclick=home);
// 산 고르기
const SHAPE=[
 ['#e9edf2','#b5bdc9','M0 100C3 74 8 52 17 50C24 49 27 56 31 58C35 28 42 2 51 0C60 1 66 26 70 52C73 34 78 22 84 23C93 26 97 66 100 100Z','M51 0C60 1 66 26 70 52C73 34 78 22 84 23C93 26 97 66 100 100H58C62 70 60 30 51 0Z','#4d6b52'],
 ['#eee6db','#a3907e','M0 100 5 46 10 40 14 52 19 18 24 14 28 38 33 24 38 4 43 0 48 28 53 14 58 8 63 34 69 12 74 10 79 38 85 26 90 30 95 58 100 100Z','M43 0 48 28 46 100H36L41 40ZM58 8 63 34 62 100H54ZM74 10 79 38 78 100H70ZM24 14 28 38 27 100H20ZM90 30 95 58 100 100H88Z','#2f5a46'],
 ['#f1f5fb','#aab6cc','M0 100V74C12 58 24 38 37 27L40 7 46 0 51 6 58 1 63 9 66 27C78 38 90 58 100 74V100Z','M58 1 63 9 66 27C78 38 90 58 100 74V100H62C64 74 60 40 58 1Z',''],
 ['#ece5da','#a4937f','M0 100 6 38 13 12 19 24 27 6 33 30 41 42 50 38 58 44 66 26 74 0 80 20 88 8 95 36 100 100Z','M74 0 80 20 88 8 95 36 100 100H72L68 60ZM27 6 33 30 41 42 40 100H30L31 50Z','lake'],
 ['#e8f1fa','#5d7088','M0 100 10 66 20 46 27 50 50 0 62 24 70 20 80 48 88 56 100 100Z','M50 0 62 24 70 20 80 48 88 56 100 100H54L48 60 54 34Z','#7fa3bd']];
$('range').innerHTML=COURSES.map((c,i)=>{const h=17+c.n*.4,[a,b,p,q,t]=SHAPE[i];return `<button data-c="${i}" aria-label="${c.name} 스쿼트 ${c.n}개, 난이도 ${c.grade}"><svg viewBox="0 0 100 100" preserveAspectRatio="none" style="height:${h}%" aria-hidden="true"><path d="${p}" fill="${a}"/><path d="${q}" fill="${b}"/>${t==='lake'?'<path d="M-10 100C10 78 88 78 110 100Z" fill="#2f78b5"/>':t?`<path d="M0 100 8 86 14 100 22 82 30 100 40 87 48 100 58 84 66 100 76 86 84 100 92 85 100 100Z" fill="${t}"/>`:'<g fill="#fff"><ellipse cx="26" cy="60" rx="30" ry="5"/><ellipse cx="74" cy="72" rx="32" ry="6"/><ellipse cx="44" cy="90" rx="50" ry="9"/></g>'}</svg><em>${c.grade}</em></button>`}).join('');
// 테마 버튼 그림: 하늘, 해나 달, 겹친 산, 나무
const SKY=[['#1f6fd0','#d3ecfd','#86a9cf','#f7fbff','#c3d7ee','#2f6b57'],['#4a3b8c','#ffb27d','#8a5f9b','#ffd9cf','#c98fb4','#4b3465'],['#070f38','#39639a','#25386f','#a9bdf0','#5d74b8','#101c47'],['#7f97ba','#e3eaf3','#a6b7cf','#ffffff','#ccd8e6','#5f7d86']];
const fir4=(x,y,k,c)=>`<path d="M${x} ${y-13*k}l${4.5*k} ${7*k}h-${2*k}l${3.5*k} ${6*k}h-${12*k}l${3.5*k}-${6*k}h-${2*k}Z" fill="${c}"/>`;
const card4=(i,id)=>{const[a,b,far,sn,sh,tr]=SKY[i],dots=(n,o,rr)=>[...Array(n)].map((_,k)=>`<circle cx="${(hash(k+3)*100).toFixed(1)}" cy="${(hash(k+40)*o).toFixed(1)}" r="${(rr*(.6+hash(k+9)*.7)).toFixed(2)}" fill="#fff"/>`).join('');
 const orb=['<circle cx="76" cy="15" r="11" fill="#fff3b8" opacity=".45"/><circle cx="76" cy="15" r="6.500" fill="#fff6cf"/>','<circle cx="66" cy="31" r="15" fill="#ffe0a0" opacity=".4"/><circle cx="66" cy="31" r="9" fill="#ffe9b0"/>','<path d="M78 7a8 8 0 1 0 7 12a7 7 0 0 1-7-12Z" fill="#fff2c4"/>',''][i];
 return `<svg viewBox="0 0 100 60" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs><linearGradient id="${id}" x2="0" y2="1"><stop stop-color="${a}"/><stop offset=".75" stop-color="${b}"/></linearGradient></defs><rect width="100" height="60" fill="url(#${id})"/>${i===2?dots(16,26,.9):''}${orb}<path d="M0 41 14 29 24 36 40 22 55 36 70 27 86 37 100 30V60H0Z" fill="${far}"/><path d="M4 50 32 16 60 50Z" fill="${sn}"/><path d="M32 16 60 50H36L39 38 33 32Z" fill="${sh}"/><path d="M0 47C24 41 46 51 66 46S92 43 100 45V60H0Z" fill="${sn}"/>${fir4(76,51,1.1,tr)}${fir4(89,54,1.4,tr)}${fir4(10,54,1.100,tr)}${i===3?dots(26,58,1.5):''}</svg>`};
$('themes').innerHTML=THEMES.map((n,i)=>`<button data-t="${i}">${card4(i,'sa'+i)}<span>${n}</span></button>`).join('');
function theme(i){THEME=i;document.querySelectorAll('[data-t]').forEach(b=>b.setAttribute('aria-pressed',+b.dataset.t===i));document.querySelector('.sky').className='sky th'+i}
$('routes').innerHTML=THEMES.map((n,i)=>`<button data-r="${i}" aria-pressed="${i===0}">${card4(i,'sb'+i)}<span>${n}</span></button>`).join('');$('themes').onclick=e=>{const b=e.target.closest('[data-t]');if(b)theme(+b.dataset.t)};
$('names').innerHTML=COURSES.map(c=>`<span>${c.name}<br>${c.n}개</span>`).join('');
$('levels').innerHTML=LEVELS.map((l,i)=>`<button data-l="${i}">${l.name}</button>`).join('');$('people').innerHTML=KINDS.map((k,i)=>`<button data-p="${i}">${k.name}</button>`).join('');
function show(c,l){setup(c,l);document.querySelectorAll('[data-c]').forEach(b=>b.setAttribute('aria-pressed',+b.dataset.c===c));document.querySelectorAll('#names span').forEach((e,i)=>e.className=i===c?'on':'');document.querySelectorAll('[data-l]').forEach(b=>b.setAttribute('aria-pressed',+b.dataset.l===l));
 const a=rests(),sum=a.reduce((x,y)=>x+y,0),usual=[...new Set(a.filter((_,i)=>!lodge(i+1)))];put('cname',C.name);put('csay',`${comma(C.top)}m · ${C.say}`);put('plan',`${SIZE}개씩 ${SLOPES}세트${TOTAL%SIZE?` (마지막 ${TOTAL%SIZE}개)`:''}`);put('mins',`약 ${Math.round((TOTAL*PACE+sum)/60)}분`);
 $('bar').innerHTML=[...Array(SLOPES)].map((_,i)=>`<i style="flex:${min(SIZE,TOTAL-i*SIZE)*PACE}"></i>`+(i<SLOPES-1?`<i class="${lodge(i+1)?'lo':'re'}" style="flex:${a[i]}"></i>`:'')).join('');
 put('resttext',`쉬기 ${usual[0]}초${usual[1]?`, 후반에는 ${usual[1]}초`:''}`);const k=a.findIndex((_,i)=>lodge(i+1));$('lodgetext').hidden=k<0;put('lodgetext',`${k+1}세트 뒤 산장에서 2분`)}
function home(){reset();S.mode='pick';S.sayT=0;S.auto=false;show(COURSES.indexOf(C),LV)}
$('pick').addEventListener('click',audio);$('range').onclick=e=>{const b=e.target.closest('[data-c]');if(b)show(+b.dataset.c,LV)};$('levels').onclick=e=>{const b=e.target.closest('[data-l]');if(b)show(COURSES.indexOf(C),+b.dataset.l)};$('people').onclick=e=>{const b=e.target.closest('[data-p]');if(b)choose(+b.dataset.p)};
function start(){audio();reset();marks.length=0;S.snap=true;shot('chase');say(hero.k.hi,2.2);monument(S.d+44,LD.peak,comma(C.top)+'m');hang('출발',0)}$('start').onclick=()=>{if(!APP)return start();save();post({start:{course:COURSES.indexOf(C),level:LV,name:C.name,goals:[...Array(SLOPES)].map((_,i)=>min(SIZE,TOTAL-i*SIZE)),rests:rests()}})};
// 소리 설정, 운동 중지
function sheet(id){audio();S.held=S.paused;S.paused=true;if(!S.held&&S.mode!=='pick')post({pause:true});$(id).hidden=false;marksOpt()}
function shut(id){hear=false;$(id).hidden=true;S.paused=S.held;save();if(!S.held&&S.mode!=='pick')post({pause:false})}
function marksOpt(){document.querySelectorAll('[data-o]').forEach(b=>{const[k,v]=b.dataset.o.split(':');b.setAttribute('aria-pressed',String(opt[k])===v)});$('novoice').hidden=!!APP||!!korean()||!['call','num'].includes(opt.rep)}
// 소리 크기: 막대 50이 원래 크기, 100은 약 세 배, 0은 끔. 막대를 움직이는 동안은 멈춰 있어도 들려준다
let hear=false;function volume(v){opt.vol=max(0,min(100,v));opt.wind=pow(opt.vol/50,1.5);const e=$('vol');e.value=opt.vol;e.style.setProperty('--v',opt.vol+'%');e.setAttribute('aria-valuetext',opt.vol?opt.vol+'퍼센트':'끔');$('volt').textContent=opt.vol?opt.vol+'%':'끔'}
$('vol').oninput=()=>{audio();hear=true;volume(+$('vol').value)};
volume(50);
$('snd').onclick=$('sndp').onclick=()=>APP?post({hear:true}):sheet('sound');$('sclose').onclick=()=>shut('sound');
$('sound').onclick=e=>{const b=e.target.closest('[data-o]');if(!b)return;audio();const[k,v]=b.dataset.o.split(':');opt[k]=k==='rep'?v:+v;marksOpt();if(k==='rep')snd.rep(3)};
$('stop').onclick=$('rstop').onclick=()=>{$('sofar').textContent=`지금까지 스쿼트 ${S.total}개, ${comma(S.total*METER)}m 내려왔어요.`;sheet('ask')};$('keep').onclick=()=>{S.held=false;shut('ask')};
$('quit').onclick=()=>{if(APP){$('ask').hidden=true;return post({stop:true})}$('ask').hidden=true;S.paused=false;S.stop=true;S.auto=false;S.mode='end';snd.bell()};
$('again').onclick=start;
/* ---------- 티비와 리모컨 ---------- */
// 티비에 띄우면 단추가 아이폰에 있다. 고른 것을 아이폰에 알리고, 아이폰에서 누른 것을 받는다.
function remote(r){const c=()=>COURSES.indexOf(C);if(r.course>=0)show(r.course,LV);if(r.level>=0)show(c(),r.level);if(r.hero>=0)choose(r.hero);if(r.theme>=0)theme(r.theme);if(r.next>=0)pick(r.next);
 if(r.rep){opt.rep=r.rep;snd.rep(1)}if(r.vol>=0){volume(r.vol);hear=true;clearTimeout(remote.t);remote.t=setTimeout(()=>hear=false,1200)}if(S.mode==='pick'||r.rep||r.vol>=0)save();if(r.start)$('start').onclick()}
if(APP&&TV){document.querySelector('.hint').hidden=false;$('lift').classList.add('rest');let told='';setInterval(()=>{const menu={course:COURSES.indexOf(C),level:LV,hero:heroes.indexOf(hero),theme:THEME,next:S.next||0,vol:opt.vol,rep:opt.rep,grades:COURSES.map(c=>c.grade),levels:LEVELS.map(l=>l.name),people:KINDS.map(k=>k.name),themes:THEMES,plan:$('plan').textContent,time:$('mins').textContent},t=JSON.stringify(menu);if(t!==told){told=t;post({menu})}},150)}
/* ---------- 앱과 잇기 ---------- */
function save(){post({prefs:{vol:opt.vol,rep:opt.rep,theme:THEME,hero:heroes.indexOf(hero),course:COURSES.indexOf(C),level:LV}})}
function prefs(p){if(['mel','call','num','off'].includes(p.rep))opt.rep=p.rep;volume(p.vol>=0?p.vol:p.wind===0?0:50);if(THEMES[p.theme])theme(p.theme);if(heroes[p.hero])choose(p.hero);if(p.zones)ZONE.forEach((z,i)=>{if(i<3)z[0]=p.zones[i+1]});if(COURSES[p.course]&&LEVELS[p.level])show(p.course,p.level)}
// 개수를 앱에 맞춘다. 연결이 끊겼다 돌아와 여러 개가 늘면 마지막 하나만 움직인다.
function count(n){n=max(0,min(need(),n));if(S.mode!=='ride')return;if(S.rep>n){S.total-=S.rep-n;S.rep=n;S.stop0=stopNow();return}
 if(n-S.rep>1){S.total+=n-1-S.rep;S.rep=n-1;S.stop0=stopNow();S.lastRep=-99}if(S.rep<n){const p=S.paused;S.paused=false;squat();S.paused=p}}
function leap(set){if(S.mode!=='camp')toCamp();S.slope=set-1;fromCamp()}
function sync(m){live=m;const busy=m.phase==='connect'||m.phase==='ready';$('wait').hidden=!busy;$('lost').hidden=!m.lost||busy;$('tvhold').hidden=!m.paused||busy||m.phase==='done';
 if(m.phase==='none'){if(S.mode!=='pick')home();return}
 if(busy){put('wn',m.phase==='ready'?String(max(1,Math.ceil(m.left))):'');put('wt',m.phase==='ready'?'곧 출발해요':'워치를 여는 중이에요\n워치를 차고 잠금을 풀어 주세요');if(TV&&S.mode==='pick'&&!ready){ready=true;setTimeout(()=>{if(S.mode==='pick'){show(m.course,m.level);trial()}},60)}return}
 if(S.mode==='pick'||S.mode==='end'){if(m.phase==='done'&&S.mode==='end')return;if(m.phase==='done')return post({over:true});setup(m.course,m.level);start();if(TV&&!ready)trial();ready=false;$('ask').hidden=$('sound').hidden=true}
 const open=!$('ask').hidden||!$('sound').hidden;
 if(m.phase==='ride'){if(m.set!==S.slope||S.mode==='camp')leap(m.set);count(m.rep)}
 else{if(m.set>S.slope)leap(m.set);if(m.phase==='rest'||m.complete)count(need())}
 if(S.mode==='camp'&&m.phase==='rest'){S.rest=m.left;S.restAll=max(S.restAll,m.left);S.why=m.why;if(!S.hr0&&m.hr0)S.hr0=m.hr0}
 if(!open)S.paused=m.paused}
// 소리는 앱이 낸다. 무음 스위치와 상관없이 들리고, 듣던 음악도 끊기지 않는다. 여기서는 소리를 미리 만들어 건네준다.
let level=0,levelAt=0;
// 앱의 소리 크기는 1까지라, 막대 100에 맞춰 크게 만들어 두고 줄여서 낸다
const LOUD=pow(2,1.5);
function appFrame(){const v=opt.wind*(hear?.52:S.paused||S.mode!=='ride'?0:(.015+unit((S.v-9)/18)*.1+(S.air?.03:0))/.145)/LOUD,t=performance.now();if(t-levelAt>120&&(abs(v-level)>.02||!v&&level)){level=v;levelAt=t;post({wind:v})}}
if(APP){
 const made=new Set(),raw={...snd},LONG={dash:1.7,gate:.6,jump:1.2,land:.8,legend:2.8,boom:.9,bell:1.3,rumble:3.7};
 async function bake(key,seconds,play){if(made.has(key))return;made.add(key);const o=new OfflineAudioContext(1,Math.ceil(44100*seconds),44100),keep=opt.rep;boot(o);opt.rep='mel';play(o);opt.rep=keep;ac=wind=null;
  const d=(await o.startRendering()).getChannelData(0),b=new Uint8Array(d.length*2),w=new DataView(b.buffer);d.forEach((x,i)=>w.setInt16(i*2,max(-1,min(1,x))*32767,true));let s='';for(let i=0;i<b.length;i+=8192)s+=String.fromCharCode(...b.subarray(i,i+8192));post({sound:key,data:btoa(s)})}
 const name=k=>COURSES.indexOf(C)+k,bakes=async()=>{const now=C;for(let i=1;i<=10&&C===now;i++)await bake(name('rep'+i),.75,()=>raw.rep(i));for(const k in LONG)if(C===now)await bake(name(k),LONG[k],()=>raw[k]())};
 for(const k in LONG)snd[k]=()=>post({play:name(k)});
 snd.rep=(n=S.rep,left=99)=>{if(opt.rep==='off')return;const told=opt.rep!=='mel';/* 남은 세 개는 앱이 센다 */if(told&&!(left>0&&left<4))speak(opt.rep==='num'?NUM(n):left===0?'해냈다!':left===3?'세 개 남았다!':left===1?'마지막 하나!':n%10===0?'좋았어!':CALL[n%5]);post({play:name('rep'+((max(1,n)-1)%10+1)),volume:told?.4:1})};
 const pickHill=show;show=function(c,l){pickHill(c,l);clearTimeout(bakes.t);bakes.t=setTimeout(bakes,350)};
 bake('wind',4,()=>{wind.gain.value=.145*LOUD});
 $('close').onclick=()=>{save();post({close:true})};$('wcancel').onclick=()=>post({cancel:true});
}
setup(1,1);fit();theme(0);home();S.snap=true;choose(0);$('load').hidden=true;requestAnimationFrame(frame);
window.ski={tune,trial,remote,get hear(){return hear},sync,prefs,opt,boot,snd,theme,MOOD,get wind(){return wind},get bus(){return bus},SHOT,show,home,start,rests,more,get S(){return S},step,draw,go,squat,toCamp,fromCamp,pick,choose,fit,reset,R,adv(t){for(let i=0;i<t*60;i++)step(1/60);for(let i=0;i<50;i++)draw(1/60)},play(t){for(let i=0;i<t*60;i++){step(1/60);draw(1/60)}}};
}
window.webkit?.messageHandlers?.ski?.postMessage({ready:true});
