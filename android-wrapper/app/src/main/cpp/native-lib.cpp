#include <jni.h>
#include <GLES2/gl2.h>
#include <android/log.h>
#include <cmath>
#include <cstdint>
#include <vector>
#include <string>
#include <algorithm>

namespace {
constexpr float PI=3.1415926535f;
struct V { float x,y,r,g,b,a; };
GLuint program=0, buffer=0;
GLint attrPos=-1, attrColor=-1, uniRes=-1;
int width=1,height=1;
float px=0,py=0,heading=0,joystickX=0,joystickY=0;
float worldTime=0,score=0;
bool boosting=false,started=false;
struct Point {float x,y;};
std::vector<Point> trail;
struct Food {float x,y,s;};
std::vector<Food> foods;
struct Bot {float x,y,a,phase;};
std::vector<Bot> bots;

const char* VS="attribute vec2 aPos; attribute vec4 aColor; uniform vec2 uRes; varying vec4 vColor; void main(){ vec2 p=aPos/uRes*2.0-1.0; gl_Position=vec4(p.x,-p.y,0.0,1.0); vColor=aColor; gl_PointSize=5.0;}";
const char* FS="precision mediump float; varying vec4 vColor; void main(){ gl_FragColor=vColor;}";
GLuint shader(GLenum type,const char* src){GLuint s=glCreateShader(type);glShaderSource(s,1,&src,nullptr);glCompileShader(s);return s;}
void initGL(){
 GLuint vs=shader(GL_VERTEX_SHADER,VS),fs=shader(GL_FRAGMENT_SHADER,FS);
 program=glCreateProgram();glAttachShader(program,vs);glAttachShader(program,fs);glLinkProgram(program);
 glDeleteShader(vs);glDeleteShader(fs);
 attrPos=glGetAttribLocation(program,"aPos");attrColor=glGetAttribLocation(program,"aColor");uniRes=glGetUniformLocation(program,"uRes");
 glGenBuffers(1,&buffer);
 glEnable(GL_BLEND);glBlendFunc(GL_SRC_ALPHA,GL_ONE_MINUS_SRC_ALPHA);
 trail.clear(); for(int i=0;i<70;i++)trail.push_back({0,0});
 foods.clear(); for(int i=0;i<420;i++){float a=i*2.39996f,rad=180.0f+float((i*73)%1500);foods.push_back({rad*std::cos(a),rad*std::sin(a),3.0f+float(i%4)});}
 bots.clear(); for(int i=0;i<12;i++){float a=i*2.0f*PI/12;bots.push_back({std::cos(a)*520,std::sin(a)*520,a+PI, float(i)});}
 px=py=heading=0;score=0;started=true;
}
void push(std::vector<V>& v,float x,float y,float r,float g,float b,float a=1){v.push_back({x,y,r,g,b,a});}
void disk(std::vector<V>& v,float x,float y,float radius,float r,float g,float b,float a=1){
 for(int i=0;i<18;i++){float t0=2*PI*i/18,t1=2*PI*(i+1)/18;push(v,x,y,r,g,b,a);push(v,x+std::cos(t0)*radius,y+std::sin(t0)*radius,r,g,b,a);push(v,x+std::cos(t1)*radius,y+std::sin(t1)*radius,r,g,b,a);}
}
void quad(std::vector<V>&v,float x,float y,float s,float r,float g,float b){push(v,x-s,y-s,r,g,b,1);push(v,x+s,y-s,r,g,b,1);push(v,x+s,y+s,r,g,b,1);push(v,x-s,y-s,r,g,b,1);push(v,x+s,y+s,r,g,b,1);push(v,x-s,y+s,r,g,b,1);}
void draw(const std::vector<V>&v,GLenum mode){if(v.empty())return;glBindBuffer(GL_ARRAY_BUFFER,buffer);glBufferData(GL_ARRAY_BUFFER,v.size()*sizeof(V),v.data(),GL_DYNAMIC_DRAW);glUseProgram(program);glUniform2f(uniRes,(float)width,(float)height);glEnableVertexAttribArray(attrPos);glEnableVertexAttribArray(attrColor);glVertexAttribPointer(attrPos,2,GL_FLOAT,GL_FALSE,sizeof(V),(void*)0);glVertexAttribPointer(attrColor,4,GL_FLOAT,GL_FALSE,sizeof(V),(void*)(2*sizeof(float)));glDrawArrays(mode,0,(GLsizei)v.size());}
void frame(float dt){
 if(!program)initGL();
 dt=std::min(dt,0.04f); worldTime+=dt;
 if(std::hypot(joystickX,joystickY)>0.12f){float target=std::atan2(joystickY,joystickX);float diff=std::atan2(std::sin(target-heading),std::cos(target-heading));heading+=std::clamp(diff,-2.8f*dt,2.8f*dt);}
 float speed=boosting?250.0f:155.0f;px+=std::cos(heading)*speed*dt;py+=std::sin(heading)*speed*dt;
 trail.insert(trail.begin(),{px,py});if(trail.size()>120)trail.pop_back();
 for(auto &b:bots){b.phase+=dt*(0.35f+0.04f*b.x);b.a+=std::sin(worldTime*0.4f+b.phase)*dt*0.35f;b.x+=std::cos(b.a)*80*dt;b.y+=std::sin(b.a)*80*dt;}
 for(auto &f:foods){float dx=f.x-px,dy=f.y-py;if(dx*dx+dy*dy<22*22){f.x+=2400;score+=10;}}
}
void worm(std::vector<V>&v,const std::vector<Point>&p,float cr,float cg,float cb,float radius){
 for(int i=(int)p.size()-1;i>=0;i--){float t=1.0f-float(i)/std::max(1,(int)p.size()-1);float x=width*0.5f+(p[i].x-px),y=height*0.5f+(p[i].y-py);disk(v,x,y,radius*(0.82f+0.18f*t),cr*0.72f,cg*0.72f,cb*0.72f);disk(v,x,y-1.2f,radius*(0.70f+0.18f*t),cr,cg,cb);}
}
}

extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeResize(JNIEnv*,jclass,jint w,jint h){width=std::max(1,(int)w);height=std::max(1,(int)h);glViewport(0,0,width,height);}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeFrame(JNIEnv*,jclass,jfloat dt){
 frame(dt);glViewport(0,0,width,height);glClearColor(0.025f,0.065f,0.105f,1);glClear(GL_COLOR_BUFFER_BIT);
 std::vector<V> v;v.reserve(14000);
 // Soft grid and world guide
 for(int x=-int(width);x<width*2;x+=54){float sx=x-(int(width*0.5f-px)%54);push(v,(float)sx,0,0.10f,0.18f,0.23f,0.32f);push(v,(float)sx,(float)height,0.10f,0.18f,0.23f,0.32f);}
 for(int y=-int(height);y<height*2;y+=54){float sy=y-(int(height*0.5f-py)%54);push(v,0,(float)sy,0.10f,0.18f,0.23f,0.32f);push(v,(float)width,(float)sy,0.10f,0.18f,0.23f,0.32f);}
 draw(v,GL_LINES);v.clear();
 for(const auto&f:foods){float x=width*.5f+f.x-px,y=height*.5f+f.y-py;if(x>-20&&x<width+20&&y>-20&&y<height+20){disk(v,x,y,f.s+3,1.0f,0.48f,0.12f,.16f);disk(v,x,y,f.s,1.0f,.72f,.28f);}}
 draw(v,GL_TRIANGLES);v.clear();
 for(const auto&b:bots){std::vector<Point> bp;for(int i=0;i<28;i++)bp.push_back({b.x-std::cos(b.a)*i*8,b.y-std::sin(b.a)*i*8});worm(v,bp,.25f,.65f,.95f,8);}
 worm(v,trail,.12f,.88f,.48f,11);draw(v,GL_TRIANGLES);v.clear();
 // Player head and eyes
 float hx=width*.5f+std::cos(heading)*3,hy=height*.5f+std::sin(heading)*3;
 disk(v,hx,hy,14,.08f,.95f,.54f);disk(v,hx+std::cos(heading+.65f)*7-2,hy+std::sin(heading+.65f)*7-3,3,1,1,1);disk(v,hx+std::cos(heading-.65f)*7+2,hy+std::sin(heading-.65f)*7-3,3,1,1,1);draw(v,GL_TRIANGLES);
}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeSteer(JNIEnv*,jclass,jfloat x,jfloat y){joystickX=x;joystickY=y;}
extern "C" JNIEXPORT void JNICALL Java_io_mdali_wormate_MainActivity_nativeBoost(JNIEnv*,jclass,jboolean on){boosting=on;}
extern "C" JNIEXPORT jfloat JNICALL Java_io_mdali_wormate_MainActivity_nativeScore(JNIEnv*,jclass){return score;}
