-- Collect a read-only tactical snapshot for Coach Log.
local M = {}
local function array() return {} end
local function method(o, name, ...)
  if not o or type(o[name]) ~= "function" then return nil end
  local ok, value = pcall(o[name], o, ...)
  if ok then return value end
end
local function primitive(v)
  local t = type(v)
  if t == "number" or t == "boolean" or t == "string" then return v end
end
local function text(v)
  if v == nil then return nil end
  return tostring(v):gsub("#[^#]+#", "")
end
local function pick(o, keys)
  local p = {}
  if o then for _,k in ipairs(keys) do p[k] = primitive(o[k]) end end
  return p
end
local function values(t, depth)
  local out = {}
  if type(t) ~= "table" then return out end
  for k,v in pairs(t) do
    local kt=type(k)
    if (kt == "string" or kt == "number") and not tostring(k):match("^__") then
      if primitive(v) ~= nil then out[tostring(k)] = v
      elseif type(v)=="table" and depth > 0 and not v.__CLASSNAME then
        out[tostring(k)] = values(v,depth-1)
      end
    end
  end
  return out
end
local function stats(a)
  local out = pick(a, {"life","max_life","die_at","life_regen","healing_factor","global_speed","combat_physspeed","combat_spellspeed","combat_mindspeed","movement_speed","combat_armor","combat_armor_hardiness","combat_def","combat_atk","combat_apr","combat_physcrit","combat_spellcrit","combat_mindcrit","crit_power","stun_immune","pin_immune","confusion_immune","blind_immune","silence_immune","disarm_immune","fear_immune","knockback_immune","teleport_immune","confused","stunned","dazed","pinned","blind","silence","disarmed","sleep","no_healing","invulnerable","unstoppable"})
  for _,m in ipairs({"getStr","getDex","getCon","getMag","getWil","getCun","combatArmor","combatDefense","combatAttack","combatAPR","combatPhysicalpower","combatSpellpower","combatMindpower","combatPhysicalResist","combatSpellResist","combatMentalResist","combatMovementSpeed","combatFatigue","combatCritPower"}) do
    out[m] = primitive(method(a,m))
  end
  out.resists=values(a.resists,0)
  out.effective_resists={}
  for _,kind in ipairs({"PHYSICAL","FIRE","COLD","LIGHTNING","ACID","NATURE","BLIGHT","DARKNESS","LIGHT","MIND","ARCANE","TEMPORAL"}) do
    out.effective_resists[kind]=primitive(method(a,"combatGetResist",kind))
  end
  out.resists_pen=values(a.resists_pen,0)
  out.inc_damage=values(a.inc_damage,0)
  out.damage_affinity=values(a.damage_affinity,0)
  return out
end
local function resources(a)
  local out={}
  for _,r in ipairs(a.resources_def or {}) do
    if not r.hidden_resource and (not r.talent or method(a,"knowTalent",r.talent)) then
      out[r.short_name]={value=primitive(method(a,r.getFunction)),max=primitive(method(a,r.getMaxFunction)),min=primitive(method(a,r.getMinFunction)),regen=primitive(a[r.regen_prop or ""]),inverted=r.invert_values and true or false}
    end
  end
  return out
