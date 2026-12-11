package com.shadowcheat.sapsanescape

import android.app.Activity
import android.os.Bundle
import android.graphics.*
import android.view.*
import kotlin.math.*

class MainActivity : Activity() {
 override fun onCreate(savedInstanceState: Bundle?) { super.onCreate(savedInstanceState); window.decorView.systemUiVisibility=5894 or 1024 or 512; setContentView(GameView(this)) }
}
private class GameView(context: android.content.Context) : View(context) {
 private enum class Scene { FLAT, STATION, TRAIN, FOREST, BUNKER, DEAD }
 private var scene=Scene.FLAT
 private val paint=Paint(Paint.ANTI_ALIAS_FLAG)
 private val hit=linkedMapOf<String,RectF>()
 private var trainSpeed=0f
 private var pantograph=1f
 private var shaking=false
 private var rope=false
 private var tb=-.18f
 private var wagon=1
 private var playerX=.18f
 private var bunkerX=.65f
 private var mask=false
 private var maskHand=false
 private var slider=RectF()
 private var drag=false
 private var last=System.currentTimeMillis()
 private var scenery=0f
 private var hint=""

 override fun onDraw(c:Canvas) {
  val w=width.toFloat(); val h=height.toFloat()
  val now=System.currentTimeMillis(); val dt=((now-last)/1000f).coerceIn(0f,.05f);last=now
  if(scene==Scene.TRAIN) {
   if(trainSpeed>0f) scenery=(scenery+dt*(trainSpeed/40f).coerceAtMost(35f))%1000f
   tb=(tb+dt*(if(trainSpeed>0f) .012f else .045f)).coerceAtMost(.94f)
   if(shaking) pantograph=.82f+sin(now/100.0).toFloat()*.12f
   if(tb>.93f) scene=Scene.DEAD
  }
  c.drawColor(Color.rgb(13,20,30));hit.clear()
  when(scene) {
   Scene.FLAT->flat(c,w,h)
   Scene.STATION->station(c,w,h)
   Scene.TRAIN->train(c,w,h)
   Scene.FOREST->forest(c,w,h)
   Scene.BUNKER->bunker(c,w,h)
   Scene.DEAD->dead(c,w,h)
  }
  if(scene!=Scene.DEAD) hud(c,w,h)
  postInvalidateDelayed(16)
 }
 private fun box(c:Canvas,x:Float,y:Float,w:Float,h:Float,color:Int,r:Float=5f) { paint.color=color;paint.style=Paint.Style.FILL;c.drawRoundRect(x,y,x+w,y+h,r,r,paint) }
 private fun label(c:Canvas,s:String,x:Float,y:Float,size:Float=18f,color:Int=Color.WHITE) { paint.color=color;paint.textSize=size;paint.typeface=Typeface.create("sans-serif",Typeface.BOLD);c.drawText(s,x,y,paint) }
 private fun btn(c:Canvas,id:String,s:String,x:Float,y:Float,w:Float,h:Float) {
  val r=RectF(x,y,x+w,y+h);hit[id]=r;box(c,x,y,w,h,Color.rgb(24,43,61),11f)
  paint.color=Color.rgb(65,160,220);paint.style=Paint.Style.STROKE;paint.strokeWidth=2f;c.drawRoundRect(r,11f,11f,paint);paint.style=Paint.Style.FILL
  paint.color=Color.WHITE;paint.textSize=14f;paint.typeface=Typeface.DEFAULT_BOLD;c.drawText(s,x+(w-paint.measureText(s))/2,y+h/2+5,paint)
 }
 private fun human(c:Canvas,x:Float,y:Float,s:Float=1f) {
  paint.color=Color.rgb(230,185,145);c.drawCircle(x,y-34*s,10*s,paint)
  box(c,x-11*s,y-24*s,22*s,30*s,Color.rgb(36,68,106),4f)
  paint.color=Color.rgb(25,28,34);paint.strokeWidth=5*s;c.drawLine(x-5*s,y+5*s,x-12*s,y+23*s,paint);c.drawLine(x+5*s,y+5*s,x+12*s,y+23*s,paint)
  paint.color=Color.rgb(230,185,145);paint.strokeWidth=4*s;c.drawLine(x-9*s,y-17*s,x-22*s,y-2*s,paint);c.drawLine(x+9*s,y-17*s,x+22*s,y-2*s,paint)
 }
 private fun flat(c:Canvas,w:Float,h:Float) {
  c.drawColor(Color.rgb(49,56,69));box(c,0f,h*.72f,w,h*.28f,Color.rgb(100,84,72),0f)
  box(c,w*.08f,h*.12f,w*.84f,h*.58f,Color.rgb(185,190,194))
  box(c,w*.13f,h*.19f,w*.2f,h*.24f,Color.rgb(80,145,180));box(c,w*.43f,h*.19f,w*.2f,h*.24f,Color.rgb(80,145,180))
  box(c,w*.76f,h*.28f,w*.12f,h*.42f,Color.rgb(94,63,45))
  human(c,w*.55f,h*.76f,1.1f);label(c,"КВАРТИРА",25f,38f,22f)
  btn(c,"exit","Выйти к вокзалу",w*.68f,h*.79f,w*.25f,50f)
 }
 private fun trainBody(c:Canvas,x:Float,y:Float,w:Float,h:Float) {
  box(c,x,y,w,h,Color.rgb(220,224,226),17f);box(c,x+12,y+9,w-24,h*.26f,Color.rgb(20,65,91),8f)
  for(i in 0..7) box(c,x+25+i*(w-58)/8,y+12,30f,h*.17f,Color.rgb(90,153,180),3f)
  box(c,x+4,y+h*.68f,w-8,h*.14f,Color.rgb(181,25,38),3f)
  box(c,x+20,y+h-4,w-40,5f,Color.DKGRAY,2f)
 }
 private fun station(c:Canvas,w:Float,h:Float) {
  c.drawColor(Color.rgb(104,155,190));box(c,0f,h*.72f,w,h*.28f,Color.rgb(67,73,78),0f)
  for(i in 0..8) box(c,i*w/8,h*.2f,5f,h*.53f,Color.rgb(65,76,82),0f)
  trainBody(c,w*.27f,h*.48f,w*.68f,h*.27f);box(c,w*.24f,h*.72f,28f,h*.18f,Color.LTGRAY)
  human(c,w*.14f,h*.75f);label(c,"ВОКЗАЛ • ПЛАТФОРМА",25f,35f,21f)
  btn(c,"left","◀",20f,h*.82f,60f,48f);btn(c,"right","▶",90f,h*.82f,60f,48f)
  btn(c,"climb","Залезть на Сапсан",w*.68f,h*.81f,w*.25f,48f)
 }
 private fun train(c:Canvas,w:Float,h:Float) {
  c.drawColor(Color.rgb(95,147,174));box(c,0f,h*.72f,w,h*.28f,Color.rgb(42,47,51),0f)
  for(i in 0..14) { val x=((i*103f-scenery*9)% (w+100)+w+100)%(w+100);box(c,x,h*.2f,8f,h*.53f,Color.rgb(38,83,49),0f);paint.color=Color.rgb(32,101,49);c.drawCircle(x+4,h*.2f,34f,paint) }
  trainBody(c,w*.08f,h*.42f,w*.84f,h*.38f)
  val px=w*.5f;val py=h*.42f;val top=py-70*pantograph
  paint.color=Color.DKGRAY;paint.strokeWidth=7f;c.drawLine(px-55,py,px-22,top,paint);c.drawLine(px-22,top,px+24,top,paint);c.drawLine(px+24,top,px+55,py,paint)
  box(c,px-65,top-5,130f,7f,Color.rgb(35,40,44),3f);human(c,w*.52f,h*.41f,.75f)
  label(c,"ВАГОН "+wagon+" / 3",25f,36f,20f)
  btn(c,"down","Опустить пантограф",w*.02f,h*.77f,w*.23f,43f)
  btn(c,"rope",if (rope) "Верёвка закреплена" else "Привязать верёвку",w*.27f,h*.77f,w*.22f,43f)
  btn(c,"shake",if (shaking) "Перестать шатать" else "Шатать",w*.51f,h*.77f,w*.16f,43f)
  btn(c,"off","Слезть",w*.69f,h*.77f,w*.12f,43f)
  btn(c,"forest","Убежать в лес",w*.83f,h*.77f,w*.16f,43f)
  btn(c,"wagon","Другой вагон",w*.39f,h*.87f,w*.2f,38f)
  label(c,"ТБ: "+(tb*100).toInt()+"%",w*.81f,35f,17f,Color.rgb(255,210,90))
 }
 private fun forest(c:Canvas,w:Float,h:Float) {
  c.drawColor(Color.rgb(23,66,42));box(c,0f,h*.72f,w,h*.28f,Color.rgb(76,75,48),0f)
  for(i in 0..20) { val x=((i*91f+scenery*2)%(w+90));paint.color=Color.rgb(20,48,30);c.drawCircle(x,h*.35f,34f,paint);box(c,x-5,h*.35f,10f,h*.4f,Color.rgb(75,55,35),0f) }
  box(c,w*bunkerX,h*.55f,100f,110f,Color.rgb(94,103,105),3f);box(c,w*bunkerX+25,h*.65f,50f,50f,Color.rgb(30,35,38),2f)
  human(c,w*playerX,h*.78f);label(c,"ЛЕС • ИЩИ БОМБОУБЕЖИЩЕ",20f,32f,19f)
  btn(c,"fl","◀",20f,h*.82f,65f,48f);btn(c,"fr","▶",95f,h*.82f,65f,48f)
  if(abs(playerX-bunkerX)<.14f) btn(c,"enter","Войти в бункер",w*.72f,h*.82f,w*.24f,48f)
  btn(c,"trainback","К вокзалу",w*.78f,20f,w*.18f,42f)
 }
 private fun bunker(c:Canvas,w:Float,h:Float) {
  c.drawColor(Color.rgb(48,52,55));box(c,0f,h*.78f,w,h*.22f,Color.rgb(30,31,32),0f)
  box(c,w*.15f,h*.12f,w*.7f,h*.65f,Color.rgb(88,91,92),4f);box(c,w*.42f,h*.35f,90f,150f,Color.rgb(25,29,30),3f)
  box(c,w*.68f,h*.57f,45f,35f,Color.rgb(45,75,50),5f);label(c,"БОМБОУБЕЖИЩЕ",25f,35f,22f)
  label(c,if (mask) "ПРОТИВОГАЗ: ЕСТЬ" else "ПРОТИВОГАЗ НА ПОЛКЕ",w*.62f,h*.53f,14f)
  btn(c,"take",if (mask) "Противогаз взят" else "Взять противогаз",w*.68f,h*.8f,w*.27f,42f)
  if(mask) btn(c,"hand",if (maskHand) "Убрать из руки" else "Взять в руку",w*.38f,h*.8f,w*.25f,42f)
  if(maskHand) btn(c,"wear","Надеть",w*.1f,h*.8f,w*.2f,42f)
  btn(c,"out","Выйти",20f,20f,110f,42f)
 }
 private fun hud(c:Canvas,w:Float,h:Float) {
  if(scene==Scene.TRAIN) {
   label(c,"СКОРОСТЬ: "+trainSpeed.toLong()+" км/ч",w*.03f,h*.14f,18f)
   slider=RectF(w*.28f,h*.1f,w*.72f,h*.15f);box(c,slider.left,slider.centerY()-4,slider.width(),8f,Color.GRAY,4f)
   box(c,slider.left,slider.centerY()-8,slider.width()*(trainSpeed/10000000f),16f,Color.rgb(65,180,240),8f)
   label(c,"1",slider.left,h*.19f,12f);label(c,"10 000 000",slider.right-100,h*.19f,12f)
  }
 }
 private fun dead(c:Canvas,w:Float,h:Float) {
  c.drawColor(Color.rgb(28,12,17));label(c,"ТБ ПОЙМАЛ ТЕБЯ",w*.32f,h*.35f,34f,Color.rgb(255,80,80))
  label(c,"ИГРА ОКОНЧЕНА",w*.39f,h*.45f,22f);btn(c,"restart","НАЧАТЬ ЗАНОВО",w*.38f,h*.58f,w*.24f,58f)
 }
 private fun reset() { scene=Scene.FLAT;trainSpeed=0f;tb=-.18f;playerX=.18f;wagon=1;pantograph=1f;rope=false;shaking=false;mask=false;maskHand=false }
 override fun onTouchEvent(e:MotionEvent):Boolean {
  val x=e.x;val y=e.y
  if(scene==Scene.TRAIN && e.action==MotionEvent.ACTION_DOWN && slider.contains(x,y)) { drag=true;setSpeed(x);return true }
  if(drag && (e.action==MotionEvent.ACTION_MOVE||e.action==MotionEvent.ACTION_UP)) { setSpeed(x);if(e.action==MotionEvent.ACTION_UP)drag=false;return true }
  if(e.action==MotionEvent.ACTION_DOWN && scene==Scene.TRAIN && hit["down"]?.contains(x,y)==true) { pantograph=0f;return true }
  if(e.action==MotionEvent.ACTION_UP) {
   val key=hit.entries.firstOrNull{it.value.contains(x,y)}?.key ?: return true
   when(key) {
    "exit"->scene=Scene.STATION
    "climb"->{scene=Scene.TRAIN;trainSpeed=0f;tb=-.18f}
    "left"->playerX=(playerX-.05f).coerceAtLeast(.02f)
    "right"->playerX=(playerX+.05f).coerceAtMost(.95f)
    "down"->pantograph=0f
    "rope"->rope=true
    "shake"->shaking=!shaking
    "off"->{if(trainSpeed==0f)scene=Scene.STATION}
    "forest"->{scene=Scene.FOREST;playerX=.2f;bunkerX=.35f+Math.random().toFloat()*.5f}
    "wagon"->wagon=if(wagon==3)1 else wagon+1
    "fl"->playerX=(playerX-.04f).coerceAtLeast(.02f)
    "fr"->playerX=(playerX+.04f).coerceAtMost(.95f)
    "enter"->scene=Scene.BUNKER
    "take"->mask=true
    "hand"->maskHand=!maskHand
    "wear"->{maskHand=false;hint="Противогаз надет"}
    "out"->scene=Scene.FOREST
    "trainback"->scene=Scene.STATION
    "restart"->reset()
   }
   invalidate();return true
  }
  return true
 }
 private fun setSpeed(x:Float) { val t=((x-slider.left)/slider.width()).coerceIn(0f,1f);trainSpeed=1f+t*t*t*9999999f }
}
