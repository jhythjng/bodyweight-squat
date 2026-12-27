"use strict";
{
// 앱 안에서는 개수와 휴식, 심박수를 앱(Phone/WebGame.swift)이 정한다. 브라우저로 열면 혼자 돌아가는 연습판이다.
const APP=window.webkit&&webkit.messageHandlers&&webkit.messageHandlers.tour,post=m=>APP&&APP.postMessage(m);let live={phase:'none'};if(APP)document.body.classList.add('app');
/* 컬아놀드 코스. 하늘 주먹(Phone/Sky)의 다섯 풍경을 웜업부터 마무리까지 한 번에 이어 난다. 풍경과 사람, 소리는 Phone/Sky의 파일을 같이 쓴다 */
const cv=$('c');let R;try{R=new T.WebGLRenderer({canvas:cv,antialias:false,powerPreference:'high-performance'})}catch(e){$('nogl').hidden=false;throw e}
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;
const scene=new T.Scene(),cam=new T.PerspectiveCamera(62,.5,.4,4200),fx=makeFX(R,scene,cam),W=makeWorld(scene),crew=PEOPLE.map(k=>new Flyer(k,scene)),flock=new Flock(30,scene);let me=crew[0],w=390,h=800;
// 티비(TV)에는 1280x720으로 그리고 티비의 픽셀에 맞춘다. 버거우면 장면만 작게 그려 또렷하게 늘린다(fx.js)
const TV=window.TV,TVDOT=TV?max(1,min(3,TV.px/1280)):0,DOTS=TV?[2.6,2.2,1.85,1.5,1.25,1].filter(d=>d<=TVDOT+.01):[2.5,2.1,1.8,1.5];let sharp=DOTS[0],stale=false;
function fit(){stale=false;if(TV){w=1280;h=720}else{const r=$('phone').getBoundingClientRect();w=r.width||390;h=r.height||800}R.setPixelRatio(TV?TVDOT:min(sharp,devicePixelRatio||1));R.setSize(w,h,false);cam.aspect=w/h;fx.size()}addEventListener('resize',()=>stale=true);
class Dust{constructor(n,size,color,o=.9,add){this.n=n;this.k=0;this.a=[...Array(n)].map(()=>({l:0}));this.g=new T.BufferGeometry();this.g.setAttribute('position',new T.BufferAttribute(new Float32Array(n*3).fill(-9e4),3));this.p=new T.Points(this.g,new T.PointsMaterial({map:DOT,size,color,transparent:true,opacity:o,depthWrite:false,blending:add?T.AdditiveBlending:T.NormalBlending}));this.p.frustumCulled=false;scene.add(this.p);if(size===.34){this.g.setAttribute('color',new T.BufferAttribute(new Float32Array(n*3).fill(1),3));this.p.material.vertexColors=true}}
 add(x,y,z,vx,vy,vz,l,gr=9){Object.assign(this.a[this.k=(this.k+1)%this.n],{x,y,z,vx,vy,vz,l,gr})}
 step(dt){const p=this.g.attributes.position,q=this.g.attributes.color;if(q){this.a.forEach((a,i)=>a.c&&q.setXYZ(i,a.c.r,a.c.g,a.c.b));q.needsUpdate=true}this.a.forEach((a,i)=>{if(a.l>0){a.l-=dt;a.vy-=a.gr*dt;a.x+=a.vx*dt;a.y+=a.vy*dt;a.z+=a.vz*dt;if(hypot(a.x-cam.position.x,a.y-cam.position.y,a.z-cam.position.z)<6.5)a.l=0;p.setXYZ(i,a.x,a.l>0?a.y:-9e4,a.z)}});p.needsUpdate=true}}
const spark=new Dust(220,.34,0xffffff,1,1),petal=new Dust(160,.3,0xffdf3a,.95),drift=new Dust(260,.34,0xffffff,.95),dust=new Dust(90,1.1,0xd9cba8,.45),conf=['#ff5a6e','#ffd84d','#4fc3f7','#8be38b','#ffffff'].map(c=>new Dust(120,.8,col(c),1));

/* ---------- 규칙 ---------- */
const MOVE={name:'덤벨',move:'컬 앤 아놀드 프레스',L:6,lo:.32,hi:3.6,end:.55,dive:1.5,hit:2.65,ease:1,start:'말아 올리세요!',cue:['이두컬로 기 모으기','아놀드 프레스 발사!','천천히 내리며 날기'],bad:'끝까지 밀어 주세요',half:'컬만 하고 내리기'};
// 다섯 코스를 한 번에 잇는다. rests는 세트 사이, 코스가 끝나면 BREAK초 쉬고 다음 코스가 저절로 시작된다
const BREAK=30,SET=10,EX=[['제주','웜업',3,[10,30]],['남해','본세트',1,[]],['설악산','본세트',1,[]],['서울','본세트',1,[]],['백두산','마무리',3,[30,30]]].map(([place,role,sets,rests])=>({...MOVE,place,role,sets,rests,n:sets*SET})),HALF=2.5,LAND=2.6,LAST=EX.length-1;
// 몇 번째 세트가 어느 코스의 것인지. 앱과 워치는 아홉 세트를 이어서 센다
const FIRST=EX.map((e,k)=>EX.slice(0,k).reduce((a,e)=>a+e.sets,0)),stageOf=g=>FIRST.findLastIndex(f=>f<=g);
// 세트가 하나인 코스는 한 개에 나는 거리를 조금만 늘리고, 길 중간에서 떠나 정상에 닿는다
for(const e of EX){e.gap=LEN/max(16,e.n);e.off=LEN-e.gap*e.n}
for(const e of EX){const v=e.lo?t=>t<e.dive?lerp(e.end,e.lo,ease(t/e.dive)):t<e.hit?lerp(e.lo,e.hi,ease((t-e.dive)/(e.hit-e.dive)*1.5)):e.end+(e.hi-e.end)*pow(1-(t-e.hit)/(e.L-e.hit),2.2):t=>t<e.dive?lerp(1,.72,ease(t/e.dive)):t<e.hit?lerp(.72,1.9,ease((t-e.dive)/(e.hit-e.dive)*1.3)):1+.9*pow(1-(t-e.hit)/(e.L-e.hit),2);const n=310,A=[0];for(let i=1;i<=n;i++)A.push(A[i-1]+v((i-.5)/n*e.L));e.p=t=>{const x=unit(t/e.L)*n,i=min(n-1,floor(x));return lerp(A[i],A[i+1],x-i)/A[n]};e.pc=e.p(e.hit);e.T=e.hit-e.dive+(e.L>4?1.5:.75);e.up=t=>t<e.dive?0:ease((t-e.dive)/e.T);e.marks=[...Array(e.n)].map((_,k)=>e.off+(k+e.pc)*e.gap)}
const save={ex:1,site:0,hero:0,kg:4,calm:still};if(!APP)try{const o=JSON.parse(localStorage.getItem('curl-arnold-tour')||'{}');Object.assign(opt,o.opt);delete o.opt;Object.assign(save,o)}catch(e){}
// 앱이 저장해 둔 것을 받기 전에는 아무것도 저장하지 않는다
let known=false;const keep=()=>{if(APP)return known&&post({prefs:{vol:50,rep:opt.rep,theme:0,hero:save.hero,course:0,level:1,ex:1,kg:save.kg,calm:!!save.calm}});try{localStorage.setItem('curl-arnold-tour',JSON.stringify({...save,opt}))}catch(e){}};
Object.assign(S,{total:0,part:0,t:0,clock:0,d:2,y:26,v:0,hr:96,mix:0,py:0,pitch:0,roll:0,yaw:0});let E=EX[0];
const put=(i,v)=>{const e=$(i);if(e.textContent!==String(v))e.textContent=v},kgs=v=>String(Math.round(v*10)/10),press=(i,k)=>[...$(i).children].forEach((b,j)=>b.setAttribute('aria-pressed',j===k)),goals=()=>Array(E.sets).fill(SET),ALL=EX.reduce((a,e)=>a+e.n,0),SETS=EX.reduce((a,e)=>a+e.sets,0),done=()=>EX.slice(0,save.site).reduce((a,e)=>a+e.n,0),before_=()=>FIRST[save.site];
const Yr=d=>routeY(W.c,d),padD=k=>E.off+(k?(k+E.pc*.3)*E.gap:2),padY=k=>Yr(padD(k)),mixY=(a,b,u,v)=>lerp(a,b,.78*u+.22*v),spotAt=()=>{const p=max(0,S.d)/LEN;let s='';for(const[a,n]of W.c.spot)if(p>=a)s=n;return s};

let site=-1;function world(){if(site!==save.site){site=save.site;W.build(site);S.envK=''}E=EX[save.site]}

/* ---------- 바람 줄기와 주먹 자취 ---------- */
const streak=[...Array(40)].map(()=>{const m=new T.Mesh(box,new T.MeshBasicMaterial({color:'#ffffff',transparent:true,opacity:0,depthWrite:false,fog:false}));m.frustumCulled=false;scene.add(m);return{m,p:V(0,-999,0)}});
const WHITE=col('#ffffff');
class Trail{constructor(){this.n=26;this.a=[];this.g=new T.BufferGeometry();this.g.setAttribute('position',new T.BufferAttribute(new Float32Array(this.n*6),3));this.g.setAttribute('color',new T.BufferAttribute(new Float32Array(this.n*8),4));const I=[];for(let i=0;i<this.n-1;i++){const k=i*2;I.push(k,k+1,k+2,k+2,k+1,k+3)}this.g.setIndex(I);this.m=new T.Mesh(this.g,new T.MeshBasicMaterial({vertexColors:true,transparent:true,side:T.DoubleSide,depthWrite:false,fog:false}));this.m.frustumCulled=false;scene.add(this.m)}
 step(p,o){this.a.unshift({p:p.clone(),o});this.a.length=min(this.a.length,this.n);const P=this.g.attributes.position,C=this.g.attributes.color;for(let i=0;i<this.n;i++){const q=this.a[min(i,this.a.length-1)],w=.13*(1-i/this.n)+.01,a=q.o*(1-i/this.n)*unit((q.p.distanceTo(cam.position)-3.5)/5);P.setXYZ(i*2,q.p.x+w,q.p.y,q.p.z);P.setXYZ(i*2+1,q.p.x-w,q.p.y,q.p.z);const c=this.c||WHITE;C.setXYZW(i*2,c.r,c.g,c.b,a);C.setXYZW(i*2+1,c.r,c.g,c.b,a)}P.needsUpdate=C.needsUpdate=true}}
const trails=[new Trail(),new Trail()];

/* ---------- 진행 ---------- */
function show(m){S.mode=m;$('pick').hidden=m!=='pick';$('ride').hidden=!['fly','land'].includes(m);$('rest').hidden=m!=='rest';$('end').hidden=m!=='party'}
const fade=on=>$('fade').classList.toggle('on',on);
function reset(total=0){S.total=total;S.part=total/E.n;flock.b.forEach((b,i)=>b.k=i<done()+total?1:0);trails.forEach(t=>t.a=[])}
function home(){save.site=0;S.fresh_=false;S.fin=0;S.moving=false;fade(false);S.paused=false;show('pick');stand();S.hr=96;pick()}
function stand(){world();reset();S.pad=0;W.perch(0,padD(0),padY(0));W.perches[1].visible=false;S.d=padD(0);S.y=padY(0)+1.1;S.pitch=S.roll=S.v=0;S.mix=0;S.snap=true;S.py=S.y;pos.set(pathX(S.d),S.y,-S.d);S.yaw=-Math.atan(slopeX(S.d))}
const SEC=ALL*MOVE.L+EX.reduce((a,e)=>a+e.rests.reduce((x,y)=>x+y,0),0)+BREAK*LAST;
function pick(){press('people',save.hero);put('plan',`모두 ${ALL}개`);put('mins',`${SETS}세트 · 약 ${Math.round(SEC/60)}분`);put('kgt',kgs(save.kg)+'kg');me=crew[save.hero];crew.forEach(c=>{c.root.visible=c===me;c.w.load(save.kg)});put('half',E.half);keep()}
function start(){audio();keep();home();Object.assign(S,{goals:goals(),set:0,time:0,ask:false,hr:98,high:0,quit:false});launch()}
function launch(){S.g=before_()+S.set;S.n=S.want=0;S.t=APP?0:-3.4;S.half=S.hit=false;S.note=0;S.c3=APP?0:4;S.beat=0;S.rate=1;if(APP)title(E.start,1.2);S.paused=false;S.fresh=true;begin();show('fly');put('site',`${E.place} · ${E.role}`);put('setn',`${S.goals.length>1?`${S.set+1}/${S.goals.length}세트`:'1세트'} · 한 손 ${kgs(save.kg)}kg`);$('dots').innerHTML=EX.map(e=>'<span>'+'<i><u></u></i>'.repeat(e.sets)+'</span>').join('')}
function begin(){const k=S.total;S.from=S.d;S.to=E.off+(k+1)*E.gap;S.ya=S.y;S.yb=max(S.y,Yr(S.to));const end=S.total+S.goals[S.set]-S.n;if(end<E.n&&S.pad!==end&&end-k<=4){S.pad=end;S.slot=1-(S.slot||0);W.perch(S.slot,padD(end),padY(end))}}
function title(t,s=1.4){const e=$('title');e.textContent=t;e.classList.add('on');S.titleT=s}
function pop(){const e=$('n');e.classList.remove('pop');void e.offsetWidth;e.classList.add('pop')}
function pass(){S.hit=true;S.n++;S.total++;S.part=S.total/E.n;const g=S.goals[S.set],left=g-S.n;snd.bird();if(!APP){snd.ring(S.total);pop()}spark.p.material.color.copy(me.w.arms[0].ki).multiplyScalar(1.8);for(let i=0;i<34;i++){const a=random()*2*PI,v=random()*7,r=random()*1.3;spark.add(pos.x+cos(a)*r,pos.y+sin(a)*r,pos.z-random()*3,cos(a)*v,sin(a)*v,-S.v*(.4+random()*.6),.4+random()*.5,3)}
 if(APP)return;const all=E.n-S.total;setTimeout(()=>speak(!all?(save.site<LAST?'좋아요!':'해냈어요!'):left===3&&g>4?'세 개 남았어요':left===1?'마지막 하나':!left?'내려앉아요':NUM[S.n]||''),90);if(all===1&&save.site===LAST)title('마지막 하나!',1.6)}
// 앱에서는 진짜 한 개를 기다린다. 기를 다 모으면 떠서 기다리다가, 워치가 세는 순간 뿜으며 솟구친다.
// 늦게 온 소식은 빨리 따라잡고, 지난 빠르기에 맞춰 다음 기를 모은다
const held_=()=>APP&&S.mode==='fly'&&S.want<=S.n&&!S.hit&&S.t>=E.dive-.03;
function live_(dt){const owe=S.want-S.n,t=S.t;if(!S.hit&&t<E.dive)return owe>0?min(dt*7,E.dive+.002-t):max(0,min(dt*S.rate,E.dive-.02-t));if(t<E.hit)return dt*(save.ex?2.2:1.7);return dt*(owe>0?6:S.rate)}
function fly(dt){const k=S.paused?0:APP?live_(dt):dt;S.time+=S.paused?0:dt;if(APP)S.hr=live.hr||0;else S.hr+=((S.paused?106:138+S.set*5)-S.hr)*k*.022;S.note=max(0,S.note-dt);const was=S.t;S.t+=k;
 if(S.t<0){const n=Math.ceil(-S.t);if(n<=3&&n<S.c3){S.c3=n;title(String(n),.8);snd.tick()}S.v=0;S.d=S.from;S.y=S.ya;return}
 if(was<0){title(E.start,.9);snd.go()}
 const D=E.marks[S.hit&&!S.half?S.total-1:S.total],t=S.t,d0=S.d;let y;
 if(S.half){const e=unit(t/HALF);S.d=S.fresh?S.from:lerp(S.from,S.from+(D-S.from)*.4,e);y=S.ya+(S.fresh?0:1.2*sin(PI*unit((e-.4)/.6)));if(t>1.2&&!S.hit){S.hit=true;S.note=3;snd.no();speak(E.bad)}if(t>=HALF){S.t=t-HALF;S.hit=S.half=false;S.y=S.ya;begin();return}}
 else{const p=E.p(t),q=E.p(E.dive);S.d=t<E.hit?(S.fresh?(t<E.dive?S.from:lerp(S.from,D,pow((p-q)/(E.pc-q),1.25))):lerp(S.from,D,p/E.pc)):lerp(D,S.to,(p-E.pc)/(1-E.pc));y=mixY(S.ya,S.yb,E.up(t),unit((S.d-S.from)/(S.to-S.from)));
  if(was<E.dive&&t>=E.dive){snd.soar();if(save.ex){S.kick=1;spark.p.material.color.copy(me.w.ki).multiplyScalar(1.6);for(let i=0;i<46;i++){const a=random()*6.3,v=1+random()*11;spark.add(pos.x+cos(a)*.6,pos.y+.7+sin(a)*.6,pos.z,cos(a)*v,sin(a)*v,2+random()*8,.35+random()*.4,2)}}if(S.fresh){title('솟구쳐요!',.8);for(let i=0;i<30;i++){const a=random()*6.3;dust.add(pos.x+cos(a),S.y-1,pos.z+sin(a),cos(a)*4,.8,sin(a)*4,.9,1)}}}
  if(t>=E.hit&&!S.hit){pass();if(S.total>=E.n)return finish();if(S.n>=S.goals[S.set]){S.lt=0;S.ld=S.d;S.ly=y;show('land');return}}
  if(t>=E.L){S.t=t-E.L;S.hit=false;S.half=S.ask;S.ask=false;$('half').setAttribute('aria-pressed',false);S.fresh=false;S.y=y;begin()}}
 S.y=y;const v=k?max(0,S.d-d0)/k:0;S.v+=(v-S.v)*(1-Math.exp(-dt*8))}
function land(dt){const k=S.paused?0:dt;S.lt+=k;S.time+=k;const u=unit(S.lt/LAND),to=padD(S.total),ty=padY(S.total)+1.1,d0=S.d;S.d=lerp(S.ld,to,1-pow(1-u,1.9));S.y=lerp(S.ly,ty,ease(u*1.15))+9*sin(PI*pow(u,.8));if(u>=1)S.y=ty;S.v+=((k?(S.d-d0)/k:0)-S.v)*(1-Math.exp(-dt*8));if(u>=1&&!S.down){S.down=true;snd.land();for(let i=0;i<30;i++){const a=random()*6.3;dust.add(pathX(S.d),S.y-1,-S.d,cos(a)*2,.6,sin(a)*2,.8,.8)}}if(S.lt>LAND+.7){S.down=false;rest()}}
// 쉬는 시간의 끝 3초가 출발 카운트다운이다. 그래서 정한 쉬는 시간이 그대로 지켜진다
const COUNT=3.4;
function hud(){const nx=S.fresh_?EX[save.site+(S.mode==='finish'?1:0)]:E;put('camph',S.fresh_?`${EX[S.from_].place} ${EX[S.from_].role} 끝!`:`${S.set+1}세트 끝!`);put('nexth',S.fresh_?`다음 코스는 ${nx.place}`:`다음은 ${S.set+2}번째 세트`);put('said',S.left_<=10?'짧게 숨만 고르고 바로 이어서 해요.':S.fresh_?`${nx.role} ${nx.sets>1?`10개씩 ${nx.sets}세트`:'10개'}. 저절로 시작해요.`:'덤벨은 바닥에 내려놓고 어깨를 가볍게 털어 주세요.');
 const at=S.fresh_?S.from_+1:save.site;[...$('trail').children].forEach((b,i)=>{b.className=i<at?'past':i===at?'now':''})}
function rest(quiet){S.left=S.left_=E.rests[S.set];S.restT=0;S.v=0;S.fresh_=false;S.d=padD(S.total);S.y=padY(S.total)+1.1;show('rest');hud();if(!quiet)speak(`${S.left_}초 쉬어요`)}
function again(){if(S.fresh_){arrive();S.fresh_=false;S.set=0;S.goals=goals()}else S.set++;launch()}
// 코스 끝: 정상에서 잠깐 기뻐하고, 구름을 지나 다음 풍경에서 마저 쉰다. 쉬는 시간은 덤벨을 내린 때부터 센다
const LOWER=MOVE.L-MOVE.hit,CLOUD=8;
function finish(){S.fin=0;S.oy=S.y;const b=W.big,z=b.z+48;S.oa=Math.atan2(pathX(S.d)-b.x,-S.d-z);S.or=hypot(pathX(S.d)-b.x,-S.d-z);S.won=S.moving=false;S.fresh_=save.site<LAST;S.from_=save.site;S.left=S.left_=BREAK;S.restT=0;show('finish')}
function between(dt){const was=S.fin-dt;S.left=max(0,S.left-(APP?dt:S.fin>LOWER?min(dt,S.fin-LOWER):0));S.restT+=dt;if(was<LOWER&&S.fin>=LOWER){$('rest').hidden=false;hud();speak(`${EX[S.from_].role} 끝! ${BREAK}초 쉬고 ${EX[S.from_+1].place}${/산$/.test(EX[S.from_+1].place)?'으로':'로'} 가요`)}if(S.fin>CLOUD-.45)fade(true);if(S.fin>=CLOUD)arrive()}
function arrive(){if(S.mode!=='finish')return;S.high+=E.n*E.gap*TAN;save.site++;S.fin=0;S.roll=S.v=0;stand();S.restT=0;show('rest');hud();setTimeout(()=>fade(false),60)}
const high=()=>Math.round(S.high+S.total*E.gap*TAN);
function party(){const n=done()+S.total,all=n>=ALL;fade(false);show('party');put('endh',all?'코스 완주!':'오늘은 여기까지!');put('beat',all?'제주에서 백두산까지, 다섯 풍경을 모두 날았어요':`${ALL}개 가운데 ${n}개를 날았어요`);$('sum').innerHTML=[['컬아놀드',n+'개'],['올라온 높이',high().toLocaleString()+'m'],['걸린 시간',`${floor(S.time/60)}분 ${floor(S.time%60)}초`]].map(([a,b])=>`<div><b>${b}</b><span>${a}</span></div>`).join('')}

/* ---------- 카메라 ---------- */
const C={yaw:0,pitch:0,roll:0,fov:62},eye=V(),aim=V(),e1=V(),a1=V(),up=V(),pos=V(),tmp=V();let turnBy=0,drag=null;
cv.onpointerdown=e=>{drag=[e.clientX,turnBy];cv.setPointerCapture(e.pointerId)};cv.onpointermove=e=>{if(drag)turnBy=max(-2.6,min(2.6,drag[1]-(e.clientX-drag[0])*.009))};cv.onpointerup=cv.onpointercancel=()=>drag=null;
const camp=()=>S.mode==='rest'||S.mode==='party'&&S.total<E.n,fwd=(y,p,o)=>o.set(-sin(y)*cos(p),sin(p),-cos(y)*cos(p));
// 한 개 할 때마다 카메라가 등 뒤를 돌아 반대편으로 넘어간다. 덜 한 동작에서는 그대로 머문다
function side(){if(still)return 1;const fly=S.mode==='fly',r=S.total-(fly&&S.hit&&!S.half?1:0),s=r%2?-1:1,t0=save.ex?1.2:0;return fly&&!S.half?s*cos(PI*unit((S.t-t0)/(E.L-t0))):s}
// 한 개를 하고 다음 개를 밀어 올릴 때까지 떠 있는 정도(0~1). 떠 있는 동안 멀어지고, 밀어 올릴 때 다가온다
function hover(){if(S.mode!=='fly'||S.t<0||S.fresh&&!S.hit)return 0;if(S.half)return 1;const t=S.t,a=E.hit,b=a+(save.ex?1.35:1);return t<E.hit?1-ease(unit((t-E.dive*.45)/(E.dive*.55+.35))):ease(unit((t-a)/(b-a)))}
function camera(dt){if(S.mode==='party'&&camp())S.restT+=dt;const m=S.mode,calm=save.calm,k=n=>S.snap?1:1-Math.exp(-dt*n),spd=unit((S.v/(E.gap/E.L)-1)/.9);if(!drag)turnBy*=Math.exp(-dt*.9);let fov=62,roll=0,q=6;
 // 멈춘 장면: 조금 높이, 멀리서 사람을 아래에 두고 가운데는 풍경에 내준다. d 거리, h 높이, down 내려다보는 정도
 const wide=(a,d,h,down)=>{e1.set(pos.x+sin(a)*d,pos.y+h,pos.z+cos(a)*d);a1.set(e1.x-sin(a)*36,e1.y-36*down,e1.z-cos(a)*36)};
 if(m==='pick'){const a=(still?0:.4*sin(S.clock*.22))+.12+turnBy;fov=60;q=9;wide(a,9,2.9,.56)}
 else if(camp()){const a=S.yaw+side()*(.5+sin(S.restT*.12)*(still?0:.4))+turnBy;fov=62;q=2.5;wide(a,9.4,3.2,m==='rest'?.185:.25)}
 else if(m==='finish'||m==='party'){const b=W.big,u=ease((S.fin-.4)/2.4),c=W.c.id==='seoul',p=m==='party'?1:0;e1.set(b.x+.6,b.h+33+(c?.6:2.6),b.z+48+(c?14:11.5));e1.z+=10*(1-u);a1.set(b.x+1,b.h+33+(c?lerp(11,1,p):lerp(-17,-33,p)),b.z);fov=c?70:66;const f=ease((S.fin-1.2)/2.4),dx=(pos.x-b.x)*(1-f*(c?.75:1));e1.x+=dx;a1.x+=dx;if(f<1){tmp.set(pos.x+1.5*(1-f),pos.y+2.8,pos.z+11);e1.lerpVectors(tmp,e1,f);tmp.set(pos.x,pos.y+1.5,pos.z-15);a1.lerpVectors(tmp,a1,f)}q=p?4:9}
 else{C.yaw+=(S.yaw-C.yaw)*k(4);C.pitch+=(S.pitch*(calm?.25:.5)-C.pitch)*k(3);
  // 풍경이 주인공이다. 비스듬한 옆 뒤에서 지평선과 앞길을 넓게 보여 주고, 기울어 솟는 옆모습이 보이게 한다
  const onpad=m==='fly'&&(S.t<0||S.fresh&&S.t<E.dive),hv=onpad?0:S.paused?1:hover(),ot=m==='fly'&&!onpad?max(.46,hv):hv;
  // 밀어 올릴 때는 조금만 다가가고 등 뒤에 가깝게, 떠 있을 때는 옆으로 비켜선다
  const sw=m==='fly'&&!onpad?lerp(.1,.2,hv):.3;C.sw=S.snap?sw:(C.sw??sw)+(sw-(C.sw??sw))*(1-Math.exp(-dt*3.5));
  const sd=side()*C.sw/.55,a=(calm?.4:.55)*sd+turnBy,ct=m==='fly'&&!onpad?0:1;C.ct=S.snap?ct:(C.ct??ct)+(ct-(C.ct??ct))*(1-Math.exp(-dt*2));const la=a-.12*sd*C.ct;
  // 공중에 멈추면 천천히 멀어지며 풍경을 넓게 보여 준다
  C.out=S.snap?ot:(C.out??ot)+(ot-(C.out??ot))*(1-Math.exp(-dt*(S.paused?1.3:5)));const dist=8.4+(-1.8*unit(C.out/.46)+.4*unit((C.out-.46)/.54)-(calm?0:1.1*spd*unit(C.out/.46)*(1-hv))),cp=lerp(C.pitch,.475,C.out);fwd(C.yaw,0,up);tmp.set(-up.z,0,up.x);
  e1.copy(pos).addScaledVector(up,-cos(a)*dist).addScaledVector(tmp,sin(a)*dist);e1.y+=-.6-3*sin(cp);a1.copy(pos).copy(e1).addScaledVector(up,34*cos(la)).addScaledVector(tmp,-34*sin(la));a1.y=pos.y;a1.y+=17*sin(cp)-3.4;
  // 솟을 때 카메라가 조금 늦게 따라와 사람이 화면 위로 떠오른다
  C.y=S.snap||C.y===undefined||abs(C.y-pos.y)>9?pos.y:C.y+(pos.y-C.y)*(1-Math.exp(-dt*(calm?9:3.6)));C.y=max(C.y,pos.y-.75);const lag=pos.y-C.y;
  // 섬에서 떠날 때까지는 섬 위에 머문다
  const hi=m==='fly'&&S.fresh&&S.d<S.from+15?1:0;C.hi=S.snap?hi:(C.hi??hi)+(hi-(C.hi??hi))*(1-Math.exp(-dt*(hi?5:1.8)));e1.y+=3.2*C.hi*(1-C.out);a1.y+=.6*C.hi*(1-C.out);const lw=onpad&&(S.t<0||S.paused)?.34:.67*hv;C.low=S.snap?lw:(C.low??lw)+(lw-(C.low??lw))*(1-Math.exp(-dt*(S.paused||S.fresh?1.4:5)));e1.y+=1.5*C.low+.7*C.out;{const u=unit(C.out/.46);e1.y-=1.1*u;a1.y+=4.4*u-2*u*(1-unit((C.out-.46)/.54))}a1.y+=9*C.low;
  e1.y-=lag;a1.y-=lag*.55;fov=calm?68:lerp(68,76,spd);roll=calm?0:-S.roll*.38;q=99;
  if(m==='land'){q=6;const u=ease(S.lt/.7),y=padY(S.total)+4.6;if(e1.y<y){const h=(y-e1.y)*u*(1-C.out);e1.y+=h;a1.y-=h*2.1}}}
 const f=k(q);if(q>=99){eye.copy(e1);aim.copy(a1)}else{eye.lerp(e1,f);aim.lerp(a1,f)}C.fov+=(fov-C.fov)*k(4);C.roll+=(roll-C.roll)*k(4);S.snap=false;eye.y=max(eye.y,W.H(eye.x,eye.z)+1.6);
 S.kick=max(0,(S.kick||0)-dt*2.4);if(S.kick&&!calm&&!still){const q=S.kick*S.kick*.09;eye.x+=q*sin(S.clock*71);eye.y+=q*sin(S.clock*93)}
 cam.position.copy(eye);tmp.copy(aim);let sway=0;
 // 둥둥 떠서 찍는 느낌. 길이가 다른 느린 물결을 겹쳐 되풀이되지 않게 하고, 멈춰 있을수록 크게 흔들린다.
 if(!still){const t=S.clock,go=m==='fly'&&S.t>=0&&!S.paused||m==='land'&&!S.paused?.6:1;C.fl=C.fl===undefined?go:C.fl+(go-C.fl)*(1-Math.exp(-dt*1.2));
  const w=C.fl*(calm?.35:.75)*((m==='finish'||m==='party')&&!camp()?2.6:1),x=w*(.3*sin(t*.83)+.17*sin(t*1.37+1.1)),y=w*(.27*sin(t*1.09+.6)+.12*sin(t*1.91+2.3)),z=w*.28*sin(t*.61+2);
  e1.copy(aim).sub(eye).setY(0).normalize();cam.position.x+=-e1.z*x+e1.x*z;cam.position.z+=e1.x*x+e1.z*z;cam.position.y+=y;
  tmp.x+=-e1.z*x*.45;tmp.z+=e1.x*x*.45;tmp.y+=y*.35;sway=w*(.011*sin(t*.71+.4)+.005*sin(t*1.53))/(w>1.5?2.6:1)}
 cam.up.set(0,1,0);cam.lookAt(tmp);cam.rotateZ(C.roll+sway);cam.fov=C.fov;
 // 티비에서는 왼쪽에 글이 있으니 멈춘 장면의 사람을 오른쪽에 둔다
 if(TV){const x=S.mode==='pick'?.24:S.mode==='rest'||S.mode==='finish'&&S.fresh_?.18:0;C.side=S.mode==='pick'?x:(C.side??x)+(x-(C.side??x))*k(3);cam.setViewOffset(w,h,-C.side*w,0,w,h)}cam.updateProjectionMatrix()}

/* ---------- 매 장면 ---------- */
/* ---------- 기 ---------- */
// 주먹을 감싸는 물방울 모양 빛. 힘이 풀리면 뒤로 길게 늘어난다
const kiG=new T.LatheGeometry(new T.SplineCurve([[.001,-1],[.55,-.84],[.92,-.35],[1,.1],[.84,.75],[.5,1.7],[.2,2.6],[.001,3.2]].map(v=>new T.Vector2(...v))).getPoints(40),32);
const kiShell=(pw,sp)=>new T.ShaderMaterial({uniforms:{c:{value:col('#fff')},a:{value:0},l:{value:.35},t:{value:0},w:{value:1}},transparent:true,depthWrite:false,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,vertexShader:`uniform float l,t,w;varying float h,f;varying vec3 q;void main(){vec3 p=position;h=clamp(p.y/3.2,0.,1.);if(p.y>0.)p.y*=l;q=position;float n=sin(position.y*5.-t*${sp}.+atan(position.x,position.z)*3.)*.09*w;p.xz*=1.+n*(.4+h*2.);vec4 m=modelViewMatrix*vec4(p,1.);vec3 N=normalize(normalMatrix*vec3(normal.x,normal.y/max(l,.3),normal.z));f=clamp(abs(dot(N,normalize(-m.xyz))),0.,1.);gl_Position=projectionMatrix*m;}`,fragmentShader:`uniform vec3 c;uniform float a,t;varying float h,f;varying vec3 q;void main(){float s=.72+.28*sin(q.y*7.-t*${sp}.+sin(atan(q.x,q.z)*4.+t*3.)*1.6);float k=clamp(a*pow(clamp(f,.001,1.),${pw})*s*pow(max(0.,1.-h),1.2),0.,1.);gl_FragColor=vec4(c*k*1.25,k*.8);}`});
const kis=[0,1].map(()=>{const g=new T.Group(),out=new T.Mesh(kiG,kiShell('1.6',13)),inn=new T.Mesh(kiG,kiShell('2.4',19)),sp=new T.Sprite(new T.SpriteMaterial({map:DOT,transparent:true,depthWrite:false,blending:T.AdditiveBlending,opacity:0}));out.frustumCulled=inn.frustumCulled=false;g.add(out,inn,sp);scene.add(g);
 const n=44,geo=new T.BufferGeometry();geo.setAttribute('position',new T.BufferAttribute(new Float32Array(n*3),3));const pt=new T.Points(geo,new T.PointsMaterial({map:DOT,size:.16,transparent:true,depthWrite:false,blending:T.AdditiveBlending}));pt.frustumCulled=false;scene.add(pt);return{g,out,inn,sp,pt,n}});
// 모을수록 보라, 파랑, 하늘, 흰빛으로 변한다
const RAMP=['#7a2cff','#2456ff','#1fc4ff','#c9f8ff'].map(c=>col(c)),kiCol=(q,o)=>{const x=min(2.999,max(0,q)*3),i=floor(x);return o.copy(RAMP[i]).lerp(RAMP[i+1],x-i)},glowL=new T.PointLight('#ffffff',0,9,1.5);scene.add(glowL);
// c: 모으는 정도, v: 뿜는 정도
function ki(c,v,t,on){const color=kiCol(max(c,v*.95),me.w.ki),tm=still?0:t,m_=S.mode,back=fwd(S.yaw,m_==='fly'?lerp(max(.5,S.pitch),.98,unit(v*1.5)):S.pitch*.8,V()).multiplyScalar(-1),qb=new T.Quaternion().setFromUnitVectors(V(0,1,0),back);me.w.power(on?max(c,v*.8):0);glowL.color.copy(color);glowL.intensity=on?5*max(c,v):0;glowL.position.set(0,0,0);for(const a of me.w.arms)glowL.position.addScaledVector(a.hand.getWorldPosition(tmp),.5);kis.forEach((k,i)=>{k.g.visible=on;k.pt.visible=on&&c>.02;if(!on)return;const h=me.w.arms[i].hand;h.updateWorldMatrix(true,false);k.g.position.setFromMatrixPosition(h.matrixWorld);k.g.quaternion.copy(qb);const e=max(c,v),pulse=1+(still?0:.06*sin(tm*17+i)*e);
  k.out.scale.setScalar((.25+.16*c+.13*v)*pulse);k.inn.scale.setScalar((.17+.1*c+.09*v)*pulse);for(const[m,a,l]of[[k.out,.3+.6*c+.6*v,.32+4.2*v*v],[k.inn,.08+.5*c*c+.7*v,.32+3.4*v*v]]){const u=m.material.uniforms;u.a.value=a;u.l.value=l;u.t.value=tm}k.out.material.uniforms.c.value.copy(color);k.inn.material.uniforms.c.value.copy(color).lerp(WHITE,.55);k.sp.material.color.copy(color);k.sp.material.opacity=.1+.3*e;k.sp.scale.setScalar(.75+.7*c+.5*v);
  // 둘레의 빛이 소용돌이치며 주먹으로 빨려 든다
  const P=k.pt.geometry.attributes.position;for(let j=0;j<k.n;j++){const u=(tm*1.15+hash(j*1.7+i))%1,r=.2+1.05*pow(1-u,1.4),a=j*2.4+u*4.5*(i?1:-1),y=(hash(j+31)*2-1)*(1-u*.8);const s=sqrt(max(0,1-y*y));P.setXYZ(j,k.g.position.x+cos(a)*s*r,k.g.position.y+y*r,k.g.position.z+sin(a)*s*r)}P.needsUpdate=true;k.pt.material.color.copy(color).lerp(WHITE,.2).multiplyScalar(1.5);k.pt.material.opacity=min(1,c*1.3)})}
const lamp=new T.PointLight('#dfe8ff',0,26,1.6);scene.add(lamp);
const P={prone:0,fold:1,flap:0,raise:0,air:0,body:{}},cup=mesh(new T.CylinderGeometry(.038,.03,.09,14),std('#f2ede2',.5)),seat=mesh(jag(new T.IcosahedronGeometry(1,2),.2,3),std('#6b6468',.95));scene.add(cup,seat);cup.visible=seat.visible=false;
const spare=[0,1].map(i=>{const b=crew[0].w.arms[1].bell.clone(true);b.scale.setScalar(2.2);scene.add(b);b.visible=false;return b});
const mixV=(a,b,t)=>a.map((v,i)=>lerp(v,b[i],t)),squat=c=>({hip:lerp(.95,.55,c),back:-.24*c,lean:.5*c,nod:-.35*c,hands:[-1,1].map(q=>[q*lerp(.44,.37,c),lerp(.7,1.75,c),lerp(.08,.68,c)]),empty:1});
function person(dt){const m=S.mode,t=S.clock,t0=S.t;let jet=0,glow_=0,prone=0,fold=1,flap=.1,raise=0,air=.1,b={hip:.95,empty:!save.ex},quick=13;cup.visible=seat.visible=false;spare.forEach(x=>x.visible=false);
 if(m==='pick'){if(save.ex){const u=t%6;b.curl=u<1.1?ease(u/1.1):u<4?1:1-ease((u-4)/1.6);b.press=u<1.1?0:u<2.4?ease((u-1.1)/1.3):u<2.8?1:1-ease((u-2.8)/1.2);glow_=b.curl*(1-b.press);fold=.25;raise=lerp(.55*b.curl,-.3,b.press)}else{const c=.5-.5*cos(t*2);b=squat(c);glow_=c;fold=.25;raise=lerp(-.25,.6,c)}}
 else if(camp()){const sip=ease(sin(t*.7)*2.4-1.2);b={hands:[[-.23,.98,.44],[.23,.98,.44]],palm:[0,.2,-1],hip:.53,back:-.12,lean:lerp(.12,-.02,sip),nod:-.2*sip,look:sin(t*.33)*.3,feet:[[-.17,0,.3],[.17,0,.26]],empty:1};fold=.8+.1*sin(t);seat.visible=true}
 else if(m==='fly'&&t0<0){fold=lerp(1,.2,ease((t0+2.6)/1.4));raise=.25*ease(1+t0/.9);b.hands=save.ex?undefined:[[-.44,.7,.08],[.44,.7,.08]]}
 else{const u=m==='fly'?t0:9,fin=m==='finish'||m==='party',dv=E.dive,ht=E.hit,fl=m==='fly',hf=fl&&S.half,ground=fl&&S.fresh&&u<dv;
  // c: 앉은 깊이, s: 위로 뻗은 정도. 화면 속 사람은 운동하는 사람과 똑같이 앉고 뻗는다
  const c=!fl||save.ex?0:hf?.55*sin(PI*unit(u/1.5)):u<dv?ease(u/(dv*.85)):1-ease((u-dv)/((ht-dv)*.8)),s=!fl||hf?0:u<dv?0:u<ht?ease((u-dv)/((ht-dv)*.8)):1-ease((u-ht-.35)/1);
  prone=ground?0:fin?.4:save.ex?lerp(.28,.45,s):lerp(lerp(.32,.16,c),.42,s);air=ground?.2:1;quick=18;
  const hang=[[-.1,-.04,-.1],[.1,-.02,-.2]],stand=[[-.14,0,-.01],[.14,0,-.01]],sit=[[-.17,.08,.02],[.17,.08,.02]];
  if(save.ex){b={empty:0,hip:.95};if(fl){b.curl=hf?(u<1.1?ease(u/1.1):1-ease((u-1.2)/1.1)):u<dv?ease(u/dv):u<4.25?1:1-ease((u-4.25)/1.55);b.press=hf||u<dv?0:u<ht?ease((u-dv)/(ht-dv)):u<ht+.4?1:1-ease((u-ht-.4)/1.25)}else if(fin)b={empty:1,hip:.95}}
  if(!save.ex||fin){b=squat(c);const r=mixV([.47,.74,-.1],[.44,.68,-.02],s);b.hands=[-1,1].map((q,i)=>mixV([q*r[0],r[1],r[2]],[q*.37,1.78,.66],c));b.palm=[0,0,1]}
  b.feet=[0,1].map(i=>ground?stand[i]:mixV(hang[i],sit[i],c));if(save.ex&&fl&&!ground)b.feet=b.feet.map((f,i)=>mixV(f,[[-.075,-.1,-.1],[.075,-.07,-.17]][i],s));b.nod=ground?-.2*c:-lerp(.1+prone*.8,.62,s);b.look=-S.roll*.4;b.happy=s>.6;
  jet=fl?(hf?.12:u<dv?(ground?0:.3*(1-c)):u<ht?ease((u-dv)/.35):max(.3,1-ease((u-ht-.1)/1.5)*.7)):m==='land'?.55*(1-ease((S.lt/LAND-.55)/.4)):.55;glow_=c;if(save.ex&&fl){glow_=hf?.7*b.curl:u<ht?b.curl*(1-b.press):0;jet=hf?.12:u<dv?(ground?0:.25*(1-b.curl)):u<ht?ease((u-dv)/.35):max(.25,1-ease((u-ht-.3)/1.6))}
  if(m==='land'){const q=ease((S.lt/LAND-.35)/.5);prone*=1-q;fold=ease((S.lt-LAND)/.6);raise=.4*sin(PI*q)+.05;b.nod*=1-q;b.feet=[0,1].map(i=>mixV(hang[i],stand[i],q));air=1-q;b.hip=S.lt>LAND?lerp(.8,.95,ease((S.lt-LAND)/.5)):.95}}
 const k=1-Math.exp(-dt*quick);for(const[n,v]of Object.entries({prone,fold,flap,raise,air}))P[n]+=(v-P[n])*k;P.body=b;P.jet=(P.jet||0)+(jet-(P.jet||0))*(1-Math.exp(-dt*14));P.ki=(P.ki||0)+(glow_-(P.ki||0))*(1-Math.exp(-dt*16));
 const r=me.root,fl2=(m==='fly'&&S.t>=0||m==='land'||(m==='finish'||m==='party')&&!camp());r.position.copy(pos);r.rotation.set(fl2?S.pitch*.7*unit(P.prone*2-1):0,S.yaw,S.roll*P.prone);if(camp()||m==='pick')r.rotation.y=m==='pick'?S.yaw+PI-.25:S.yaw-2.6*side();me.set(P,t,dt);
 if(camp()){r.updateMatrixWorld(true);seat.position.set(0,-.88,.16).applyEuler(r.rotation).add(pos);seat.scale.set(.42,.44,.36);me.w.arms[1].hand.getWorldPosition(cup.position);cup.position.y+=.1;if(save.ex)spare.forEach((x,i)=>{x.visible=true;x.position.set(-.95,-.96,-.35+i*.42).applyEuler(r.rotation).add(pos);x.rotation.y=i*.4})}
 r.updateMatrixWorld(true);const o=['fly','finish','land'].includes(m)?.28*unit(P.jet*1.6-.2):0;ki(P.ki,P.jet,t,!camp());me.w.arms.forEach((g,i)=>{trails[i].c=g.ki;g.hand.getWorldPosition(tmp);trails[i].step(tmp,o);trails[i].m.visible=m!=='pick'&&!camp()})}
function birds(dt){const m=S.mode,t=S.clock,n=m==='pick'?0:min(30,done()+S.total);flock.step(n,i=>{const k=(i>>1)+1,q=i%2?1:-1,bob=sin(t*1.7+i*2.1)*.3;
  if(camp()||m==='fly'&&S.t<0||m==='land'&&S.lt>1.4){const a=t*(.5+.08*hash(i))+i*2.4,r=8+hash(i)*10;return[V(pos.x+cos(a)*r,pos.y+3.5+hash(i+4)*6+bob,pos.z+sin(a)*r),-a+PI,0,-.35]}
  const back=S.side||(m==='finish'||m==='party')&&S.fin>2.6,hd=fwd(S.yaw,0,V()),sd=V(-hd.z,0,hd.x),a=1.5+k*1.75,f=back?-1:1,p=pos.clone().addScaledVector(hd,a*f).addScaledVector(sd,q*(2.3+k*.66));p.y+=.5+k*.22+bob+(back?0:Math.tan(S.pitch*.5)*a*.5);p.y=max(p.y,W.H(p.x,p.z)+1.6);return[p,S.yaw,S.pitch*.6,S.roll*.8]},t,dt)}
let fallN=0;
function tick(dt){S.clock+=dt;W.skyU.t.value=still?0:S.clock;const m=S.mode;if(m==='fly')fly(dt);else if(m==='land')land(dt);
 else if(m==='rest'&&APP){if(!S.paused){S.left=max(0,S.left-dt);S.restT+=dt}S.hr=live.hr||0}
 else if(m==='rest'&&!S.paused){S.left=max(0,S.left-dt);S.restT+=dt;S.time+=dt;S.hr+=(98-S.hr)*dt*.03;if(S.left<=COUNT)again()}
 if((m==='finish'||m==='party')&&S.total>=E.n){if(!S.paused){S.fin+=dt;if(m==='finish')S.time+=dt}const b=W.big,c3=W.c.id==='seoul',r=lerp(S.or,c3?1.2:1.7,ease(S.fin/3)),a=S.oa-.9*(S.fin<2.4?S.fin*S.fin/4.8:S.fin-1.2),y=lerp(S.oy,max(S.oy,b.h+33)+2.2*sin(S.fin*.7),ease(S.fin/2.5));pos.set(b.x+sin(a)*r-(c3?2.5*ease(S.fin/3):0),y,b.z+48+cos(a)*r);S.yaw=a+PI/2*ease(S.fin/2.8);S.pitch=.05*sin(S.fin);S.roll+=(.5-S.roll)*(1-Math.exp(-dt*2));S.v=30;S.mix+=(1-S.mix)*(1-Math.exp(-dt*.7));
  if(S.fin>1.6&&!S.won){S.won=true;snd.win();title(W.c.end,S.fresh_?1.7:2.6);if(!S.fresh_)speak(W.c.say)}
  if(W.c.id==='seoul'){if(S.fin>1.2&&S.fin<16&&random()<dt*2.6){const x=b.x+(random()-.5)*95,y1=b.h+44+random()*38,z=b.z-10-random()*50,q=conf[floor(random()*5)],q2=conf[floor(random()*5)];for(let i=0;i<70;i++){const u=random()*2-1,e=random()*6.3,s=sqrt(1-u*u),v=13+random()*3;(i%2?q:q2).add(x,y1,z,cos(e)*s*v,u*v,sin(e)*s*v,1.3+random()*.7,7)}snd.land()}}
  else if(S.fin>1.6&&S.fin<7&&random()<dt*50)conf[floor(random()*5)].add(b.x+(random()-.5)*50,b.h+36+random()*8,b.z+45+random()*30,(random()-.5)*3,-2,(random()-.5)*3,4,.9);if(m==='finish'&&S.fresh_){if(!S.paused)between(dt)}else if(S.fin>7.5&&m==='finish'){if(!APP)party();else if(!S.told){S.told=true;post({over:true})}}}
 else{const wait=held_()&&!S.fresh?1:0;S.bob=(S.bob||0)+(wait-(S.bob||0))*(1-Math.exp(-dt*2));pos.set(pathX(S.d),S.y+(still?0:.22*S.bob*sin(S.clock*1.7)),-S.d);S.yaw=-Math.atan(slopeX(S.d));const dd=max(6,S.v)*dt,mv=(m==='fly'&&S.t>=0||m==='land'&&S.lt<LAND)&&!S.paused,pt=mv?Math.atan2(S.y-S.py,dd):S.paused?S.pitch:0;S.pitch+=(max(-.5,min(.95,pt*1.25))-S.pitch)*(1-Math.exp(-dt*8));const rl=S.v>5?max(-.6,min(.6,-curveX(S.d)*430)):0;S.roll+=(rl-S.roll)*(1-Math.exp(-dt*3))}S.py=S.y;
 const pk=smooth(0,.75,max(0,S.d)/LEN);W.mix(pk,max(S.mix,smooth(.75,1,S.d/LEN)));const key=save.site+pk.toFixed(1)+W.now.night.toFixed(1)+S.mix.toFixed(1);if(key!==S.envK){S.envK=key;fx.env(W.sky,W.now.gnd)}W.follow(pos);W.see(m==='finish'||m==='party'&&!camp()?LEN-20:S.d);W.spin(still?0:S.clock);W.seaT.offset.x=still?0:S.clock*.01;
 fx.mix.glow.value=lerp(.32,.8,W.now.night);fx.mix.warm.value.set(...W.now.tone);fx.mix.ex.value=W.now.ex;
 person(dt);birds(dt);camera(dt);lamp.intensity=16*W.now.night;lamp.position.copy(cam.position).lerp(pos,.3);lamp.position.y+=2;
 const vis=m==='fly'&&!save.calm&&!S.side?unit((S.v-17)/14)*.7:0;fwd(S.yaw,S.pitch*.7,tmp);streak.forEach(s=>{const rel=s.p.clone().sub(pos).dot(tmp);if(rel<-10||rel>46){const a=random()*6.3,r=3.8+random()*7;s.p.copy(pos).addScaledVector(tmp,24+random()*20);s.p.x+=cos(a)*r;s.p.y+=sin(a)*r}s.m.position.copy(s.p);s.m.rotation.set(S.pitch*.7,S.yaw,0,'YXZ');s.m.scale.set(.014,.014,1.2+S.v*.05);s.m.material.opacity=.45*vis;s.m.visible=vis>.02});
 // 꽃잎, 단풍, 눈
 const fall=W.c.fall;if(fall.length&&!still){const snow=W.c.id==='baekdu';fallN+=dt*(snow?75:26);while(fallN>1){fallN--;const f=m==='fly'||m==='land'?12+random()*26:random()*16-6,s=(random()-.5)*26,h=fwd(S.yaw,0,V());drift.add(pos.x+h.x*f-h.z*s,pos.y+random()*15-4,pos.z+h.z*f+h.x*s,(random()-.5)*3,-1-random()*2,(random()-.5)*3,3.2,.3);const a=drift.a[drift.k];a.c=col(fall[floor(random()*fall.length)])}}
 for(const p of[spark,petal,drift,dust,...conf])p.step(dt);if(S.titleT>0&&(S.titleT-=dt)<=0)$('title').classList.remove('on');if(APP){song();air()}else{music();wind(m==='pick'||m==='rest'||S.paused?.08:unit(S.v/36))}ui()}
const ZONE=[[115,'가볍게','#5cb8ff'],[140,'알맞게','#4fd282'],[158,'힘차게','#ffb13d'],[999,'천천히','#ff6b6b']];
function ui(){const m=S.mode,hr=Math.round(S.hr),z=ZONE.find(z=>hr<z[0]);for(const i of['pausei','lpause']){$(i).classList.toggle('on',!!S.paused);$(i).setAttribute('aria-label',S.paused?'계속하기':'일시정지')}
 if(m==='fly'||m==='land'){const g=S.goals[S.set],rep=APP?S.want:S.n,l=g-rep,i=S.t<E.dive?held_()?1:0:S.t<E.hit?1:2;put('n',rep);put('left',l?`${l}개 남음 · ↑${Math.max(0,Math.round(S.high+(S.d-E.off-2)*TAN)).toLocaleString()}m`:'세트 끝!');put('spot',spotAt());put('hr',hr);put('hrs',z[1]);$('hb').style.setProperty('--z',z[2]);put('cue',S.paused&&!open?'잠시 멈췄어요':S.note>0?E.bad:m==='land'?'사뿐히 내려앉기':S.t<0?'날아오를 준비!':E.cue[i]);$('cue').classList.toggle('warn',S.note>0);const T0=[0,E.dive,E.hit,E.L];[...$('steps').children].forEach((e,j)=>{e.style.flex=T0[j+1]-T0[j];e.firstChild.style.width=(m==='land'?100:S.half&&j?0:unit((S.t-T0[j])/(T0[j+1]-T0[j]))*100)+'%'});[...$('dots').querySelectorAll('u')].forEach((e,j)=>e.style.width=(j<before_()+S.set?100:j===before_()+S.set?rep/g*100:0)+'%')}
 if(m==='rest'||m==='finish'){put('sec',Math.ceil(S.left));const b=S.restT%10,q=b<4?ease(b/4):1-ease((b-4)/6);put('breath',S.paused?'잠시 멈췄어요':b<4?'들이쉬세요':'내쉬세요');$('ringb').style.transform=`scale(${.5+.5*q})`;put('rhr',hr)}if(APP&&!live.hr){put('hr','–');put('hrs','재는 중');put('rhr','–')}}

/* ---------- 단추 ---------- */
let open=null,held=false;const sheet=(id,on)=>{audio();if(APP&&S.mode!=='pick'&&!(on?S.paused:held))post({pause:on});if(on){held=!!S.paused;S.paused=true;open=id}else{S.paused=held;open=null}$(id).hidden=!on};
$('steps').innerHTML='<i><u></u></i>'.repeat(3);$('people').innerHTML=PEOPLE.map(p=>`<button>${p.name}</button>`).join('');
const ICON=['<path d="M1 33Q9 30 13 14q7 5 14 0 4 16 12 19z"/><path d="M14 14q6 4 12 0-1-3-6-3t-6 3z" opacity=".5"/>','<path d="M2 26q6-9 12-8 4 1 7 8zM27 26l1.500-14h5L35 26z"/><path d="M27 11h8l-4-5z"/><path d="M2 32q5-4 9 0t9 0 9 0 9 0" fill="none" stroke="currentColor" stroke-width="2.600"/>','<path d="M20 3l3.500 8 6-3-1.500 8 8 .5-6 5.500 4 4-9 1.500-3.500 1V36h-3v-7.500L15 27.500 6 26l4-4-6-5.500 8-.5L10.500 8l6 3z"/>','<path d="M3 35V20h7v15zM12 35V13h6v22zM30 35V17h7v18z"/><path d="M20.500 35 23 3h2l2.500 32z"/>','<path d="M1 34 13 9l5 9 5-8 16 24z" opacity=".55"/><path d="M13 9l-5 10 3.500 2 2.500-3 3 2 1-2zM23 10l-4 7 3 3 3-2 4 2z"/>'];
const icon=i=>`<svg viewBox="0 0 40 38" aria-hidden="true" fill="currentColor">${ICON[i]}</svg>`;
$('list').innerHTML=EX.map((e,i)=>`<li>${icon(i)}<b>${e.place}</b><span>${e.role}${i?'':' · 쉬기 10초, 30초'}${i===LAST?' · 쉬기 30초씩':''}</span><em>${e.sets>1?`10개 × ${e.sets}세트`:'10개'}</em></li>`).join('');
$('trail').innerHTML=EX.map((e,i)=>`<li>${icon(i)}<span>${e.place}</span></li>`).join('');
[...$('people').children].forEach((b,i)=>b.onclick=()=>{save.hero=i;pick()});
// 앱은 한 개를 센 때부터 쉬는 시간을 잰다. 덤벨을 내리는 3초를 더해 두면 화면의 쉬는 시간은 정한 그대로다
const RESTS=EX.flatMap((e,k)=>k<LAST?[...e.rests,BREAK]:e.rests).map(s=>s+3);
$('start').onclick=()=>{if(!APP)return start();keep();post({start:{course:0,level:0,name:'컬아놀드 코스',goals:Array(SETS).fill(SET),rests:RESTS,move:'press',kg:save.kg}})};const kg=()=>{put('kgv',kgs(save.kg)+'kg');$('kgr').style.setProperty('--v',(save.kg-1)/19*100+'%')};$('kgb').onclick=()=>{$('kgr').value=save.kg;kg();sheet('weight',true)};$('kgr').oninput=e=>{save.kg=+e.target.value;kg()};$('kgc').onclick=()=>{sheet('weight',false);pick()};
$('pausei').onclick=$('lpause').onclick=()=>{audio();S.paused=!S.paused;post({pause:S.paused})};$('half').onclick=()=>{S.ask=!S.ask;$('half').setAttribute('aria-pressed',S.ask)};
const jump=(total,set)=>{if(S.mode!=='fly')return;reset(total);S.set=set;S.n=total-S.goals.slice(0,set).reduce((a,b)=>a+b,0);S.d=E.off+total*E.gap;S.y=Yr(S.d);S.py=S.y;S.pad=0;S.t=0;S.hit=S.half=S.fresh=false;S.c3=0;S.snap=true;begin()};
$('near').onclick=()=>jump(E.n-1,S.goals.length-1);$('torest').onclick=()=>{let a=0,i=0;while(i<S.goals.length-1&&a+S.goals[i]-1<S.total+(S.hit?0:1))a+=S.goals[i++];jump(a+S.goals[i]-1,i)};
$('skip').onclick=()=>APP?post({skip:true}):again();$('more').onclick=()=>{if(APP)post({more:15});else S.left+=15};$('close').onclick=()=>{keep();post({close:true})};$('wcancel').onclick=()=>post({cancel:true});const ask=()=>{put('askp',`지금까지 ${done()+S.total+(APP&&S.mode==='fly'?S.want-S.n:0)}개, ${high().toLocaleString()}m를 올라왔어요. 한 만큼 기록에 남아요.`);sheet('ask',true)};$('stopi').onclick=$('stop').onclick=ask;$('stay').onclick=()=>sheet('ask',false);$('leave').onclick=()=>{if(APP){open=null;$('ask').hidden=true;return post({stop:true})}sheet('ask',false);S.paused=false;S.fresh_=false;if(!(done()+S.total))return home();if(S.total<E.n){S.d=padD(S.total);S.y=padY(S.total)+1.1;W.perch(0,S.d,padY(S.total));S.v=S.pitch=S.roll=0;S.restT=0;S.snap=true}party()};
$('again').onclick=()=>{$('title').classList.remove('on');home()};$('snd').onclick=$('sndp').onclick=()=>APP?post({hear:true}):sheet('sound',true);$('sclose').onclick=()=>{sheet('sound',false);keep()};
const calm=()=>{$('calm').setAttribute('aria-checked',!!save.calm)};$('calm').onclick=()=>{save.calm=!save.calm;calm();keep()};calm();
for(const k of['all','mel','eff','wind','say']){const e=$('v-'+k),set=()=>{opt[k]=+e.value;e.style.setProperty('--v',e.value+'%');$('t-'+k).textContent=+e.value?e.value+'%':'끔';mixer()};e.value=opt[k];set();e.oninput=set;e.onchange=()=>{audio();if(k==='eff'||k==='all')snd.ring(4);if(k==='mel')pluck(74,0,.2);if(k==='wind')snd.soar();if(k==='say')speak('하나')}}
/* ---------- 앱과 잇기 ---------- */
const before=set=>S.goals.slice(0,set).reduce((a,b)=>a+b,0);
function prefs(p){if(['mel','call','num','off'].includes(p.rep))opt.rep=p.rep;if(p.zones)for(let i=0;i<3;i++)ZONE[i][0]=p.zones[i+1];if(crew[p.hero])save.hero=p.hero;if(p.kg>0)save.kg=max(1,min(40,p.kg));if(p.calm!=null){save.calm=p.calm;calm()}known=true;if(S.mode==='pick')home()}
// 센 개수는 바로 보여 주고 소리 낸다. 주인공은 하던 동작을 빨리 마치고 솟구친다
function count(n){const g=S.goals[S.set];n=max(0,min(g,n));const was=S.want;if(n===was)return;S.want=n;if(n>was){const t=S.clock,gap=(t-S.beat)/(n-was);if(S.beat&&gap<20){S.pace=S.pace?lerp(S.pace,gap,.4):gap;const b=E.hit-E.dive;S.rate=max(.7,min(2.6,(E.L-b)/max(.6,S.pace*.9-b/2)))}S.beat=t;snd.rep(n,g-n);pop()}
 if(S.mode!=='fly')return;if(n<S.n)return place(n);if(n-S.n>2)place(n-1)}
function place(n){const w=S.want;jump(before(S.set)+n,S.set);S.want=w}
// 코스 k의 출발 섬에 세운다
function visit(k){save.site=k;S.high=EX.slice(0,k).reduce((a,e)=>a+e.n*e.gap*TAN,0);S.goals=goals();S.set=0;S.fin=0;S.fresh_=false;fade(false);stand()}
// 그 코스의 set번째 세트를 마치고 쉼터에 내려앉은 채로 둔다
function perch(set){S.set=set;reset(before(set+1));S.n=S.want=S.goals[set];S.d=padD(S.total);S.y=S.py=padY(S.total)+1.1;S.pad=S.total;W.perch(0,S.d,padY(S.total));S.v=S.pitch=S.roll=0;S.down=false;S.snap=true;rest(true)}
// 쉬는 중에 들어왔다. 코스의 마지막 세트 뒤라면 다음 풍경에서 쉰다
function settle(g){const k=stageOf(g),set=g-FIRST[k];if(set===EX[k].sets-1&&k<LAST){visit(k+1);S.fresh_=true;S.from_=k;S.left=S.left_=BREAK;S.restT=0;show('rest');hud()}else{visit(k);perch(set)}S.g=g}
// 앱이 이미 다음 세트에 있으면 따라간다
function leap(g,rep){if(g===S.g+1&&(['rest','land'].includes(S.mode)||S.mode==='finish'&&S.fresh_)){if(!S.fresh_){S.d=padD(S.total);S.y=S.py=padY(S.total)+1.1;S.down=false}return again()}
 const k=stageOf(g),set=g-FIRST[k];visit(k);if(set)perch(set-1);S.set=set;launch();if(rep>1){place(rep);S.want=rep}}
function sync(m){live=m;const busy=m.phase==='connect'||m.phase==='ready';$('wait').hidden=!busy;$('lost').hidden=!m.lost||busy;$('tvhold').hidden=!m.paused||busy||m.phase==='done';
 if(m.phase==='none'){if(S.mode!=='pick')home();return}
 if(busy){put('wn',m.phase==='ready'?String(max(1,Math.ceil(m.left))):'');put('wt',m.phase==='ready'?'곧 날아올라요':'워치를 여는 중이에요\n워치를 차고 잠금을 풀어 주세요');if(S.mode==='pick'&&!S.early){S.early=1;same(m);if(TV)trial()}return}
 if(S.mode==='pick'){if(m.phase==='done')return post({over:true});same(m);S.early=0;S.told=false;start();S.joined=false;S.halves=m.half||0;$('weight').hidden=true;open=null}
 if(S.mode==='finish'&&!S.fresh_||S.mode==='party')return;
 const set=m.set-1;
 if(m.phase==='ride'){if(set!==S.g)leap(set,m.rep);count(m.rep);if((m.half||0)>S.halves){S.halves=m.half;S.note=3;snd.no();speak(E.bad)}}
 else if(set>S.g||m.phase==='rest'&&S.mode==='fly'&&!S.total&&!S.want&&S.fresh&&set===S.g&&!S.joined){if(m.phase==='rest')settle(set);else{leap(set,SET);count(SET)}}
 else if(m.phase==='rest'||m.complete)count(SET);
 S.joined=true;if(m.phase==='rest'&&(S.mode==='rest'||S.mode==='finish'))S.left=m.left;
 if(!open)S.paused=m.phase==='done'?false:m.paused}
function same(m){if(m.kg&&m.kg!==save.kg){save.kg=m.kg;pick()}}
// 티비에 띄우면 단추가 아이폰에 있다. 고른 것을 아이폰에 알리고, 아이폰에서 누른 것을 받는다
function remote(r){if(r.calm!=null){save.calm=r.calm;calm();keep()}if(r.rep){opt.rep=r.rep;snd.rep(1)}if(S.mode!=='pick')return;
 if(r.hero>=0)save.hero=r.hero;if(r.kg>0)save.kg=max(1,min(40,r.kg));if(r.hero>=0||r.kg)pick();if(r.start)$('start').onclick()}
if(APP&&TV){document.querySelector('.hint').hidden=false;$('rest').classList.add('rest');let told='';setInterval(()=>{const menu={course:0,level:0,hero:save.hero,theme:0,next:0,rep:opt.rep,grades:[],levels:[],people:PEOPLE.map(p=>p.name),themes:[],plan:$('plan').textContent,time:$('mins').textContent,kg:save.kg},t=JSON.stringify(menu);if(t!==told){told=t;post({menu})}},150)}
/* 소리는 앱이 낸다. 무음 스위치와 상관없이 들리고, 듣던 음악도 끊기지 않는다. 여기서는 소리를 미리 만들어 건네준다 */
let tuneOn='',airOn=-1,airAt=0;const LOUD=pow(2,1.5);
// 가락은 끝과 처음이 이어지는 12.8초짜리 네 가지: 처음, 중간, 막판, 쉴 때
function song(){const m=S.mode,on=!S.paused&&['fly','land','rest','finish'].includes(m),k=on?m==='rest'?'skytune3':'skytune'+(S.part>.6?2:S.part>.3?1:0):'';if(k!==tuneOn){tuneOn=k;post({song:k})}}
function air(){const m=S.mode,v=m==='pick'||S.paused?0:(m==='rest'?.02+.3*.08*.08:.02+.3*pow(unit(S.v/36),2))/.32,q=Math.round(v*50)/50,t=S.clock;if(q!==airOn&&(t-airAt>.12||!v)){airOn=q;airAt=t;post({wind:q})}}
if(APP){const raw={...snd},LONG={dive:1.3,soar:1.1,no:.7,land:.6,bird:.6,win:2.8},MIX=['all','mel','eff','wind'];
 async function bake(key,seconds,play,fold){const o=new OfflineAudioContext(1,Math.ceil(44100*seconds),44100),was=[ac,G,NB];ac=o;G={};for(const k of MIX)G[k]=o.createGain();for(const k of['mel','eff','wind'])G[k].connect(G.all);const c=o.createDynamicsCompressor();G.all.connect(c);c.connect(o.destination);NB=o.createBuffer(1,44100,44100);const d0=NB.getChannelData(0);for(let i=0;i<44100;i++)d0[i]=random()*2-1;play(o);[ac,G,NB]=was;
  let d=(await o.startRendering()).getChannelData(0);if(fold){const n=Math.round(fold*44100);for(let i=n;i<d.length;i++)d[i-n]+=d[i];d=d.subarray(0,n)}
  const b=new Uint8Array(d.length*2),w=new DataView(b.buffer);d.forEach((x,i)=>w.setInt16(i*2,max(-1,min(1,x))*32767,true));let s='';for(let i=0;i<b.length;i+=8192)s+=String.fromCharCode(...b.subarray(i,i+8192));post({sound:key,data:btoa(s)})}
 // 마디를 미리 다 적어 둔다. sound.js의 music()과 같은 가락이다
 const band=(q,rest)=>{const gap=rest?.26:.2;for(let j=0;j<64;j++){const at=j*gap,i=j%32,n=TUNE[i],b=BASE[(j>>3)%8];if(n>=0&&!(rest&&i%2))pluck(SC[n],at,rest?.05:.08);if(i%4===0)note(hz(b),at,.4,rest?.05:.11,'triangle',0,'mel');if(rest)continue;if(i%4===0)note(120,at,.16,.2,'sine',45,'mel');if(i%4===2)puff(at,.04,.05,7000,5000,'highpass','mel');if(q>.3&&i%8===4)puff(at,.12,.09,1800,900,'bandpass','mel');if(q>.6)pluck(SC[(i*2+(b%3))%7+3]+12,at,.022)}};
 const breeze=o=>{const s=o.createBufferSource(),f=o.createBiquadFilter(),g=o.createGain();s.buffer=NB;s.loop=true;f.type='bandpass';f.Q.value=.6;g.gain.value=.32*LOUD/2;s.connect(f).connect(g).connect(G.wind);const N=84,q=new Float32Array(N);for(let i=0;i<N;i++)q[i]=1000+350*sin(i/(N-1)*8.3*2*PI/8);f.frequency.setValueCurveAtTime(q,0,8.3);s.start()};
 setTimeout(async()=>{for(const k in LONG)await bake('sky'+k,LONG[k],()=>raw[k]());for(let i=1;i<=10;i++)await bake('skyrep'+i,1.9,()=>raw.ring(i));await bake('wind',8.3,breeze);for(let i=0;i<4;i++){const g=i===3?.26:.2;await bake('skytune'+i,64*g+1.6,()=>band([0,.4,.8,0][i],i===3),64*g);tuneOn='?'}},250);
 for(const k in LONG)snd[k]=()=>post({play:'sky'+k});snd.tick=snd.go=()=>{};
 speak=t=>post({say:t});
 // 남은 세 개는 앱이 센다
 snd.rep=(n,left=99)=>{if(opt.rep==='off')return;const told=opt.rep!=='mel';if(told&&!(left>0&&left<4))speak(opt.rep==='num'?NUM[n]||String(n):left===0?'해냈어요!':['영차!','읏차!','좋아요!','힘내요!'][n%4]);post({play:'skyrep'+((max(1,n)-1)%10+1),volume:told?.4:1})}}
if(TV)fx.part=1;fit();home();$('load').hidden=true;let last=0;
// 선명도를 한 단계씩 고른다(Ski/tune.js). 티비는 화면 크기를 바꾸지 않고 장면만 작게 그린다
const tune=makeTune(R,DOTS,v=>{sharp=v;if(TV)fx.part=v/TVDOT;else fit()},()=>fx.render(),TV?TV.hz||60:60,TV&&((v,n)=>post(v?{pace:`tour ${v} ${n}`}:{stuck:n===30})));if(TV)fx.part=sharp/TVDOT;
function trial(){tune.pick()}
requestAnimationFrame(function loop(t){const dt=min(.05,(t-last)/1000||0);last=t;tune.frame(t,S.mode!=='pick'&&!S.paused);if(stale)fit();if(!window.hold&&dt){tick(dt);fx.render()}requestAnimationFrame(loop)});
window.tour={S,tick,W,crew,cam,fx,EX,jump,save,pick,home,sync,prefs,remote,tune,opt,draw:()=>fx.render(),set turn(v){turnBy=v}};
}
window.webkit?.messageHandlers?.tour?.postMessage({ready:true});
