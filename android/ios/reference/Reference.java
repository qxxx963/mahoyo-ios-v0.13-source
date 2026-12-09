package org.mahoyo.port;
import java.util.Locale;
import java.nio.FloatBuffer;
public class Reference {
 public static void main(String[] args){Locale.setDefault(Locale.ROOT);
  for(int p=2;p<=48;p++){if(p==9)continue; for(long t:new long[]{0,137,9821,4294967295L})for(float y:new float[]{0,64,333.25f,1080}){WaveMesh.Spec s=new WaveMesh.Spec(p,.73f,t);float[] d=WaveMesh.delta(s,y);System.out.printf("W,%d,%d,%.9g,%d,%.9g,%.9g%n",p,t,y,s.cellHeight(),d[0],d[1]);}}
  for(int p:new int[]{2,10,18,31,36,43}){WaveMesh.Spec s=new WaveMesh.Spec(p,.65f,137);int w=640,h=271;FloatBuffer b=FloatBuffer.allocate(WaveMesh.cells(w,h,s)*24);float[] basis={-.8f,.7f,.1f,.2f,-.9f,-.6f,.1f,.9f,.6f,.8f,.9f,.2f,.5f,-.5f,.9f,.9f};int n=WaveMesh.write(b,w,h,s,basis,.1f,.2f,.9f,.9f);for(int i=0;i<n;i++){System.out.printf("M,%d,%d,%.9g,%.9g,%.9g,%.9g%n",p,i,b.get(),b.get(),b.get(),b.get());}}
  for(int period:new int[]{50,100,150}){NoiseClock<String> c=new NoiseClock<>();for(long t:new long[]{0,0,1,25,49,50,51,75,100,151,301,301,799,800,900,2147483648L,2147483650L,4294967296L,4294967400L}){NoiseClock.Frame<String> f=c.sample(new NoiseClock.Spec("t",1,period,t),()->"source");System.out.printf("N,%d,%d,%d,%d%n",period,t,f.serial,f.orientation);}}
 }
}
