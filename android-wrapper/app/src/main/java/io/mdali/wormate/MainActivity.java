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
import android.view.View;
import android.graphics.drawable.GradientDrawable;
import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

public final class MainActivity extends Activity {
    static { System.loadLibrary("wormate"); }
    private GLSurfaceView surface;
    private TextView hud;
    private long last;
    private int frameCount;
    private static native void nativeResize(int w,int h);
    private static native void nativeFrame(float dt);
    private static native void nativeSteer(float x,float y);
    private static native void nativeBoost(boolean on);
    private static native float nativeScore();

    private GradientDrawable bubble(int fill,int stroke,int radius) {
        GradientDrawable d=new GradientDrawable();
        d.setShape(GradientDrawable.OVAL); d.setColor(fill);
        d.setStroke(3,stroke); return d;
    }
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
                last=now; nativeFrame(dt);
                if((++frameCount%12)==0)runOnUiThread(()->hud.setText("SCORE  "+(int)nativeScore()));
            }
        });
        surface.setRenderMode(GLSurfaceView.RENDERMODE_CONTINUOUSLY);
        root.addView(surface,new FrameLayout.LayoutParams(-1,-1));
        hud=new TextView(this); hud.setText("SCORE  0"); hud.setTextColor(Color.WHITE);
        hud.setTextSize(21); hud.setTypeface(Typeface.DEFAULT_BOLD);
        hud.setShadowLayer(5,2,2,Color.BLACK); hud.setPadding(22,14,22,14);
        root.addView(hud,new FrameLayout.LayoutParams(-2,-2,Gravity.TOP|Gravity.LEFT));

        // Visible, touch-operable joystick overlay.
        TextView stick=new TextView(this); stick.setText("✥"); stick.setTextSize(43);
        stick.setTextColor(Color.WHITE); stick.setGravity(Gravity.CENTER);
        stick.setBackground(bubble(0x88314b65,0xff91b6d8,0));
        FrameLayout.LayoutParams sp=new FrameLayout.LayoutParams(132,132,Gravity.BOTTOM|Gravity.LEFT);
        sp.setMargins(28,0,0,28); root.addView(stick,sp);
        stick.setOnTouchListener((v,e)->{
            float cx=v.getWidth()/2f,cy=v.getHeight()/2f;
            if(e.getAction()==MotionEvent.ACTION_UP||e.getAction()==MotionEvent.ACTION_CANCEL){
                nativeSteer(0,0); stick.setTranslationX(0); stick.setTranslationY(0); return true;
            }
            float dx=e.getX()-cx,dy=e.getY()-cy;
            float len=(float)Math.hypot(dx,dy),limit=43f;
            float scale=len>limit?limit/len:1f;
            nativeSteer(len<5?0:dx/Math.max(1,len),len<5?0:dy/Math.max(1,len));
            stick.setTranslationX(dx*scale*.22f); stick.setTranslationY(dy*scale*.22f);
            return true;
        });

        TextView boost=new TextView(this); boost.setText("BOOST"); boost.setTextSize(17);
        boost.setTypeface(Typeface.DEFAULT_BOLD); boost.setTextColor(Color.WHITE);
        boost.setGravity(Gravity.CENTER); boost.setBackground(bubble(0xddf07818,0xffffd17c,0));
        FrameLayout.LayoutParams bp=new FrameLayout.LayoutParams(112,112,Gravity.BOTTOM|Gravity.RIGHT);
        bp.setMargins(0,0,34,38); root.addView(boost,bp);
        boost.setOnTouchListener((v,e)->{
            boolean down=e.getAction()!=MotionEvent.ACTION_UP&&e.getAction()!=MotionEvent.ACTION_CANCEL;
            nativeBoost(down); return true;
        });
        setContentView(root);
    }
    @Override protected void onResume(){super.onResume();if(surface!=null)surface.onResume();}
    @Override protected void onPause(){if(surface!=null)surface.onPause();nativeBoost(false);nativeSteer(0,0);super.onPause();}
}
