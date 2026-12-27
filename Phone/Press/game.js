"use strict";
/* 컬 앤 아놀드 프레스. 개수와 휴식, 심박수는 앱(Phone/WebGame.swift)이 정하고 여기서는 동작을 보여 준다. */
{
const APP=window.webkit&&webkit.messageHandlers&&webkit.messageHandlers.press,post=m=>APP&&APP.postMessage(m),TV=window.TV;
const $=i=>document.getElementById(i),T=THREE,{sin,cos,PI,min,max,abs,tan,exp}=Math,V=(x,y,z)=>new T.Vector3(x,y,z);
const unit=x=>max(0,min(1,x)),ease=x=>{x=unit(x);return x*x*(3-2*x)},lerp=(a,b,t)=>a+(b-a)*t;
const still=matchMedia('(prefers-reduced-motion: reduce)').matches;

/* ---------- 한 개의 흐름: 6초 ---------- */
const PHASES=[
 {name:'말아 올리기',from:0,to:1.1,hold:1.1,tip:'팔꿈치를 옆구리에 붙이고 어깨 앞까지'},
 {name:'돌리며 밀기',from:1.1,to:2.8,hold:2.45,tip:'팔꿈치를 옆으로 열면서 머리 위로'},
 {name:'돌리며 내리기',from:2.8,to:4,hold:3.4,tip:'거꾸로 돌려 어깨 앞으로'},
 {name:'천천히 펴기',from:4,to:6,hold:5.8,tip:'팔을 끝까지, 2초쯤 버티면서'}],LONG=6,TOP=2.4;
// curl: 말아 올린 정도, press: 돌리며 민 정도
function flow(t){return{curl:t<1.1?ease(t/1.1):t<4?1:1-ease((t-4)/1.6),press:t<1.1?0:t<2.4?ease((t-1.1)/1.3):t<2.8?1:1-ease((t-2.8)/1.2),i:max(0,PHASES.findIndex(p=>t<p.to))}}
const palmOf=f=>f.press>.72||f.curl<.3?'앞':f.press>.28?'서로 마주 보게':f.curl>.7?'얼굴 쪽':'위';

/* ---------- 장면 ---------- */
const cv=$('c');let R;
try{R=new T.WebGLRenderer({canvas:cv,antialias:true,alpha:true})}catch(e){$('nogl').hidden=false}
const scene=new T.Scene(),cam=new T.PerspectiveCamera(24,.5,.5,60);
const std=(c,r=.7,m=0)=>new T.MeshStandardMaterial({color:c,roughness:r,metalness:m});
const ball=new T.SphereGeometry(1,28,20),box=new T.BoxGeometry(1,1,1),cyl=new T.CylinderGeometry(1,1,1,28),cap=(r,l=.3)=>new T.CapsuleGeometry(r,l,8,20);
const mesh=(g,m,x=0,y=0,z=0,sx=1,sy=sx,sz=sx,rx=0,ry=0,rz=0)=>{const o=new T.Mesh(g,m);o.position.set(x,y,z);o.scale.set(sx,sy,sz);o.rotation.set(rx,ry,rz);o.castShadow=o.receiveShadow=true;return o};
const lathe=p=>new T.LatheGeometry(new T.SplineCurve(p.map(a=>new T.Vector2(...a))).getPoints(30),32);
const sun=new T.DirectionalLight(0xfff0d8,2.5),rim=new T.DirectionalLight(0x8fc4ff,1.5);sun.position.set(-2.2,4.6,4);rim.position.set(3,3,-4);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);Object.assign(sun.shadow.camera,{left:-1.6,right:1.6,top:2.4,bottom:-1.4,near:1,far:12});sun.shadow.bias=-.0008;sun.shadow.normalBias=.02;
scene.add(sun,rim,new T.HemisphereLight(0xcfe2ff,0x3a4c80,1.5));
// 팔다리 한 토막. 위(어깨, 무릎 쪽)에서 아래로 굵기를 적는다
const part=rs=>new T.LatheGeometry(new T.SplineCurve(rs.map(([y,x])=>new T.Vector2(x,y-.5))).getPoints(24),24);
// 서 있는 둥근 매트
scene.add(mesh(cyl,std('#28488c',.9),0,-.05,0,.95,.1,.95),mesh(new T.TorusGeometry(.95,.018,10,80),std('#ffc34d',.5),0,0,0,1,1,1,PI/2),mesh(cyl,std('#35599f',.95),0,.002,0,.8,.01,.8));
// 멀리 떠 있는 구름
const puff=new T.MeshStandardMaterial({color:'#dfeaff',roughness:1,transparent:true,opacity:.5});
const clouds=[[-1.9,2.6,-5,.5],[2.1,1.9,-6,.62],[-2.4,.9,-6,.55],[1.7,3.3,-7,.5]].map(([x,y,z,s])=>{const g=new T.Group();for(const[a,b,c]of[[-.8,0,.5],[0,.18,.72],[.75,0,.55],[.2,-.12,.6]]){const m=mesh(ball,puff,a,b,0,c,c*.62,c*.6);m.castShadow=m.receiveShadow=false;g.add(m)}g.position.set(x,y,z);g.scale.setScalar(s);scene.add(g);return g});

