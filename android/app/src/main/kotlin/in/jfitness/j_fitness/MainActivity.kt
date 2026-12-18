package `in`.jfitness.j_fitness
import android.app.*
import android.content.*
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.*
import java.util.Calendar

class MainActivity : FlutterActivity() {
 private var pending:MethodChannel.Result?=null
 private val files by lazy {getSharedPreferences("workbook",0)}
 private val workers=java.util.concurrent.Executors.newSingleThreadExecutor()
 private fun background(r:MethodChannel.Result, job:()->Any?){
 workers.execute{
 try{val value=job();runOnUiThread{r.success(value)}}
 catch(e:Exception){runOnUiThread{r.error("file",e.message,null)}}
 }}
 private fun verify(value:String):Boolean{
 fun decode(s:String)=s.chunked(2).map{it.toInt(16).toByte()}.toByteArray()
 val salt=decode(BuildConfig.LOGIN_SALT)
 val expected=decode(BuildConfig.LOGIN_VERIFIER)
 if(value.isEmpty())return false
 val key=if(Build.VERSION.SDK_INT>=26){
 val spec=javax.crypto.spec.PBEKeySpec(value.toCharArray(),salt,600000,256)
 javax.crypto.SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
 }else{
 val mac=javax.crypto.Mac.getInstance("HmacSHA256")
 mac.init(javax.crypto.spec.SecretKeySpec(value.toByteArray(),"HmacSHA256"))
 var u=mac.doFinal(salt+byteArrayOf(0,0,0,1))
 val out=u.clone()
 repeat(599999){u=mac.doFinal(u);for(j in out.indices)out[j]=(out[j].toInt() xor u[j].toInt()).toByte()}
 out}
 return java.security.MessageDigest.isEqual(key,expected)
 }
 override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
 if(requestCode !in 6120..6122){super.onActivityResult(requestCode,resultCode,data);return}
 val r=pending?:return
 pending=null
 val uri=data?.data
 if(resultCode!=RESULT_OK||uri==null){r.success(null);return}
 if(requestCode==6121){
 background(r){
 contentResolver.openInputStream(uri)!!.use{input->
 val out=java.io.ByteArrayOutputStream()
 val buf=ByteArray(32768)
 while(true){val n=input.read(buf);if(n<0)break;require(out.size()+n<=64000000);out.write(buf,0,n)}
 out.toByteArray()
 }}
 }else{
 try{
 if(requestCode==6120){
 contentResolver.takePersistableUriPermission(uri,Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
 files.edit().putString("uri",uri.toString()).apply()
 }
 r.success(uri.toString())
 }catch(e:Exception){r.error("access","Select a writable Drive location",null)}
 }}

