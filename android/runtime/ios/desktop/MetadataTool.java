package org.mahoyo.port;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.io.*;
import java.util.*;
/** Desktop-only adapter to upstream's pinned metadata reader. No Steam client. */
public class MetadataTool {
 public static void main(String[] a)throws Exception{
  if(a.length!=3&&a.length!=5)throw new IllegalArgumentException("resource exe output | tables exe archive.chs messages.csv metaDir");
  SteamPe pe=new SteamPe(new File(a[1]),SteamPe.SOURCE_SHA);
  if(a[0].equals("resource")&&a.length==3){Files.write(Path.of(a[2]),pe.resource("TEXT",5));return;}
  if(!a[0].equals("tables")||a.length!=5)throw new IllegalArgumentException("bad arguments");
  pe.decodeMetadataCode();Path out=Path.of(a[4]);Files.createDirectories(out);
  byte[] script=Files.readAllBytes(Path.of(a[2]));StringBuilder hash=new StringBuilder();for(byte b:java.security.MessageDigest.getInstance("SHA-256").digest(script))hash.append(String.format(Locale.ROOT,"%02x",b&255));if(!hash.toString().equals("67bff02a80cb6e75f67285085f1a15b129730adea5eaf338121af3028ada23a0"))throw new IOException("Unsupported archive script");
  Map<String,List<String>> rows=new LinkedHashMap<>();for(String line:Files.readAllLines(Path.of(a[3]),StandardCharsets.UTF_8)){String[] fields=line.split("\\t",-1);if(fields.length!=5)throw new IOException("Invalid messages");List<String> r=new ArrayList<>();for(String field:fields)r.add(new String(Base64.getDecoder().decode(field),StandardCharsets.UTF_8));if(!r.get(0).startsWith("SYSMES_")||rows.put(r.get(0),r)!=null)throw new IOException("Invalid menu key");}if(rows.size()!=375)throw new IOException("Invalid menu catalogue");
  for(var row:new SteamMetadata(pe).generate(script,rows).entrySet())Files.write(out.resolve(row.getKey()),row.getValue());
  for(int mode=3;mode<=82;mode++){if(mode>3&&mode<8)continue;Files.write(out.resolve("color"+mode+"-rgb.bin"),pe.palette(mode));}
  String[] languages={"ja","en","zh-Hans","zh-Hant"};StringBuilder table=new StringBuilder("WOHMESSAGES1\n");for(String key:new TreeSet<>(rows.keySet()))for(int i=0;i<4;i++)table.append(key).append(' ').append(languages[i]).append(" \"").append(rows.get(key).get(i+1).replace("\\","\\\\").replace("\"","\\\"")).append("\"\n");Files.writeString(out.resolve("language-messages.tsv"),table);
 }
}