/* ---------- 사람 ---------- */
const me=new T.Group();scene.add(me);
const skin=std('#f3b685',.62),hair=std('#2a1c18',.8),shirt=std('#ff7a2b',.75),trim=std('#ffe08a',.6),pants=std('#1f2c55',.8),shoe=std('#f4f6fb',.5),sole=std('#ffc34d',.6),dark=std('#20242f',.45,.35),steel=std('#c9d2e2',.28,.85),glass=std('#0b0e15',.15,.4),white=std('#fff',.4),iris=std('#2b1a14',.25),lip=std('#a8483f',.7);skin.emissive.set('#f3b685');skin.emissiveIntensity=.24;
// 힘이 들어간 곳은 붉게 물든다
const glow=()=>{const m=skin.clone();m.emissive=new T.Color('#ff3b16');m.emissiveIntensity=0;m.color.multiplyScalar(1.12);return m},biceps=glow(),delts=glow();
const HIP=.95,CHEST=1.02,SH=1.43;
const body=new T.Group();me.add(body);
body.add(mesh(lathe([[.001,-.12],[.168,-.12],[.163,-.04],[.15,.08],[.17,.24],[.196,.35],[.182,.43],[.1,.485],[.06,.53],[.001,.53]]),shirt,0,CHEST,0,1.04,1,.71),mesh(new T.TorusGeometry(.168,.01,8,48),trim,0,CHEST-.108,0,1.04,.72,1,PI/2),mesh(ball,pants,0,HIP-.06,0,.162,.12,.108));
const head=new T.Group();head.position.set(0,1.53,.005);me.add(head);
head.add(mesh(cyl,skin,0,-.005,0,.055,.14,.055),mesh(ball,skin,0,.165,.005,.112,.14,.122),mesh(ball,skin,0,.1,.018,.082,.076,.082),mesh(ball,hair,0,.215,-.022,.12,.112,.122),mesh(ball,skin,0,.145,.13,.015,.019,.02));
for(let i=0;i<6;i++)head.add(mesh(ball,hair,-.075+i*.03,.262-abs(i-2.5)*.006,.085-abs(i-2.5)*.007,.032,.027,.034,0,0,-.4));
for(const q of[-1,1])head.add(mesh(ball,skin,q*.113,.155,0,.017,.03,.021),mesh(ball,white,q*.043,.175,.109,.019,.0165,.012),mesh(ball,iris,q*.042,.175,.1175,.0105,.0125,.0065),mesh(cap(.0055,.028),hair,q*.044,.208,.112,1,1,1,0,q*.25,PI/2-q*.03));
const mouth=mesh(new T.TorusGeometry(.024,.0045,8,24,PI*.8),lip,0,.117,.119,1,.72,1,.3,0,PI*1.1);head.add(mouth);
const link=(m,a,b,base)=>{const d=b.clone().sub(a),l=d.length();m.position.copy(a).addScaledVector(d,.5);m.scale.y=l/base;m.quaternion.setFromUnitVectors(V(0,1,0),d.divideScalar(l))};
// 다리는 어깨너비로 서서 무릎을 조금 편하게 둔다
const THIGH=part([[0,.092],[.25,.094],[.6,.078],[.9,.064],[1.02,.062]]),SHIN=part([[0,.05],[.1,.05],[.3,.058],[.55,.049],[.85,.034],[1,.034]]),UPPER=part([[-.05,.046],[.2,.05],[.5,.049],[.8,.042],[1,.039]]),FORE=part([[0,.039],[.12,.043],[.32,.044],[.65,.034],[1,.028],[1.12,.028]]);
for(const q of[-1,1]){const h=V(q*.085,HIP-.05,0),k=V(q*.125,.5,.035),a=V(q*.14,.1,-.01),th=mesh(THIGH,pants),sh=mesh(SHIN,skin);link(th,h,k,1);link(sh,k,a,1);me.add(th,sh,mesh(ball,skin,k.x,k.y-.012,k.z,.05,.052,.052));
 const f=new T.Group();f.position.set(q*.14,0,-.01);f.rotation.y=q*.22;f.add(mesh(ball,shoe,0,.055,.055,.052,.05,.13),mesh(box,sole,0,.02,.05,.092,.03,.25),mesh(ball,shoe,0,.09,-.02,.05,.06,.06),mesh(cyl,white,0,.15,0,.047,.07,.047));me.add(f)}
