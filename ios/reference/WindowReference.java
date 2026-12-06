package org.mahoyo.port;
public final class WindowReference {
 public static void main(String[] args){
  int k=0;for(int[] r:new int[][]{{0,0,1920,1080,0},{806,0,308,1080,94},{-10,20,480,320,20},{5,6,18,16,35},{0,0,1920,480,10},{0,0,320,1080,32},{10,20,1920,1080,256},{5,-8,50,200,300},{0,0,2048,1500,0},{0,0,1920,600,40},{1,2,123,234,64},{1,2,123,234,128}}){
   for(int mode=0;mode<=5;mode++){
    WindowMask.Spec s=new WindowMask.Spec(r[0],r[1],r[2],r[3],r[4],mode);float[] c=s.center();
    System.out.printf("G,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%s,%s,%s,%s%n",k++,r[0],r[1],r[2],r[3],r[4],mode,s.atlas,s.color,s.patches(0).size(),c[0],c[1],c[2],c[3]);
    for(int pass=0;pass<2;pass++){var patches=s.patches(pass);for(int i=0;i<patches.size();i++){var p=patches.get(i);System.out.printf("P,%d,%d,%d",k-1,pass,i);for(float v:p.destination)System.out.print(","+v);for(float v:p.source)System.out.print(","+v);System.out.println();}}
   }
  }
  for(int i=0;i<=512;i++){double a=(double)i/512;System.out.println("O,"+a+","+WindowMask.childOpacity(a));}
  for(int f:new int[]{85,120})for(int a:new int[]{0,1,63,127,128,191,254,255})for(int x:new int[]{0,1,2,3,4,64,127,255})for(int y:new int[]{0,64,128,255})for(int z:new int[]{0,1,127,255}){
    float d=x/255f,s=y/255f,sa=z/255f;float[] out=NoiseSpecial.final28(new float[]{d,d,d,1},new float[]{s,s,s,sa},a,f,0);System.out.println("F,"+f+","+a+","+d+","+s+","+sa+","+out[0]);
  }
  for(int x=1386;x<=1441;x++)for(int m=0;m<=1;m++)for(int n:new int[]{0,127,255})for(int n2:new int[]{0,96,255})for(int a:new int[]{0,128,255}){
    float ma=a/255f,n0=n/255f,b=n2/255f;float[] out=NoiseSpecial.prepass(85,m,ma,n0,b,x);System.out.println("N,"+x+","+m+","+ma+","+n0+","+b+","+out[0]+","+out[1]);
  }
 }
}
