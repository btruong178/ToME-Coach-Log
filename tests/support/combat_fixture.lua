-- A new mock game per test, without launching ToME or loading a real save.
local fixture = {}

function fixture.create()
  -- Mock the T-Engine distance API.
  core = {
    fov = {
      distance = function(from_x, from_y, to_x, to_y)
        return math.sqrt((from_x - to_x) ^ 2 + (from_y - to_y) ^ 2)
      end,
    },
  }

  local player = {
    name = "Fixture",
    uid = 1,
    level = 7,
    x = 1,
    y = 1,
    life = 220,
    max_life = 270,
    stamina = 100,
    max_stamina = 138,
    descriptor = { subrace = "Cornac", subclass = "Berserker" },
    talents = { T_HEAL = 2, T_ATTACK = 4 },
    talents_cd = { T_ATTACK = 3 },
    talents_def = {
      T_HEAL = { name = "Heal", mode = "activated", type = { "technique/test" } },
      T_ATTACK = { name = "Attack", mode = "activated", type = { "technique/test" }, range = 1 },
    },
    tmp = { EFF_CONFUSED = { dur = 3, power = 50 } },
    tempeffect_def = {
      EFF_CONFUSED = {
        name = "CONFUSED",
        desc = "Confusion",
        type = "mental",
        status = "detrimental",
      },
    },
    resources_def = {
      {
        short_name = "stamina",
        getFunction = "getStamina",
        getMinFunction = "getMinStamina",
        getMaxFunction = "getMaxStamina",
      },
    },
  }

  function player:getStamina()
    return self.stamina
  end

  function player:getMinStamina()
    return 0
  end

  function player:getMaxStamina()
    return self.max_stamina
  end

  function player:getTalentLevel(talent_id)
    return self.talents[talent_id]
  end

  function player:getTalentRange(talent_definition)
    return talent_definition.range or 1
  end

  local perception_calls = 0
  function player:canSee()
    perception_calls = perception_calls + 1
    error("collector must not call canSee")
  end

  local visible_enemy = {
    name = "Visible enemy",
    uid = 2,
    x = 2,
    y = 1,
    life = 70,
    max_life = 90,
    talents = { T_BOLT = 3 },
    talents_def = { T_BOLT = { name = "Bolt", mode = "activated" } },
    talents_cd = { T_BOLT = 5 },
    reactionToward = function()
      return -100
    end,
  }

  local stealthed_enemy = {
    name = "Hidden enemy",
    uid = 3,
    x = 3,
    y = 1,
    life = 50,
    max_life = 50,
    stealth = 5,
  }

  local unseen_enemy = { name = "Unseen enemy", uid = 4, x = 4, y = 1 }

  local pet = {
    name = "Pet",
    uid = 5,
    x = 1,
    y = 2,
    life = 40,
    max_life = 40,
    summon_time = 5,
    summoner = player,
    reactionToward = function()
      return 100
    end,
  }

  -- Construct a callable map and rendered field of view, as in T-Engine.
  local MAP_WIDTH = 10
  local function cell_index(x, y)
    return x + y * MAP_WIDTH
  end

  local actors_by_cell = {
    [cell_index(player.x, player.y)] = player,
    [cell_index(visible_enemy.x, visible_enemy.y)] = visible_enemy,
    [cell_index(stealthed_enemy.x, stealthed_enemy.y)] = stealthed_enemy,
    [cell_index(unseen_enemy.x, unseen_enemy.y)] = unseen_enemy,
    [cell_index(pet.x, pet.y)] = pet,
  }

  local visible_cells = {}
  for index, actor in pairs(actors_by_cell) do
    if actor ~= unseen_enemy then
      visible_cells[index] = 1
    end
  end

  local map = setmetatable({
    w = MAP_WIDTH,
    h = 100,
    TERRAIN = 1,
    ACTOR = 2,
    finished = true,
    seens = setmetatable(visible_cells, {
      __call = function(cells, x, y)
        return cells[cell_index(x, y)]
      end,
    }),
    effects = {
      {
        duration = 3,
        damtype = "FIRE",
        dam = 22,
        grids = {
          [visible_enemy.x] = { [visible_enemy.y] = true },
          [unseen_enemy.x] = { [unseen_enemy.y] = true },
        },
      },
    },
  }, {
    __call = function(_, x, y, layer)
      if layer == 1 then
        return { name = "floor" }
      end
      return actors_by_cell[cell_index(x, y)]
    end,
  })

  local log_requested_limit
  local game_state = {
    player = player,
    level = { map = map, level = 2 },
    zone = { name = "Ruins of Kor'Pul", short_name = "ruins-kor-pul" },
    turn = 49965,
    uiset = {
      logdisplay = {
        getLines = function(_, limit)
          log_requested_limit = limit
          return { "Enemy hit player for 12 damage.", "Player is confused." }
        end,
      },
    },
  }
  return {
    game_state = game_state,
    map = map,
    player = player,
    visible_enemy = visible_enemy,
    stealthed_enemy = stealthed_enemy,
    unseen_enemy = unseen_enemy,
    pet = pet,
    actors_by_cell = actors_by_cell,
    cell_index = cell_index,
    perception_calls = function()
      return perception_calls
    end,
    log_requested_limit = function()
      return log_requested_limit
    end,
  }
end

return fixture