// 팔: 왼손목에 워치를 찬다(화면에서는 오른쪽)
const L1=.275,L2=.25,arms=[-1,1].map(q=>{
 const g={q,up:mesh(UPPER,biceps),bulge:mesh(ball,biceps),fore:mesh(FORE,skin),elbow:mesh(ball,skin,0,0,0,.0395),delt:mesh(ball,delts,0,0,0,.062,.085,.064),strap:mesh(ball,shirt,0,0,0,.07,.052,.072),hand:new T.Group()};
 const h=g.hand;// 손의 축: x 손잡이, y 손끝, z 손바닥이 보는 쪽
 h.add(mesh(box,skin,0,.012,-.021,.082,.085,.028),mesh(ball,skin,0,-.03,-.012,.036,.03,.024));
 for(let i=0;i<4;i++){const x=-.031+i*.0207;h.add(mesh(cap(.0105,.026),skin,x,.052,.004,1,1,1,PI/2),mesh(cap(.0102,.022),skin,x,.03,.031,1,1,1,.25))}
 h.add(mesh(cap(.0125,.03),skin,q*.046,.012,.012,1,1,1,PI/2,0,0));
 const bell=new T.Group();bell.position.set(0,.024,.006);h.add(bell);bell.add(mesh(cyl,steel,0,0,0,.0135,.17,.0135,0,0,PI/2));g.plates=[-1,1].map(s=>{const p=new T.Group();bell.add(p);p.add(mesh(cyl,steel,s*.088,0,0,.03,.01,.03,0,0,PI/2));p.disks=[...Array(6)].map((_,i)=>{const d=mesh(cyl,i%2?dark:std('#31405f',.5,.3),s*(.1+i*.0165),0,0,.058,.0145,.058,0,0,PI/2);p.add(d);return d});p.cap=mesh(cyl,std('#ffc34d',.4,.2),0,0,0,.02,.012,.02,0,0,PI/2);p.add(p.cap);p.s=s;return p});
 if(q>0){const w=g.watch=new T.Group();w.add(mesh(new T.TorusGeometry(.036,.0095,10,30),dark,0,0,0,1,1,1.6,PI/2),mesh(box,dark,0,0,-.04,.036,.042,.014),mesh(box,glass,0,0,-.0475,.03,.036,.004));w.position.y=-.078;h.add(w)}
 me.add(g.up,g.bulge,g.fore,g.elbow,g.delt,g.strap,h);return g});