end
local function effects(a)
  local out=array()
  for id,e in pairs(a.tmp or {}) do
    local d=(a.tempeffect_def or {})[id] or {}
    out[#out+1]={id=tostring(id),name=text(d.desc or d.name or id),internal_name=primitive(d.name),type=primitive(d.type),status=primitive(d.status),subtype=values(d.subtype,0),duration=primitive(e.dur),parameters=values(e,0)}
  end
  table.sort(out,function(x,y) return x.id < y.id end)
  return out
end
local function talents(a)
  local out=array()
  for id,level in pairs(a.talents or {}) do
    local t=(a.talents_def or {})[id]
    if t and level > 0 and not t.hide and not t.is_hidden then
      local record={id=tostring(id),name=text(t.name),mode=t.mode,category=t.type and t.type[1],raw_level=level,effective_level=primitive(method(a,"getTalentLevel",id)),cooldown_remaining=(a.talents_cd or {})[id] or 0,sustained=(a.sustain_talents or {})[id] ~= nil}
      -- Literal metadata is always safe; dynamic calculations are ordinary UI getters.
      record.range=primitive(method(a,"getTalentRange",t))
      record.radius=primitive(method(a,"getTalentRadius",t))
      record.base_cooldown=primitive(method(a,"getTalentCooldown",t))
      record.resource_costs={}
      for _,r in ipairs(a.resources_def or {}) do
        local v=primitive(t[r.short_name])
        if v ~= nil then record.resource_costs[r.short_name]=v end
      end
      record.speed=primitive(t.speed)
      record.no_energy=primitive(t.no_energy)
      record.is_cooling_down=record.cooldown_remaining>0
      record.description=type(t.info)=="string" and text(t.info) or nil
      out[#out+1]=record
    end
  end
  table.sort(out,function(x,y) return x.id < y.id end)
  return out
end
local function actor(a)
  local d=a.descriptor or {}
  return {uid=primitive(a.uid),name=text(method(a,"getName") or a.name),level=a.level,rank=a.rank,type=primitive(a.type),subtype=primitive(a.subtype),race=primitive(d.subrace),class=primitive(d.subclass),x=a.x,y=a.y,life=a.life,max_life=a.max_life,dead=a.dead and true or false,summon_time=primitive(a.summon_time),stats=stats(a),resources=resources(a),effects=effects(a),talents=talents(a)}
end
local function visible(p,a)
  if a == p then return true end
  local cached=p.can_see_cache and p.can_see_cache[a]
  if cached and cached["nil/nil"] then return cached["nil/nil"][1] == true end
  -- Uncached stealth/invisibility can roll RNG in canSee; never roll it ourselves.
  -- Be conservative about concealed actors and blindness.
  if p.blind and p.blind ~= 0 then return false end
  for _,k in ipairs({"stealth","invisible","concealment"}) do if a[k] and a[k] ~= 0 then return false end end
  return true
end
local function capture(g)
  if not g or not g.player or not g.player.x or not g.level or not g.level.map or not g.level.map.finished then return nil end
  local p,map=g.player,g.level.map
  local result={game_version="1.7.6",engine_turn=g.turn,zone={name=text(g.zone and g.zone.name),id=primitive(g.zone and g.zone.short_name),floor=g.level.level},player=actor(p),actors=array(),map={width=map.w,height=map.h,visible_tiles=array(),hazards=array()},recent_log=array()}
  -- Use rendered FOV, never reveal unexplored terrain or hidden actors.
  local seen={}
  for key,v in pairs(map.seens or {}) do
    if type(key)=="number" and v and v~=0 then seen[#seen+1]=key end
  end
  table.sort(seen)
  local actors_seen={}
  for _,key in ipairs(seen) do
    local x,y=key%map.w,math.floor(key/map.w)
    if x>=0 and y>=0 and x<map.w and y<map.h then
      local terrain=map(x,y,map.TERRAIN)
      local tile={x=x,y=y,terrain=text(terrain and terrain.name),blocks_move=type(terrain and terrain.block_move)=="function" and nil or (terrain and terrain.block_move and true or false),blocks_sight=type(terrain and terrain.block_sight)=="function" and nil or (terrain and terrain.block_sight and true or false)}
      if terrain and type(terrain.block_move)=="function" then tile.blocks_move=nil;tile.dynamic_passability=true end
      if terrain and type(terrain.block_sight)=="function" then tile.blocks_sight=nil;tile.dynamic_sight=true end
      local a=map(x,y,map.ACTOR)
      if a and a~=p and not a.dead and not actors_seen[a] and visible(p,a) then
        actors_seen[a]=true
        local ac=actor(a)
        ac.reaction=method(a,"reactionToward",p)
        ac.friendly=type(ac.reaction)=="number" and ac.reaction>0 or false
        ac.distance=core.fov.distance(p.x,p.y,x,y)
        ac.summoner_uid=a.summoner and primitive(a.summoner.uid)
        result.actors[#result.actors+1]=ac
        tile.actor_uid=ac.uid
      end
      result.map.visible_tiles[#result.map.visible_tiles+1]=tile
    end
  end
  for _,e in ipairs(map.effects or {}) do
    local cells=array()
    for x,ys in pairs(e.grids or {}) do
      for y,_ in pairs(ys) do if map.seens(x,y) and map.seens(x,y)~=0 then cells[#cells+1]={x=x,y=y} end end
    end
    if #cells>0 then
      table.sort(cells,function(a,b) if a.x==b.x then return a.y<b.y end return a.x<b.x end)
      result.map.hazards[#result.map.hazards+1]={duration=e.duration,damage_type=primitive(e.damtype),damage=primitive(e.dam),friendly_fire=primitive(e.friendlyfire),self_fire=primitive(e.selffire),visible_cells=cells}
    end
  end
  local log=g.uiset and g.uiset.logdisplay
  for _,line in ipairs(method(log,"getLines",40) or {}) do result.recent_log[#result.recent_log+1]=text(line) end
  return result
end
M.capture=capture
M.visible=visible
return M
