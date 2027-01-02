package io.mdali.wormate;

import android.app.Activity;
import android.os.Bundle;
import android.opengl.GLSurfaceView;
import android.view.MotionEvent;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;
import android.graphics.Color;
import android.graphics.Typeface;
import android.view.Gravity;
import android.graphics.drawable.GradientDrawable;
import org.json.JSONObject;
import okhttp3.*;
import java.util.concurrent.TimeUnit;
import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

public final class MainActivity extends Activity {
 static { System.loadLibrary("wormate"); }
 private GLSurfaceView surface; private TextView hud,net;
 private long last; private int frameCount; private OkHttpClient client; private WebSocket socket;
 private volatile boolean joined=false; private long lastSend=0;
 private static native void nativeResize(int w,int h);
 private static native void nativeFrame(float dt);
 private static native void nativeSteer(float x,float y);
 private static native void nativeBoost(boolean on);
 private static native float nativeScore();
 private static native void nativeRemotePlayer(String id,float x,float y,float a,float score,float length);
 private static native void nativeRemovePlayer(String id);

 private GradientDrawable bubble(int fill,int stroke){GradientDrawable d=new GradientDrawable();d.setShape(GradientDrawable.OVAL);d.setColor(fill);d.setStroke(3,stroke);return d;}
 private void connectGame(){
  client=new OkHttpClient.Builder().pingInterval(15,TimeUnit.SECONDS).retryOnConnectionFailure(true).build();
  Request req=new Request.Builder().url("wss://wormate-controller.mdaliff071.workers.dev/asia?room=public").build();
  socket=client.newWebSocket(req,new WebSocketListener(){
   @Override public void onOpen(WebSocket ws,Response response){try{JSONObject p=new JSONObject();p.put("type","join");p.put("name","Player");p.put("color","#25df7b");ws.send(p.toString());runOnUiThread(()->net.setText("ONLINE · ASIA"));}catch(Exception ignored){}}
   @Override public void onMessage(WebSocket ws,String raw){try{
    JSONObject p=new JSONObject(raw);String type=p.optString("type");
    if(type.equals("roster")){joined=true;org.json.JSONArray a=p.optJSONArray("players");if(a!=null)for(int i=0;i<a.length();i++){JSONObject q=a.optJSONObject(i);if(q!=null)nativeRemotePlayer(q.optString("id"),0,0,0,0,25);}}
    else if(type.equals("player_joined")){JSONObject q=p.optJSONObject("player");if(q!=null)nativeRemotePlayer(q.optString("id"),0,0,0,0,25);}
    else if(type.equals("state")){JSONObject q=p.optJSONObject("player");if(q!=null)nativeRemotePlayer(q.optString("id"),(float)q.optDouble("x"),(float)q.optDouble("y"),(float)q.optDouble("angle"),(float)q.optDouble("score"),(float)q.optDouble("length",25));}
    else if(type.equals("player_left"))nativeRemovePlayer(p.optString("id"));
    else if(type.equals("player_dead"))nativeRemovePlayer(p.optString("id"));
   }catch(Exception ignored){}}
   @Override public void onFailure(WebSocket ws,Throwable t,Response response){joined=false;runOnUiThread(()->net.setText("OFFLINE · RECONNECTING"));ws.cancel();new android.os.Handler(getMainLooper()).postDelayed(()->{if(!isFinishing())connectGame();},3000);}
   @Override public void onClosed(WebSocket ws,int code,String reason){joined=false;}
  });
 }
 private void sendState(){if(!joined||socket==null)return;long now=System.currentTimeMillis();if(now-lastSend<70)return;lastSend=now;
  try{JSONObject player=new JSONObject();player.put("x",0);player.put("y",0);player.put("angle",0);player.put("score",(int)nativeScore());player.put("length",25);player.put("body",new org.json.JSONArray());JSONObject packet=new JSONObject();packet.put("type","state");packet.put("player",player);socket.send(packet.toString());}catch(Exception ignored){}
 }
 @Override public void onCreate(Bundle state){
  super.onCreate(state);getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);getWindow().getDecorView().setSystemUiVisibility(5894|1024|512);
  FrameLayout root=new FrameLayout(this);surface=new GLSurfaceView(this);surface.setEGLContextClientVersion(2);
  surface.setRenderer(new GLSurfaceView.Renderer(){
   public void onSurfaceCreated(GL10 gl,EGLConfig config){}
   public void onSurfaceChanged(GL10 gl,int w,int h){nativeResize(w,h);}
   public void onDrawFrame(GL10 gl){long now=System.nanoTime();float dt=last==0?.016f:(now-last)/1.0e9f;last=now;nativeFrame(dt);if((++frameCount%12)==0)runOnUiThread(()->hud.setText("SCORE  "+(int)nativeScore()));if(frameCount%4==0)sendState();}
  });surface.setRenderMode(GLSurfaceView.RENDERMODE_CONTINUOUSLY);root.addView(surface,new FrameLayout.LayoutParams(-1,-1));
  hud=new TextView(this);hud.setText("SCORE  0");hud.setTextColor(-1);hud.setTextSize(21);hud.setTypeface(Typeface.DEFAULT_BOLD);hud.setShadowLayer(5,2,2,Color.BLACK);hud.setPadding(22,14,22,14);root.addView(hud,new FrameLayout.LayoutParams(-2,-2,Gravity.TOP|Gravity.LEFT));
  net=new TextView(this);net.setText("CONNECTING · ASIA");net.setTextColor(0xff8fffc1);net.setTextSize(12);net.setPadding(22,5,22,5);FrameLayout.LayoutParams np=new FrameLayout.LayoutParams(-2,-2,Gravity.TOP|Gravity.RIGHT);root.addView(net,np);
  TextView stick=new TextView(this);stick.setText("✥");stick.setTextSize(43);stick.setTextColor(-1);stick.setGravity(Gravity.CENTER);stick.setBackground(bubble(0x88314b65,0xff91b6d8));FrameLayout.LayoutParams sp=new FrameLayout.LayoutParams(132,132,Gravity.BOTTOM|Gravity.LEFT);sp.setMargins(28,0,0,28);root.addView(stick,sp);
  stick.setOnTouchListener((v,e)->{float dx=e.getX()-v.getWidth()/2f,dy=e.getY()-v.getHeight()/2f;if(e.getAction()==1||e.getAction()==3){nativeSteer(0,0);stick.setTranslationX(0);stick.setTranslationY(0);return true;}float len=(float)Math.hypot(dx,dy),lim=43,scale=len>lim?lim/len:1;nativeSteer(len<5?0:dx/Math.max(1,len),len<5?0:dy/Math.max(1,len));stick.setTranslationX(dx*scale*.22f);stick.setTranslationY(dy*scale*.22f);return true;});
  TextView boost=new TextView(this);boost.setText("BOOST");boost.setTextSize(17);boost.setTypeface(Typeface.DEFAULT_BOLD);boost.setTextColor(-1);boost.setGravity(Gravity.CENTER);boost.setBackground(bubble(0xddf07818,0xffffd17c));FrameLayout.LayoutParams bp=new FrameLayout.LayoutParams(112,112,Gravity.BOTTOM|Gravity.RIGHT);bp.setMargins(0,0,34,38);root.addView(boost,bp);boost.setOnTouchListener((v,e)->{nativeBoost(e.getAction()!=1&&e.getAction()!=3);return true;});
  setContentView(root);connectGame();
 }
 @Override protected void onResume(){super.onResume();if(surface!=null)surface.onResume();}
 @Override protected void onPause(){if(surface!=null)surface.onPause();nativeBoost(false);nativeSteer(0,0);if(socket!=null)socket.close(1000,"background");super.onPause();}
 @Override protected void onDestroy(){if(client!=null)client.dispatcher().executorService().shutdown();super.onDestroy();}
}