function load(kg){const n=max(1,min(6,Math.round(kg/2.2)));for(const a of arms)for(const p of a.plates){p.disks.forEach((d,i)=>d.visible=i<n);p.cap.position.x=p.s*(.1+n*.0165)}}
const curveU=new T.CatmullRomCurve3([V(.1,-.97,.22),V(.86,-.12,.42),V(.24,.96,.1)]),curveF=new T.CatmullRomCurve3([V(-.02,cos(.42),sin(.42)),V(-.05,.99,.12),V(-.17,.98,.02)]);
function pose(f,t){
 const breath=still?0:sin(t*1.8)*.004,lift=.035*f.press;body.position.y=breath;head.position.y=1.53+breath;head.rotation.x=-.1*f.press;
 const eff=f.press>0&&f.press<1?1:0;biceps.emissiveIntensity+=((f.press<.05&&f.curl>.05?.55*f.curl:.08)-biceps.emissiveIntensity)*.16;delts.emissiveIntensity+=((f.press>.03?.62:0)-delts.emissiveIntensity)*.16;mouth.scale.set(1-.18*eff,.72-.3*eff,1);
 for(const g of arms){const q=g.q,s=V(q*(.205-.014*f.press),SH+breath+lift,0);let u,d,n;
  if(f.press<=0){const a=lerp(.1,PI-.42,f.curl);u=V(.1,-.97,lerp(-.02,.22,f.curl)).normalize();d=V(lerp(.1,-.02,f.curl),-cos(a),sin(a)).normalize();n=V(0,sin(a),cos(a))}
  else{u=curveU.getPoint(f.press).normalize();d=curveF.getPoint(f.press).normalize();const r=PI*ease(f.press/.85);n=V(-sin(r),0,-cos(r))}
  // 손바닥 방향은 팔뚝과 직각이어야 한다
  n.addScaledVector(d,-n.dot(d)).normalize();u.x*=q;d.x*=q;n.x*=q;
  const e=s.clone().addScaledVector(u,L1),w=e.clone().addScaledVector(d,L2),x=d.clone().cross(n).normalize();
  link(g.up,s,e,1);link(g.fore,e,w,1);g.elbow.position.copy(e);g.delt.position.copy(s).addScaledVector(u,.035);g.delt.quaternion.copy(g.up.quaternion);g.strap.position.set(q*.155,SH+breath+lift*.6+.012,0);
  // 이두는 팔 안쪽에서 접힐수록 볼록해진다
  const bend=unit((1-u.dot(d))/2+.05),front=d.clone().addScaledVector(u,-d.dot(u)).normalize();g.bulge.position.copy(s).lerp(e,.52).addScaledVector(front,.012+.012*bend);g.bulge.quaternion.copy(g.up.quaternion);g.bulge.scale.set(.04+.006*bend,.088-.014*bend,.04+.008*bend);
  g.hand.position.copy(w).addScaledVector(d,.045);g.hand.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(x,d,n))}}

/* ---------- 카메라: 화면마다 비워 둔 칸에 맞춘다 ---------- */
let turn=.3,want=.3,W=0,H=0;const look={y0:0,y1:2.1,top:0,bot:1};
function fit(k){const box=TV?{width:1280,height:720,top:0}:$('phone').getBoundingClientRect(),st=TV?{top:60,bottom:680}:document.querySelector(`#${mode} .stage`).getBoundingClientRect();if(W!==box.width||H!==box.height){W=box.width;H=box.height;R.setPixelRatio(TV?max(1,min(2.2,TV.px/1280)):min(3,devicePixelRatio||1));R.setSize(W,H,false);cam.aspect=W/H;k=1}
 const near=mode==='live',a={y0:near?.72:-.06,y1:near?2.12:mode==='pick'?2.12:1.86,top:st.top-box.top,bot:st.bottom-box.top};for(const i in a)look[i]+=(a[i]-look[i])*k;
 const h=max(80,look.bot-look.top),tall=max((look.y1-look.y0)*H/h,1.32*H/W),dist=tall/2/tan(cam.fov*PI/360),y=(look.y0+look.y1)/2;
 cam.position.set(0,y+dist*.07,dist);cam.lookAt(0,y,0);cam.setViewOffset(W,H,TV?-W*.22:0,H/2-(look.top+look.bot)/2,W,H)}

