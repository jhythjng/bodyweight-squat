"use strict";
const S={mode:'pick'};
/* ---------- 소리 ---------- */
const opt={rep:'mel',all:50,mel:50,eff:50,wind:50,say:60};let ac,G={},NB;const loud=v=>pow(v/50,1.5),hz=n=>440*pow(2,(n-69)/12);
function audio(){if(ac){if(ac.state==='suspended')ac.resume();return}try{ac=new(window.AudioContext||webkitAudioContext)();const l=ac.createDynamicsCompressor();l.connect(ac.destination);for(const k of['all','mel','eff','wind'])G[k]=ac.createGain();G.wind.connect(G.all);G.all.connect(l);G.mel.connect(G.all);G.eff.connect(G.all);const n=ac.sampleRate;NB=ac.createBuffer(1,n,n);const d=NB.getChannelData(0);for(let i=0;i<n;i++)d[i]=random()*2-1;mixer()}catch(e){ac=null}}
function mixer(){if(ac){G.all.gain.value=loud(opt.all);G.mel.gain.value=loud(opt.mel);G.eff.gain.value=loud(opt.eff);G.wind.gain.value=loud(opt.wind)}}
const note=(f,at,l,v,type='triangle',to,bus='eff')=>{if(!ac)return;const o=ac.createOscillator(),g=ac.createGain(),t=ac.currentTime+at;o.type=type;o.frequency.setValueAtTime(f,t);if(to)o.frequency.exponentialRampToValueAtTime(to,t+l);g.gain.setValueAtTime(.0001,t);g.gain.exponentialRampToValueAtTime(v,t+.008);g.gain.exponentialRampToValueAtTime(.0001,t+l);o.connect(g).connect(G[bus]);o.start(t);o.stop(t+l+.02)};
const puff=(at,l,v,a,b,type='bandpass',bus='eff')=>{if(!ac)return;const s=ac.createBufferSource(),f=ac.createBiquadFilter(),g=ac.createGain(),t=ac.currentTime+at;s.buffer=NB;s.loop=true;f.type=type;f.frequency.setValueAtTime(a,t);f.frequency.exponentialRampToValueAtTime(b,t+l);g.gain.setValueAtTime(v,t);g.gain.exponentialRampToValueAtTime(.0001,t+l);s.connect(f).connect(g).connect(G[bus]);s.start(t,random()*.5);s.stop(t+l)};
// 가야금 같은 소리
const pluck=(n,at,v,bus='mel')=>{note(hz(n),at,1.5,v,'triangle',0,bus);note(hz(n)*2.003,at,.7,v*.32,'sine',0,bus);note(hz(n)*3.01,at,.25,v*.16,'sine',0,bus);puff(at,.03,v*.5,2600,1400,'bandpass',bus)};
const SC=[50,52,55,57,59,62,64,67,69,71,74,76];
const snd={dive(){puff(0,1.1,.16,500,2600)},soar(){puff(0,.9,.3,700,4200);note(196,0,.7,.07,'sine',587)},ring(k){[0,2,4].forEach((d,i)=>pluck(SC[(k%5)+d+3]+12,i*.06,.2,'eff'));note(1568,.02,.8,.04,'sine')},no(){note(220,0,.3,.12,'sine',150);note(165,.14,.4,.1,'sine',110)},tick(){note(880,0,.12,.08)},go(){note(1320,0,.35,.09)},land(){note(120,0,.25,.3,'sine',50);puff(0,.4,.16,900,250)},bird(){for(let i=0;i<2;i++)note(2300+i*300,.1+i*.13,.1,.03,'sine',3000)},win(){[0,2,4,5,7,9,11].forEach((n,i)=>pluck(SC[n]+12,i*.14,.24,'eff'))}};
// 바람: 빠를수록 크고 날카롭다
let WG,WF;function wind(v){if(!ac)return;if(!WG){const n=ac.createBufferSource();n.buffer=NB;n.loop=true;WF=ac.createBiquadFilter();WF.type='bandpass';WF.Q.value=.6;WG=ac.createGain();WG.gain.value=0;n.connect(WF).connect(WG).connect(G.wind);n.start()}WG.gain.setTargetAtTime(.02+.3*v*v,ac.currentTime,.12);WF.frequency.setTargetAtTime(350+1500*v,ac.currentTime,.12)}
// 멜로디: 새가 늘수록 두꺼워진다
const TUNE=[4,-1,5,7,-1,5,7,8, 9,-1,8,7,-1,5,4,-1, 5,-1,7,8,-1,7,5,4, 2,4,-1,5,-1,4,2,-1],BASE=[38,38,43,43,47,47,45,45];let beat=0,next=0;
function music(){if(!ac||S.paused||!['fly','land','rest','finish','party'].includes(S.mode))return;const now=ac.currentTime;if(next<now-.5)next=now+.1;while(next<now+.25){const at=next-now,i=beat%32,rest=S.mode==='rest',n=TUNE[i],b=BASE[(beat>>3)%8],q=S.part||0;if(n>=0&&!(rest&&i%2))pluck(SC[n],at,rest?.05:.08);if(i%4===0)note(hz(b),at,.4,rest?.05:.11,'triangle',0,'mel');if(!rest){if(i%4===0)note(120,at,.16,.2,'sine',45,'mel');if(i%4===2)puff(at,.04,.05,7000,5000,'highpass','mel');if(q>.3&&i%8===4)puff(at,.12,.09,1800,900,'bandpass','mel');if(q>.6)pluck(SC[(i*2+(b%3))%7+3]+12,at,.022)}beat++;next+=rest?.26:.2}}
const korean=()=>{try{return speechSynthesis.getVoices().find(v=>/^ko/i.test(v.lang))}catch(e){}};korean();
let speak=t=>{const v=korean();if(!v||!ac||!opt.say||!opt.all)return;try{speechSynthesis.cancel();const u=new SpeechSynthesisUtterance(t);u.voice=v;u.lang='ko-KR';u.rate=1.2;u.volume=min(1,opt.say/60*min(1.2,loud(opt.all)));speechSynthesis.speak(u)}catch(e){}};
const NUM=['','하나','둘','셋','넷','다섯','여섯','일곱','여덟','아홉','열','열하나','열둘','열셋','열넷','열다섯','열여섯','열일곱','열여덟','열아홉','스물'];

