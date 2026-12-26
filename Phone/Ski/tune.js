"use strict";
/* 화면 선명도(스키와 달리기가 같이 쓴다).
   티비에서는 출발하기 전에 장면을 몇 번 그려 보고, 아이폰이 넉넉히 그릴 수 있는 가장 선명한 단계를 고른다.
   운동 중에는 버거울 때만 한 단계 낮춘다. 크기를 바꾸면 화면이 지워지므로 언제나 그리기 바로 앞에서 바꾼다. */
function makeTune(R,steps,use,paint,hope=0,told){
 let at=0,best=hope,seen=0,since=0,slow=0,last=0,top=0,from=0;const gl=R.getContext(),dot=new Uint8Array(4);
 const wait=()=>{R.setRenderTarget(null);gl.readPixels(0,0,1,1,gl.RGBA,gl.UNSIGNED_BYTE,dot)};
 const cost=()=>{paint();wait();const a=performance.now();for(let i=0;i<4;i++)paint();wait();return(performance.now()-a)/4};
 const reset=t=>{seen=0;since=t};
 if(told)pulse(told);
 return{get at(){return at},get value(){return steps[at]},
  // 한 장에 10ms 안쪽이면 1초에 60번을 넉넉히 그린다
  pick(){for(let i=0;i<4;i++)paint();wait();for(at=0;;at++){use(steps[at]);if(at===steps.length-1||cost()<10)break}last=0;from=at;top=0;best=hope;reset(performance.now());return steps[at]},
  // 그리기 바로 앞에서 부른다. busy는 운동하는 중인지
  frame(t,busy){if(document.hidden||t-last>400){last=t;slow=0;return reset(t)}last=t;seen++;if(t-since<3000)return;
   // hope는 바라는 속도다. 티비는 1초에 50번이나 60번 바뀐다. 가장 잘 나왔을 때와 견준다
   const rate=seen*1000/(t-since);best=Math.max(best,Math.min(60,rate));reset(t);if(!busy)return;told&&told(steps[at],Math.round(rate));slow=rate<best*.86?slow+1:0;if(slow<2)return;
   slow=0;if(at===from)top=rate;if(at<steps.length-1)return use(steps[++at]);
   // 가장 낮춰도 빨라지지 않으면 그림 탓이 아니다. 처음 선명도로 되돌리고, 그 속도보다 더 느려질 때만 다시 낮춘다
   best=rate;if(rate<top*1.08)use(steps[at=from])}}}
/* 화면이 바뀌는 때가 1초에 30번으로 묶여 있는지 열자마자 잰다. 그리는 일과 상관없이 부르는 간격만 보고,
   늦어진 몇 번에 속지 않게 가운데 값을 쓴다. 묶여 있으면 앱이 그리는 방식을 바꿔 다시 연다. */
function pulse(told){let last=0;const gaps=[];requestAnimationFrame(function beat(t){
 if(last&&!document.hidden)gaps.push(t-last);last=t;if(gaps.length<45)return requestAnimationFrame(beat);
 const mid=gaps.slice(5).sort((a,b)=>a-b)[20];told(0,mid>28&&mid<40?30:Math.round(1000/mid))})}
/* 그림자가 걸음마다 자글거리지 않게, 해가 비추는 자리를 그림자 한 점의 크기에 맞춰 옮긴다 */
function steady(sun,texel){const f=sun.position.clone().sub(sun.target.position),d=f.clone().normalize(),x=new THREE.Vector3(0,1,0).cross(d).normalize(),y=d.clone().cross(x),p=sun.target.position;
 const a=p.dot(x),b=p.dot(y);p.addScaledVector(x,Math.round(a/texel)*texel-a).addScaledVector(y,Math.round(b/texel)*texel-b);sun.position.copy(p).add(f)}