/* ---------- 화면과 운동 ---------- */
const LEVELS=[{name:'입문',reps:8,sets:3,rest:75},{name:'기본',reps:10,sets:3,rest:75},{name:'도전',reps:10,sets:4,rest:90}],STEPS=[.5,1,2,2.5],MORE=['0~1개','2~3개','4개 넘게'];
const TIPS=['덤벨을 바닥에 내려놓고 손을 가볍게 털어 주세요.','다음 세트도 허리를 젖히지 말고 배에 힘을 주세요.','물을 한 모금 마셔도 좋아요.'],NUM=['','하나','둘','셋','넷','다섯','여섯','일곱','여덟','아홉','열','열하나','열둘'];
let mode='pick',held=still?0:-1,clock=0,time=0,live={phase:'none'},known=!APP,rep='mel';const save={kg:4,step:1,level:0},S={set:1,n:0,t:0,beat:0,rate:1,note:0,half:0,find:false,goals:[],pick:-1,out:null,was:-1,restT:0,total:0};
const show=v=>String(Math.round(v*10)/10),put=(i,v)=>{const e=$(i);if(e.textContent!==String(v))e.textContent=v};
// 앱이 저장해 둔 것을 받기 전에는 아무것도 저장하지 않는다
const keep=()=>known&&post({prefs:{vol:50,rep,theme:0,hero:0,course:0,level:save.level,kg:save.kg,step:save.step}});
function go(m){mode=m;for(const i of['pick','live','rest'])$(i).hidden=i!==m}
const press=(box,i)=>[...$(box).children].forEach((b,k)=>b.setAttribute('aria-pressed',k===i));
const goalsOf=find=>{const l=LEVELS[save.level];return find?[8,8,8,8]:Array(l.sets).fill(l.reps)};
function pick(){const l=LEVELS[save.level];put('kg',show(save.kg));put('step',`한 칸 ${show(save.step)}kg`);$('step').setAttribute('aria-label',`한 칸의 크기 ${show(save.step)}킬로그램, 눌러서 바꾸기`);press('level',save.level);put('plan',`${l.name} · ${l.reps}개씩 ${l.sets}세트\n아이폰에서 고르고 시작을 누르세요`);load(save.kg)}
$('steps').innerHTML=PHASES.map(p=>`<button>${p.name.replace(' ','<br>')}</button>`).join('');
$('level').innerHTML=LEVELS.map(l=>`<button>${l.name}<small>${l.reps}개 × ${l.sets}</small></button>`).join('');
$('feel').innerHTML=MORE.map(x=>`<button>${x}</button>`).join('');[...$('feel').children].forEach((b,i)=>b.onclick=()=>answer(i));
[...$('steps').children].forEach((b,i)=>b.onclick=()=>{held=held===i?-1:i;if(held<0)clock=PHASES[i].from});
[...$('level').children].forEach((b,i)=>b.onclick=()=>{save.level=i;pick();keep()});
[...$('view').children].forEach((b,i)=>b.onclick=()=>{want=+b.dataset.v;press('view',i)});press('view',0);
const weigh=d=>max(save.step,min(40,Math.round((save.kg+d)*10)/10));
$('less').onclick=()=>{save.kg=weigh(-save.step);pick();keep()};$('heavy').onclick=()=>{save.kg=weigh(save.step);pick();keep()};
$('step').onclick=()=>{save.step=STEPS[(STEPS.indexOf(save.step)+1)%STEPS.length];pick();keep()};
let drag=null;cv.onpointerdown=e=>{drag=[e.clientX,want];cv.setPointerCapture(e.pointerId)};cv.onpointermove=e=>{if(drag)want=drag[1]+(e.clientX-drag[0])*.012};cv.onpointerup=cv.onpointercancel=()=>drag=null;

