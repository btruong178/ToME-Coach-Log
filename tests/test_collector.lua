-- Collector smoke/contract test using synthetic combat data.
local source="tome-coach-log/data/collector.lua"
local collector=assert(loadfile(source))()
core={fov={distance=function(x,y,xx,yy)return math.sqrt((x-xx)^2+(y-yy)^2) end}}
local player={name="Fixture",uid=1,level=7,x=1,y=1,life=220,max_life=270,stamina=100,max_stamina=138,descriptor={subrace="Cornac",subclass="Berserker"},
  talents={T_HEAL=2,T_ATTACK=4},talents_cd={T_ATTACK=3},talents_def={T_HEAL={name="Heal",mode="activated",type={"technique/test"}},T_ATTACK={name="Attack",mode="activated",type={"technique/test"},range=1}},
  tmp={EFF_CONFUSED={dur=3,power=50}},tempeffect_def={EFF_CONFUSED={name="CONFUSED",desc="Confusion",type="mental",status="detrimental"}},
  resources_def={{short_name="stamina",getFunction="getStamina",getMinFunction="getMinStamina",getMaxFunction="getMaxStamina"}}}
function player:getStamina()return self.stamina end
function player:getMinStamina()return 0 end
function player:getMaxStamina()return self.max_stamina end
function player:getTalentLevel(id)return self.talents[id] end
function player:getTalentRange(t)return t.range or 1 end
function player:canSee() error("collector must not call canSee") end
local enemy={name="Visible enemy",uid=2,x=2,y=1,life=70,max_life=90,talents={T_BOLT=3},talents_def={T_BOLT={name="Bolt",mode="activated"}},talents_cd={T_BOLT=5},reactionToward=function()return -100 end}
local hidden={name="Hidden enemy",uid=3,x=3,y=1,life=50,max_life=50,stealth=5}
local distant={name="Unseen enemy",uid=4,x=4,y=1}
local pet={name="Pet",uid=5,x=1,y=2,life=40,max_life=40,summon_time=5,summoner=player,reactionToward=function()return 100 end}
local w=10
local cells={[11]=player,[12]=enemy,[13]=hidden,[14]=distant,[21]=pet}
local visible_cells={}
for k,v in pairs(cells)do if v~=distant then visible_cells[k]=1 end end
local map=setmetatable({w=w,h=100,TERRAIN=1,ACTOR=2,finished=true,seens=setmetatable(visible_cells,{__call=function(t,x,y)return t[x+y*w]end}),effects={{duration=3,damtype="FIRE",dam=22,grids={[enemy.x]={[enemy.y]=true},[distant.x]={[distant.y]=true}}}}},{__call=function(_,x,y,layer)
  if layer==1 then return {name="floor"} end
  return cells[x+y*w]
end})
local g={player=player,level={map=map,level=2},zone={name="Ruins of Kor'Pul",short_name="ruins-kor-pul"},turn=49965,uiset={logdisplay={getLines=function()return {"Enemy hit player for 12 damage.","Player is confused."}end}}}
local snap=collector.capture(g)
assert(snap.player.name==player.name)
assert(snap.player.life==player.life)
assert(snap.player.resources.stamina.value==player.stamina)
assert(#snap.actors==2 and snap.actors[1].uid==2 and snap.actors[2].uid==5)
assert(snap.actors[1].talents[1].cooldown_remaining==5)
assert(snap.player.effects[1].duration==3)
assert(#snap.map.hazards[1].visible_cells==1)
assert(#snap.recent_log==2)
assert(not collector.visible(player,hidden))
assert(player.talents_cd.T_ATTACK==3 and player.tmp.EFF_CONFUSED.dur==3)
assert(collector.capture({})==nil)
print("PASS: visible actors, resources, talents, effects, hazards, log and read-only collection")