 lateinit var bridge:MethodChannel
 override fun configureFlutterEngine(engine:FlutterEngine){
 super.configureFlutterEngine(engine)
 bridge=MethodChannel(engine.dartExecutor.binaryMessenger,"garden")
 bridge.setMethodCallHandler { call,r ->
 try {
 when(call.method){
 "login" -> background(r){verify(call.arguments as String)}
 "linked" -> r.success(files.contains("uri"))
 "unlink" -> {files.edit().clear().apply();r.success(null)}
 "connect","restore","export" -> {
 check(pending==null)
 val code=when(call.method){"connect"->6120;"restore"->6121;else->6122}
 val pick=Intent(if(code==6121)Intent.ACTION_OPEN_DOCUMENT else Intent.ACTION_CREATE_DOCUMENT).apply{
 addCategory(Intent.CATEGORY_OPENABLE)
 type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
 if(code!=6121)putExtra(Intent.EXTRA_TITLE,call.arguments as String)
 addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
 }
 startActivityForResult(pick,code)
 pending=r
 }
 "writeBook" -> {
 val destination=call.argument<String>("uri")?:files.getString("uri",null)
 val bytes=call.argument<ByteArray>("bytes")!!
 background(r){
 val local=android.util.AtomicFile(java.io.File(filesDir,"Jayesh.xlsx"))
 val stream=local.startWrite()
 try{stream.write(bytes);local.finishWrite(stream)}catch(e:Exception){local.failWrite(stream);throw e}
 if(destination!=null)contentResolver.openOutputStream(android.net.Uri.parse(destination),"wt")!!.use{it.write(bytes)}
 true
 }
 }
 "open" -> {r.success(intent.getStringExtra("task"));intent.removeExtra("task")}
 "permission" -> {
 if(Build.VERSION.SDK_INT>=33) requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"),42)
 r.success(null)}
 "enabled" -> r.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
 "load","save" -> {
 val db=openOrCreateDatabase("garden.db",0,null)
 db.execSQL("CREATE TABLE IF NOT EXISTS garden(id INTEGER PRIMARY KEY, data TEXT)")
 if(call.method=="save"){
 db.execSQL("INSERT OR REPLACE INTO garden VALUES(1,?)",arrayOf(call.arguments as String))
 r.success(null)
 }else db.rawQuery("SELECT data FROM garden",null).use{r.success(if(it.moveToFirst())it.getString(0) else null)}
 db.close()
 }
 "schedule" -> {
 val p=getSharedPreferences("alarms",0)
 val next=call.arguments as String
 if(next!=p.getString("list","[]")){
 Reminder().plan(this,true)
 p.edit().putString("list",next).apply()
 Reminder().plan(this,false)}
 r.success(null)}
 else -> r.notImplemented()
 }
 }catch(e:Exception){r.error("android",e.message,null)}
 }
 }
 override fun onNewIntent(i:Intent){super.onNewIntent(i); i.getStringExtra("task")?.let{bridge.invokeMethod("task",it)}}
}
class Reminder:BroadcastReceiver(){
 fun plan(c:Context,cancel:Boolean,only:String?=null){
 val a=c.getSystemService(AlarmManager::class.java)
 val rows=JSONArray(c.getSharedPreferences("alarms",0).getString("list","[]"))
 for(k in 0 until rows.length()){
 val t=rows.getJSONObject(k)
 val id=t.getString("id")
 if(only!=null && id!=only)continue
 val pi=PendingIntent.getBroadcast(c,id.hashCode(),Intent(c,Reminder::class.java).putExtra("id",id).putExtra("title",t.getString("name")),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
 if(cancel){a.cancel(pi);continue}
 val m=t.getInt("time")
 val d=Calendar.getInstance().apply{set(Calendar.HOUR_OF_DAY,m/60);set(Calendar.MINUTE,m%60);set(Calendar.SECOND,0);set(Calendar.MILLISECOND,0)}
 if(d.timeInMillis<=System.currentTimeMillis()) d.add(Calendar.DATE,1)
 val routineDate=d.clone() as Calendar
 if(m<240) routineDate.add(Calendar.DATE,-1)
 if(t.optString("skip")==java.text.SimpleDateFormat("yyyy-MM-dd",java.util.Locale.US).format(routineDate.time)) d.add(Calendar.DATE,1)
 val snooze=t.optLong("later")
 a.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,if(snooze>System.currentTimeMillis())snooze else d.timeInMillis,pi)
 }}
 override fun onReceive(c:Context,i:Intent){
 val id=i.getStringExtra("id")
 plan(c,false,id)
 if(id==null)return
 val n=c.getSystemService(NotificationManager::class.java)
 if(Build.VERSION.SDK_INT>=26)n.createNotificationChannel(NotificationChannel("routine","Daily routine",NotificationManager.IMPORTANCE_HIGH))
 val open=PendingIntent.getActivity(c,id.hashCode(),Intent(c,MainActivity::class.java).putExtra("task",id).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
 val b=if(Build.VERSION.SDK_INT>=26)Notification.Builder(c,"routine") else Notification.Builder(c)
 if(n.areNotificationsEnabled())n.notify(id.hashCode(),b.setContentTitle(i.getStringExtra("title")).setContentText("Tap to report progress or postpone").setSmallIcon(android.R.drawable.ic_popup_reminder).setContentIntent(open).setAutoCancel(true).build())
 }}