function begin(find){keep();const g=goalsOf(find),l=LEVELS[save.level];post({start:{course:find?1:0,level:save.level,name:find?'무게 찾기':'컬 앤 아놀드 프레스',goals:g,rests:g.slice(1).map(()=>find?90:l.rest),move:'press',kg:save.kg}})}
function ride(){Object.assign(S,{n:0,t:0,beat:0,rate:1,note:0});held=-1;want=.3;press('view',0);go('live');put('where',`${S.find?`무게 찾기 ${S.set}번째`:`${S.set}세트 / 총 ${S.goals.length}세트`} · 한 손 ${show(save.kg)}kg`);put('goal',` / ${S.goals[S.set-1]}개`);$('chips').innerHTML=S.goals.map((_,i)=>`<i class="${i<S.set-1?'on':i===S.set-1?'now':''}"></i>`).join('');load(save.kg)}
function rest(n){S.restT=0;S.pick=-1;S.out=null;press('feel',-1);go('rest');put('rt',S.find?'한 번 더 할까요?':`${S.set}세트 끝, ${n}개`);put('rs',S.find?`한 손 ${show(save.kg)}kg으로 ${n}개 했어요`:`다음은 ${S.set+1}세트, ${S.goals[S.set]}개`);$('askc').hidden=!S.find;put('said','솔직하게 골라야 맞는 무게가 나와요.');put('next','바로 시작')}
// 무게 찾기: 2~3개 더 할 수 있는 무게가 알맞다
function answer(i){if(S.pick<0)S.base=save.kg;else save.kg=S.base;S.pick=i;press('feel',i);const up=weigh(save.step),low=weigh(-save.step);
 S.out=i===1||(S.was===2&&i===0)||(i===0&&low===save.kg)?{kg:i===0?low:save.kg,end:true}:{kg:i===2?up:low};save.kg=S.out.kg;load(save.kg);keep();
 put('said',S.out.end?`시작 무게는 한 손 ${show(save.kg)}kg이에요.`:i===2?`가벼워요. 한 칸 올려 ${show(up)}kg으로 해 봐요.`:`무거워요. 한 칸 내려 ${show(low)}kg으로 해 봐요.`);put('next',S.out.end?'이 무게로 정하기':`${show(save.kg)}kg으로 시작`)}
$('start').onclick=()=>begin(false);$('find').onclick=()=>begin(true);
$('next').onclick=()=>post(S.find&&S.out&&S.out.end?{stop:true}:{skip:true});$('more').onclick=()=>post({more:15});
$('pause').onclick=()=>post({pause:!live.paused});$('snd').onclick=()=>post({hear:true});$('close').onclick=()=>{keep();post({close:true})};$('wcancel').onclick=()=>post({cancel:true});
let wasPaused=false;document.querySelectorAll('[data-stop]').forEach(b=>b.onclick=()=>{wasPaused=live.paused;post({pause:true});put('surep',S.total+S.n?`지금까지 ${S.total+S.n}개, 한 만큼 기록에 남아요.`:'아직 한 개도 하지 않았어요.');$('sure').hidden=false;$('stay').focus()});
$('stay').onclick=()=>{$('sure').hidden=true;if(!wasPaused)post({pause:false})};$('leave').onclick=()=>{$('sure').hidden=true;post({stop:true})};

/* ---------- 앱과 잇기 ---------- */
function prefs(p){if(LEVELS[p.level])save.level=p.level;if(p.rep)rep=p.rep;if(p.kg>0)save.kg=min(40,p.kg);if(STEPS.includes(p.step))save.step=p.step;known=true;if(mode==='pick')pick()}
function count(n){if(n===S.n)return;if(n>S.n){const gap=(time-S.beat)/(n-S.n);if(S.beat&&gap<20)S.rate=max(.6,min(2,LONG/gap));S.beat=time;const left=S.goals[S.set-1]-n;
  // 남은 세 개는 앱이 센다
  if(rep!=='off'){post({play:'pressrep'+(left<=0?11:(n-1)%10+1)});if(left<=0)post({say:'쉬세요'});else if(left>3)post({say:NUM[n]||String(n)})}}
 S.n=n}
