package io.mdali.wormate;

import android.app.Activity;
import android.os.Bundle;
import android.opengl.GLSurfaceView;
import android.view.MotionEvent;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;
import android.graphics.Color;
import android.view.Gravity;
import android.graphics.Typeface;
import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

public final class MainActivity extends Activity {
    static { System.loadLibrary("wormate"); }
    private GLSurfaceView surface;
    private TextView hud;
    private float downX, downY;
    private long last;
    private int frameCount;
    private static native void nativeResize(int w,int h);
    private static native void nativeFrame(float dt);
    private static native void nativeSteer(float x,float y);
    private static native void nativeBoost(boolean on);
    private static native float nativeScore();

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        getWindow().getDecorView().setSystemUiVisibility(5894|1024|512);
        FrameLayout root=new FrameLayout(this);
        surface=new GLSurfaceView(this);
        surface.setEGLContextClientVersion(2);
        surface.setRenderer(new GLSurfaceView.Renderer(){
            public void onSurfaceCreated(GL10 gl,EGLConfig config){}
            public void onSurfaceChanged(GL10 gl,int w,int h){nativeResize(w,h);}
            public void onDrawFrame(GL10 gl){
                long now=System.nanoTime();
                float dt=last==0?0.016f:(now-last)/1.0e9f;
                last=now;nativeFrame(dt);
                if((++frameCount%12)==0)runOnUiThread(()->hud.setText("SCORE  "+(int)nativeScore()));
            }
        });
        surface.setRenderMode(GLSurfaceView.RENDERMODE_CONTINUOUSLY);
        root.addView(surface,new FrameLayout.LayoutParams(-1,-1));
        hud=new TextView(this);hud.setText("SCORE  0");hud.setTextColor(Color.WHITE);hud.setTextSize(17);
        hud.setTypeface(Typeface.DEFAULT_BOLD);hud.setPadding(24,18,24,18);
        FrameLayout.LayoutParams hp=new FrameLayout.LayoutParams(-2,-2,Gravity.TOP|Gravity.LEFT);root.addView(hud,hp);
        surface.setOnTouchListener((v,e)->{
            float x=e.getX(),y=e.getY();
            if(e.getAction()==MotionEvent.ACTION_DOWN){
                downX=x;downY=y;
                if(x>getResources().getDisplayMetrics().widthPixels*.72f)nativeBoost(true);
                else nativeSteer(0,0);
                return true;
            }
            if(e.getAction()==MotionEvent.ACTION_MOVE){
                float dx=x-downX,dy=y-downY;float len=(float)Math.hypot(dx,dy);
                if(downX<getResources().getDisplayMetrics().widthPixels*.55f)
                    nativeSteer(len<8?0:dx/Math.max(1,len),len<8?0:dy/Math.max(1,len));
                return true;
            }
            if(e.getAction()==MotionEvent.ACTION_UP||e.getAction()==MotionEvent.ACTION_CANCEL){
                nativeSteer(0,0);nativeBoost(false);return true;
            }
            return true;
        });
        setContentView(root);
    }
    @Override protected void onResume(){super.onResume();if(surface!=null)surface.onResume();}
    @Override protected void onPause(){if(surface!=null)surface.onPause();super.onPause();}
}
