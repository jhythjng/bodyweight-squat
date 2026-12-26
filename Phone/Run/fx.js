"use strict";
/* 화면 마무리: 모서리 그늘, 빛 번짐, 색 보정, 유리와 금속에 비치는 하늘.
   장면을 넉넉한 밝기로 한 번 그려 두고, 작은 그림 몇 장을 거쳐 화면에 옮긴다. */
function makeFX(R,scene,cam){
 const H=T.HalfFloatType,rt=(o={})=>new T.WebGLRenderTarget(4,4,{type:H,depthBuffer:false,...o});
 const main=new T.WebGLRenderTarget(4,4,{type:H,samples:4});main.depthTexture=new T.DepthTexture(4,4,T.UnsignedIntType);
 const ao=rt({type:T.UnsignedByteType}),b1=rt(),b2=rt(),c1=rt(),c2=rt(),px=new T.Vector2();
 const vs='varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}',quad=new T.Mesh(new T.PlaneGeometry(2,2)),qs=new T.Scene(),qc=new T.Camera();quad.frustumCulled=false;qs.add(quad);
 const sm=(u,f)=>new T.ShaderMaterial({uniforms:u,vertexShader:vs,fragmentShader:'varying vec2 v;'+f,depthTest:false,depthWrite:false,toneMapped:false});
 const near={value:.1},far={value:2600},tanv={value:new T.Vector2()},lift={value:0};
 // 물건이 맞닿은 구석을 어둡게
 const aoM=sm({d:{value:main.depthTexture},near,far,tanv,lift,px:{value:px}},`uniform sampler2D d;uniform float near,far;uniform vec2 tanv,px;uniform float lift;
  float z(vec2 u){float a=texture2D(d,u).r;return near*far/(far-a*(far-near));}
  vec3 at(vec2 u){float k=z(u);return vec3((u*2.-1.-vec2(0.,lift))*tanv*k,-k);}
  void main(){vec2 v=v+px*.5;vec3 p=at(v);if(-p.z>90.){gl_FragColor=vec4(1.);return;}
   vec2 e=px;vec3 r=at(v+vec2(e.x,0.))-p,l=p-at(v-vec2(e.x,0.)),t=at(v+vec2(0.,e.y))-p,b=p-at(v-vec2(0.,e.y));
   vec3 n=normalize(cross(abs(r.z)<abs(l.z)?r:l,abs(t.z)<abs(b.z)?t:b));
   float a=fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))*6.2832,s=0.,rad=clamp(-p.z*.055,.35,1.5);
   vec2 k=rad/(-p.z)/tanv*.5;
   for(int i=0;i<10;i++){float f=(float(i)+.5)/10.,w=a+float(i)*2.4;vec3 q=at(v+vec2(cos(w),sin(w))*k*sqrt(f))-p;float m=length(q);s+=max(0.,dot(q,n)/(m+.001)-.12)*smoothstep(rad*1.6,rad*.2,m);}
   gl_FragColor=vec4(vec3(mix(clamp(1.-s*.24,0.,1.),1.,smoothstep(45.,90.,-p.z))),1.);}`);
 const brM=sm({m:{value:main.texture},px:{value:new T.Vector2()}},`uniform sampler2D m;uniform vec2 px;vec3 g(vec2 o){vec3 c=min(texture2D(m,v+o*px).rgb,vec3(6.));float l=max(c.r,max(c.g,c.b));return c*smoothstep(.95,1.7,l);}
  void main(){gl_FragColor=vec4((g(vec2(-1.,-1.))+g(vec2(1.,-1.))+g(vec2(-1.,1.))+g(vec2(1.,1.)))*.25,1.);}`);
 const blM=sm({m:{value:null},s:{value:new T.Vector2()}},`uniform sampler2D m;uniform vec2 s;void main(){vec3 c=texture2D(m,v).rgb*.227;c+=(texture2D(m,v+s*1.385).rgb+texture2D(m,v-s*1.385).rgb)*.316;c+=(texture2D(m,v+s*3.231).rgb+texture2D(m,v-s*3.231).rgb)*.0703;gl_FragColor=vec4(c,1.);}`);
 const mix={m:{value:main.texture},one:{value:new T.Vector2()},crisp:{value:0},a:{value:ao.texture},b:{value:b1.texture},c:{value:c1.texture},ap:{value:new T.Vector2()},glow:{value:.6},ex:{value:1},warm:{value:new T.Vector3(1,1,1)},useAO:{value:1}};
 const fin=sm(mix,`uniform sampler2D m,a,b,c;uniform vec2 ap,one;uniform float crisp;uniform float glow,ex,useAO;uniform vec3 warm;
  void main(){vec3 k=texture2D(m,v).rgb;float o=1.;
   // 티비: 작게 그려 4K로 늘린 그림의 윤곽을 또렷하게. 둘레보다 밝거나 어두워지지는 않게 한다
   if(crisp>0.){vec3 n=texture2D(m,v+vec2(0.,one.y)).rgb,s=texture2D(m,v-vec2(0.,one.y)).rgb,e=texture2D(m,v+vec2(one.x,0.)).rgb,w=texture2D(m,v-vec2(one.x,0.)).rgb;
    k=clamp(k+(k*4.-n-s-e-w)*crisp,min(k,min(min(n,s),min(e,w))),max(k,max(max(n,s),max(e,w))));}
   if(useAO>.5)o=(texture2D(a,v+ap*vec2(-1.,-1.)).r+texture2D(a,v+ap*vec2(1.,-1.)).r+texture2D(a,v+ap*vec2(-1.,1.)).r+texture2D(a,v+ap).r)*.25;
   k*=mix(vec3(.16,.13,.22),vec3(1.),o);k+=(texture2D(b,v).rgb*.55+texture2D(c,v).rgb*.7)*glow;k*=ex*warm;
   k=mix(k,1.-exp(-(k-.62)/.38)*.38,step(.62,k));
   float l=dot(k,vec3(.2126,.7152,.0722));k=max(mix(vec3(l),k,1.12),0.);k=mix(k,k*k*(3.-2.*k),.16);
   vec2 q=(v-.5)*vec2(.85,1.);k*=1.-smoothstep(.32,.78,length(q))*.3;
   gl_FragColor=vec4(k,1.);
   #include <colorspace_fragment>
   gl_FragColor.rgb+=(fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233)))*43758.5453)-.5)/255.;}`);
 const pass=(m,t)=>{quad.material=m;R.setRenderTarget(t);R.render(qs,qc)};
 let q=2,part=1;const fx={mix,get part(){return part},set part(v){part=v;fx.size()},get q(){return q},set q(v){q=v;mix.useAO.value=v>1?1:0},
  size(){R.getDrawingBufferSize(px);const w=Math.round(px.x*part),h=Math.round(px.y*part);px.set(w,h);mix.one.value.set(1/w,1/h);mix.crisp.value=part<.99?.3:0;main.setSize(w,h);ao.setSize(w>>1,h>>1);b1.setSize(w>>2,h>>2);b2.setSize(w>>2,h>>2);c1.setSize(w>>4,h>>4);c2.setSize(w>>4,h>>4);aoM.uniforms.px.value=new T.Vector2(1/w,1/h);brM.uniforms.px.value.set(1/w,1/h);mix.ap.value.set(2/w,2/h)},
  render(){tanv.value.set(tan2(cam.fov)*cam.aspect,tan2(cam.fov));near.value=cam.near;lift.value=cam.view&&cam.view.enabled?2*cam.view.offsetY/cam.view.fullHeight:0;far.value=cam.far;R.setRenderTarget(main);R.render(scene,cam);const inf=[R.info.render.calls,R.info.render.triangles];fx.info=inf;const s=R.shadowMap.autoUpdate;R.shadowMap.autoUpdate=false;
   if(q>1)pass(aoM,ao);pass(brM,b1);const g=(a,b,x,y)=>{blM.uniforms.m.value=a.texture;blM.uniforms.s.value.set(x,y);pass(blM,b)};
   g(b1,b2,1/b1.width,0);g(b2,b1,0,1/b1.height);g(b1,c2,1/c1.width,0);g(c2,c1,0,1/c1.height);g(c1,c2,2/c1.width,0);g(c2,c1,0,2/c1.height);pass(fin,null);R.shadowMap.autoUpdate=s}};
 const tan2=f=>Math.tan(f*PI/360);
 // 하늘을 작게 찍어 유리와 금속에 비춘다
 const pm=new T.PMREMGenerator(R),es=new T.Scene();let old=null;fx.env=(sky,gnd)=>{const m=new T.Mesh(sky.geometry,sky.material),f=new T.Mesh(new T.CircleGeometry(1900,32).rotateX(-PI/2),new T.MeshBasicMaterial({color:gnd}));f.position.y=-60;es.clear();es.add(m,f);const t=pm.fromScene(es,.02,1,4000);scene.environment=t.texture;old?.dispose();old=t};
 return fx}