function sync(m){live=m;const busy=m.phase==='connect'||m.phase==='ready';$('wait').hidden=!busy;$('lost').hidden=!m.lost||busy;$('tvhold').hidden=!m.paused||busy||m.phase==='done';put('pause',m.paused?'계속하기':'일시정지');
 if(m.phase==='none'){$('sure').hidden=true;if(mode!=='pick'){held=still?0:-1;clock=0;go('pick');pick()}return}
 if(mode==='pick'&&m.phase!=='done'){S.find=m.course===1;save.level=m.level;S.goals=goalsOf(S.find);S.set=0;S.total=0;S.half=m.half||0;S.was=-1;if(!S.find&&m.kg)save.kg=m.kg;pick()}
 if(busy){put('wn',m.phase==='ready'?String(max(1,Math.ceil(m.left))):'');put('wt',m.phase==='ready'?'덤벨을 들고 팔을 내려 주세요':'워치를 여는 중이에요\n워치를 차고 잠금을 풀어 주세요');return}
 if(m.phase==='done'){if(mode==='live')count(m.rep||S.n);$('sure').hidden=true;return post({over:true})}
 if(m.phase==='ride'){if(mode!=='live'||m.set!==S.set){if(mode==='rest'&&S.out)S.was=S.pick;if(mode==='live')S.total+=S.goals[S.set-1];S.set=m.set;ride();if(m.rep){S.n=m.rep;S.beat=0}}
  count(m.rep);if((m.half||0)>S.half){S.half=m.half;S.note=3;post({play:'pressno'});post({say:'끝까지 밀어 주세요'})}}
 else if(m.phase==='rest'&&(mode!=='rest'||m.set!==S.set)){S.set=m.set;const n=m.rep||S.goals[S.set-1];if(mode==='live')count(n);S.total+=n;S.n=0;rest(n)}}
function remote(r){if(r.rep){rep=r.rep;keep()}if(mode!=='pick')return;if(r.level>=0)save.level=r.level;if(r.kg>0)save.kg=min(40,r.kg);pick();keep();if(r.start)begin(false)}
if(APP&&TV){let told='';setInterval(()=>{const l=LEVELS[save.level],menu={course:0,level:save.level,hero:0,theme:0,next:0,rep,grades:[],levels:LEVELS.map(x=>x.name),people:[],themes:[],plan:`${l.reps}개씩 ${l.sets}세트`,time:`쉬기 ${l.rest}초`,kg:save.kg},t=JSON.stringify(menu);if(t!==told){told=t;post({menu})}},150)}
// 소리는 여기서 만들어 앱에 건넨다. 한 개마다 한 음씩 올라간다
if(APP){const tone=(key,sec,notes)=>{const n=44100*sec|0,b=new Uint8Array(n*2),w=new DataView(b.buffer);for(let i=0;i<n;i++){const t=i/44100;let x=0;for(const[f,at,len,v]of notes){const u=t-at;if(u<0)continue;x+=v*min(1,u/.006)*exp(-u*5/len)*(sin(2*PI*f*u)+.35*sin(4*PI*f*u)*exp(-u*8)+.12*sin(6*PI*f*u)*exp(-u*14))}w.setInt16(i*2,max(-1,min(1,x*min(1,(sec-t)/.03)))*32767,true)}let s='';for(let i=0;i<b.length;i+=8192)s+=String.fromCharCode(...b.subarray(i,i+8192));post({sound:key,data:btoa(s)})},hz=n=>261.63*2**(n/12);
 setTimeout(()=>{[0,2,4,7,9,12,14,16,19,21].forEach((n,i)=>tone('pressrep'+(i+1),.7,[[hz(n+7),0,.5,.3],[hz(n+14),.07,.6,.2]]));tone('pressrep11',1.4,[0,4,7,12].map((n,i)=>[hz(n+12),i*.09,.9,.24]));tone('pressno',.5,[[220,0,.3,.34],[185,.14,.4,.34]])},200)}

