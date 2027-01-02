#include <jni.h>
#include <GLES2/gl2.h>
#include <cmath>
#include <vector>
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <string>
#include <mutex>
namespace {
constexpr float PI=3.14159265f, WORLD_R=2600.0f, VIEW_R=1050.0f;
struct V{float x,y,r,g,b,a;};
struct P{float x,y;};
struct Food{float x,y,s;bool alive;};
struct Bot{float x,y,a,phase;};
struct Remote{std::string id;float x,y,a,score,length;};
GLuint prog=0,buf=0; GLint ap,ac,ur; int W=1,H=1;
float px=0,py=0,angle=0,jx=0,jy=0,score=0,clockT=0; bool boost=false;
std::vector<P> trail; std::vector<Food> foods; std::vector<Bot> bots; std::vector<Remote> remotes; std::mutex remoteMutex;
const char* VS="attribute vec2 p;attribute vec4 c;uniform vec2 res;varying vec4 col;void main(){vec2 q=p/res*2.0-1.0;gl_Position=vec4(q.x,-q.y,0.0,1.0);col=c;}";
const char* FS="precision mediump float;varying vec4 col;void main(){gl_FragColor=col;}";
GLuint sh(GLenum t,const char*s){GLuint x=glCreateShader(t);glShaderSource(x,1,&s,0);glCompileShader(x);return x;}
void add(std::vector<V>&v,float x,float y,float r,float g,float b,float a=1){v.push_back({x,y,r,g,b,a});}
void circle(std::vector<V>&v,float x,float y,float rad,float r,float g,float b,float a=1,int n=20){for(int i=0;i<n;i++){float a0=2*PI*i/n,a1=2*PI*(i+1)/n;add(v,x,y,r,g,b,a);add(v,x+cosf(a0)*rad,y+sinf(a0)*rad,r,g,b,a);add(v,x+cosf(a1)*rad,y+sinf(a1)*rad,r,g,b,a);}}
void init(){GLuint a=sh(GL_VERTEX_SHADER,VS),b=sh(GL_FRAGMENT_SHADER,FS);prog=glCreateProgram();glAttachShader(prog,a);glAttachShader(prog,b);glLinkProgram(prog);glDeleteShader(a);glDeleteShader(b);ap=glGetAttribLocation(prog,"p");ac=glGetAttribLocation(prog,"c");ur=glGetUniformLocation(prog,"res");glGenBuffers(1,&buf);glEnable(GL_BLEND);glBlendFunc(GL_SRC_ALPHA,GL_ONE_MINUS_SRC_ALPHA);
 trail.clear();for(int i=0;i<90;i++)trail.push_back({0,0});
 foods.clear();for(int i=0;i<720;i++){float a=i*2.399963f;float r=sqrtf((i+.5f)/720.0f)* (WORLD_R-90);foods.push_back({cosf(a)*r,sinf(a)*r,3.2f+(i%4),true});}
 bots.clear(); // Real players come from the Worker WebSocket; no offline bots.
}
void draw(const std::vector<V>&v,GLenum mode){if(v.empty())return;glBindBuffer(GL_ARRAY_BUFFER,buf);glBufferData(GL_ARRAY_BUFFER,v.size()*sizeof(V),v.data(),GL_DYNAMIC_DRAW);glUseProgram(prog);glUniform2f(ur,(float)W,(float)H);glEnableVertexAttribArray(ap);glEnableVertexAttribArray(ac);glVertexAttribPointer(ap,2,GL_FLOAT,GL_FALSE,sizeof(V),(void*)0);glVertexAttribPointer(ac,4,GL_FLOAT,GL_FALSE,sizeof(V),(void*)(2*sizeof(float)));glDrawArrays(mode,0,(GLsizei)v.size());}
void worm(std::vector<V>&v,const std::vector<P>&p,float r,float g,float b,float rad){for(int i=(int)p.size()-1;i>=0;i--){float x=W*.5f+p[i].x-px,y=H*.5f+p[i].y-py;float k=.76f+.24f*(1.0f-float(i)/p.size());circle(v,x,y,rad*k,r*.72f,g*.72f,b*.72f);circle(v,x,y-1,rad*k*.78f,r,g,b);}}
void lineCircle(std::vector<V>&v,float cx,float cy,float rad,float r,float g,float b,float alpha,int n){for(int i=0;i<n;i++){float a=i*2*PI/n,b0=(i+1)*2*PI/n;add(v,cx+cosf(a)*rad,cy+sinf(a)*rad,r,g,b,alpha);add(v,cx+cosf(b0)*rad,cy+sinf(b0)*rad,r,g,b,alpha);}}
void frame(float dt){if(!prog)init();dt=std::min(dt,.04f);clockT+=dt;if(hypotf(jx,jy)>.12f){float target=atan2f(jy,jx),d=atan2f(sinf(target-angle),cosf(target-angle));angle+=std::clamp(d,-3.0f*dt,3.0f*dt);}float sp=boost?245:155;px+=cosf(angle)*sp*dt;py+=sinf(angle)*sp*dt;
 float rr=hypotf(px,py);if(rr>WORLD_R-50){float a=atan2f(py,px);px=cosf(a)*(WORLD_R-50);py=sinf(a)*(WORLD_R-50);angle=a+PI;}
 trail.insert(trail.begin(),{px,py});if(trail.size()>125)trail.pop_back();
 // No synthetic bots: remote player states are rendered only after server sync.
 for(auto&f:foods)if(f.alive){float dx=f.x-px,dy=f.y-py;if(dx*dx+dy*dy<24*24){f.alive=false;score+=10;}}
}
}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeResize(JNIEnv*,jclass,jint w,jint h){W=std::max(1,(int)w);H=std::max(1,(int)h);glViewport(0,0,W,H);}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeFrame(JNIEnv*,jclass,jfloat dt){frame(dt);glViewport(0,0,W,H);glClearColor(.018f,.045f,.075f,1);glClear(GL_COLOR_BUFFER_BIT);std::vector<V>v;v.reserve(26000);
float spacing=58;for(int x=-W;x<W*2;x+=58){float sx=x-(int(W*.5f-px)%58);add(v,sx,0,.08f,.15f,.20f,.24f);add(v,sx,H,.08f,.15f,.20f,.24f);}for(int y=-H;y<H*2;y+=58){float sy=y-(int(H*.5f-py)%58);add(v,0,sy,.08f,.15f,.20f,.24f);add(v,W,sy,.08f,.15f,.20f,.24f);}draw(v,GL_LINES);v.clear();
float cx=W*.5f-px,cy=H*.5f-py;lineCircle(v,cx,cy,WORLD_R,.20f,.55f,.78f,.75f,180);lineCircle(v,cx,cy,WORLD_R-8,.08f,.28f,.43f,.6f,180);draw(v,GL_LINES);v.clear();
float visible=std::max(W,H)*.78f+180;for(const auto&f:foods)if(f.alive){float dx=f.x-px,dy=f.y-py;if(dx*dx+dy*dy<visible*visible){float x=W*.5f+dx,y=H*.5f+dy;circle(v,x,y,f.s+2,1,.43f,.08f,.18f);circle(v,x,y,f.s,1,.70f,.25f);}}draw(v,GL_TRIANGLES);v.clear();
worm(v,trail,.10f,.82f,.47f,11); {std::lock_guard<std::mutex> lock(remoteMutex);for(const auto &rp:remotes){std::vector<P> q;int n=(int)std::clamp(rp.length,12.0f,90.0f);for(int i=0;i<n;i++)q.push_back({rp.x-cosf(rp.a)*i*8.0f,rp.y-sinf(rp.a)*i*8.0f});worm(v,q,.15f,.55f,1.0f,10);}} draw(v,GL_TRIANGLES);v.clear();
float hx=W*.5f,hy=H*.5f;circle(v,hx,hy,15,.03f,.96f,.48f);circle(v,hx+cosf(angle+.55f)*7-2,hy+sinf(angle+.55f)*7-3,3,1,1,1);circle(v,hx+cosf(angle-.55f)*7+2,hy+sinf(angle-.55f)*7-3,3,1,1,1);draw(v,GL_TRIANGLES);v.clear();
// Minimap: circular world overview, player marker and bots
float mr=58,mx=W-82,my=82;circle(v,mx,my,mr+5,.05f,.10f,.15f,.85f,48);circle(v,mx,my,mr,.02f,.07f,.10f,.95f,48);lineCircle(v,mx,my,mr-2,.24f,.62f,.82f,.95f,64);

circle(v,mx+px/WORLD_R*(mr-5),my+py/WORLD_R*(mr-5),4,.1f,1,.48f);draw(v,GL_TRIANGLES);
}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeSteer(JNIEnv*,jclass,jfloat x,jfloat y){jx=x;jy=y;}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeBoost(JNIEnv*,jclass,jboolean b){boost=b;}
extern "C" JNIEXPORT jfloat JNICALL Java_io_mdali_wormate_MainActivity_nativeScore(JNIEnv*,jclass){return score;}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeRemotePlayer(JNIEnv* env,jclass,jstring jid,jfloat x,jfloat y,jfloat a,jfloat sc,jfloat len){const char* raw=env->GetStringUTFChars(jid,nullptr);std::string id=raw?raw:"";if(raw)env->ReleaseStringUTFChars(jid,raw);std::lock_guard<std::mutex> lock(remoteMutex);auto it=std::find_if(remotes.begin(),remotes.end(),[&](const Remote&p){return p.id==id;});if(it==remotes.end())remotes.push_back({id,x,y,a,sc,len});else{it->x=x;it->y=y;it->a=a;it->score=sc;it->length=len;}}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeRemovePlayer(JNIEnv* env,jclass,jstring jid){const char* raw=env->GetStringUTFChars(jid,nullptr);std::string id=raw?raw:"";if(raw)env->ReleaseStringUTFChars(jid,raw);std::lock_guard<std::mutex> lock(remoteMutex);remotes.erase(std::remove_if(remotes.begin(),remotes.end(),[&](const Remote&p){return p.id==id;}),remotes.end());}

extern "C" JNIEXPORT jstring JNICALL Java_io_mdali_wormate_MainActivity_nativeGetState(JNIEnv* env,jclass){
 char out[256];snprintf(out,sizeof(out),"{\\"x\\":%.2f,\\"y\\":%.2f,\\"angle\\":%.4f,\\"score\\":%.0f,\\"length\\":%d}",px,py,angle,score,(int)trail.size());
 return env->NewStringUTF(out);
}