const REST={curl:0,press:0,i:0};let shown={curl:0,press:0};
function tick(dt){time+=dt;let f=REST;
 if(mode==='pick'){if(held>=0)f=flow(PHASES[held].hold);else{clock=(clock+dt)%LONG;f=flow(clock)}
  const i=held>=0?held:f.i;[...$('steps').children].forEach((b,k)=>k===i?b.setAttribute('aria-current','step'):b.removeAttribute('aria-current'));put('tip',PHASES[i].tip);put('palm','손바닥은 '+palmOf(f))}
 else if(mode==='live'){S.note=max(0,S.note-dt);
  // 시범은 지난 빠르기에 맞춰 머리 위까지 밀고 기다리다가, 워치가 한 개를 세면 내려온다
  if(!live.paused){const owe=S.n-(S.did||0);if(S.n<(S.did||0)||!S.n&&S.did)S.did=S.n;if(S.t<TOP){S.t=min(TOP,S.t+dt*(owe>0?5:S.rate));if(S.t>=TOP&&owe<=0)S.t=TOP-.001}
   if(S.t>=TOP-.002&&owe>0){S.did=S.n;S.t=TOP}
   if(S.t>=TOP){S.t+=dt*(S.n>S.did?4:S.rate);if(S.t>=LONG)S.t=0}}
  f=flow(S.t);put('n',S.n);put('hr',live.hr||'–');$('part').style.width=unit(S.n/S.goals[S.set-1])*100+'%';
  $('cue').classList.toggle('warn',S.note>0);put('cue',live.paused?'잠시 멈췄어요':S.note>0?'끝까지 밀어 주세요':PHASES[f.i].name);put('palm2',S.note>0?'컬만 하고 내리면 세지 않아요':'손바닥은 '+palmOf(f))}
 else if(mode==='rest'){S.restT+=dt;const n=Math.ceil(live.left);put('left',`${n/60|0}:${String(n%60).padStart(2,'0')}`);const b=S.restT%10;put('breath',live.paused?'잠시 멈췄어요':b<4?'들이쉬세요':'내쉬세요');put('rhr',live.hr||'–');put('tipr',live.why?'심박수가 아직 높아서 15초 더 쉬어요.':TIPS[(S.restT/9|0)%TIPS.length])}
 // 멈춰 놓고 단계를 바꿀 때 튀지 않게 따라간다
 const k=mode==='pick'&&held>=0||mode!=='pick'&&mode!=='live'?1-exp(-dt*7):1;
 if(k<1){// 밀기와 말기를 차례대로 되돌린다
  if(f.press<=0&&shown.press>.01){shown.press=max(0,shown.press-dt*1.6)}else if(f.press>0&&shown.curl<.99){shown.curl=min(1,shown.curl+dt*1.8)}else{shown.curl+=(f.curl-shown.curl)*k;shown.press+=(f.press-shown.press)*k;if(shown.press<.01&&f.press<=0)shown.press=0}}
 else shown={curl:f.curl,press:f.press};
 pose(shown,time);turn+=(want-turn)*(1-exp(-dt*8));me.rotation.y=turn;clouds.forEach((c,i)=>{if(!still)c.position.x+=sin(time*.1+i)*dt*.02});fit(1-exp(-dt*7))}
if(R){R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;R.toneMapping=T.ACESFilmicToneMapping;R.toneMappingExposure=1.05;let last=0;pick();go('pick');if(TV)pulse((v,n)=>post({stuck:n===30}));requestAnimationFrame(function loop(t){const dt=min(.05,(t-last)/1000||0);last=t;if(!window.hold){tick(dt);R.render(scene,cam)}requestAnimationFrame(loop)});
 window.press={sync,prefs,remote,tick,draw:()=>R.render(scene,cam),S,save,get mode(){return mode}};post({ready:true})}
}
