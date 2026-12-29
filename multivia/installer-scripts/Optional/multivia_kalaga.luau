-- Multivia parked in Mount Kalaga National Park (VISE script)
--
-- Parks ONE Principe Multivia 1200 at a random place in or near the park. Ride off with it and
-- the next one shows up somewhere else later. The bike itself comes from the "multivia" add-on;
-- without that add-on this script does nothing.
--
-- vise.log says which place was picked (lines starting with "multivia_kalaga:").

---------------------------------------------------------------- settings you can change

local CHANCE_PERCENT = 100      -- 100 = always one parked somewhere, 25 = only one time in four
local NEXT_BIKE_MINUTES = 45    -- wait this long after you take it (or after a "no bike" roll)

---------------------------------------------------------------- places

-- x, y, z, heading (radians). Positions and directions are the game's own motorcycle parking spots.
local PLACES = {
    {
        name = "Visitor Center",
        spots = {
            { -3195.23, 6827.08, 180.98, 3.873 },
            { -3196.42, 6827.95, 181.01, 2.800 },
        },
    },
    {
        name = "Rusty Willis Jr. Hunting Supplies",
        spots = {
            { -3152.78, 6949.03, 139.07, 2.254 },
            { -3152.88, 6950.70, 138.98, 1.834 },
            { -3152.96, 6952.39, 138.87, 1.686 },
        },
    },
    {
        name = "Redshaw's Gas Station",
        spots = {
            { -3115.51, 6992.60, 138.58, 0.646 },
            { -3113.80, 6992.32, 138.55, 0.236 },
            { -3130.51, 7007.03, 138.22, 1.834 },
        },
    },
    {
        name = "Killtelligence Provisions",
        spots = {
            { -2772.11, 7329.23, 69.35, 5.024 },
        },
    },
    {
        name = "west side of the mountain",
        spots = {
            { -3582.89, 6662.66, 167.69, 2.178 },
        },
    },
}

---------------------------------------------------------------- internals

local MODEL = "multivia"
local SPAWN_DISTANCE = 180.0    -- metres: park it before the player can see the spot properly
local REMOVE_DISTANCE = 350.0   -- metres: clear it away again when the player leaves
local FREE_RADIUS = 0.9         -- metres that must be clear of vehicles at a spot
local LIFT = 0.25               -- metres above the spot, the bike is then set on its wheels
local MODEL_WAIT_MS = 15000
local CREATE_WAIT_MS = 10000
local POLL_MS = 500
-- The search flags that return script-made vehicles differ per build, so try the common ones.
local SEARCH_FLAGS = { 70, 2, 0, 6, 127 }
local NO_ENTITY = string.rep("\0", 16)

local state = "roll"            -- roll, waiting, parked, resting, off
local place = nil
local last_place = nil
local bike = nil
local clock_ms = 0
local rest_until_ms = 0
local retry_at_ms = 0
local said = {}

local function log(text)
    vise.log("multivia_kalaga: " .. text)
end

local function log_once(key, text)
    if not said[key] then
        said[key] = true
        log(text)
    end
end

local function call(name, sig, ...)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok then
        log_once(name, name .. " failed: " .. tostring(a))
        return nil
    end
    return a, b, c
end

local function pause(ms)
    WAIT(ms)
    clock_ms = clock_ms + ms
end

local function exists(entity)
    return entity ~= nil
        and vise.native.handle_valid(entity)
        and call("ENTITY::DOES_ENTITY_EXIST", "h->b", entity) == true
end

local function player_position()
    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not exists(ped) then
        return nil
    end
    local x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if x == nil then
        return nil
    end
    return ped, x, y, z
end

local function distance(x1, y1, x2, y2)
    return math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2))
end

local function by_reference(name, entity)
    local box = buffer.create(16)
    buffer.writestring(box, 0, entity, 16)
    call(name, "buf->", box)
end

local function remove_bike()
    if exists(bike) then
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", bike, true, true)
        by_reference("ENTITY::DELETE_ENTITY", bike)
    end
    bike = nil
end

local function rest(reason)
    state = "resting"
    place = nil
    rest_until_ms = clock_ms + NEXT_BIKE_MINUTES * 60000
    log(reason .. ", next try in " .. NEXT_BIKE_MINUTES .. " minutes")
end

local function pick_place(px, py)
    local far, any = {}, {}
    for _, p in ipairs(PLACES) do
        if p ~= last_place then
            table.insert(any, p)
            if distance(px, py, p.spots[1][1], p.spots[1][2]) > SPAWN_DISTANCE then
                table.insert(far, p)
            end
        end
    end
    if #far > 0 then
        return far[math.random(1, #far)]
    end
    return any[math.random(1, #any)]
end

local function roll(px, py)
    if math.random(1, 100) > CHANCE_PERCENT then
        rest("no bike this time")
        return
    end
    place = pick_place(px, py)
    last_place = place
    state = "waiting"
    log("the Multivia will be parked at: " .. place.name)
end

local function spot_is_free(spot)
    -- Position, radius, then what to look for: buildings, vehicles, people, objects, dummies.
    return call(
        "MISC::IS_POSITION_OCCUPIED",
        "v3,f32,b,b,b,b,b,h,b->b",
        spot[1], spot[2], spot[3], FREE_RADIUS,
        false, true, false, false, false,
        NO_ENTITY, false
    ) == false
end

local function free_spot()
    local first = math.random(1, #place.spots)
    for i = 0, #place.spots - 1 do
        local spot = place.spots[(first + i - 1) % #place.spots + 1]
        if spot_is_free(spot) then
            return spot
        end
    end
    return nil
end

local function load_model(model)
    call("STREAMING::REQUEST_MODEL", "u64->", model)
    local waited = 0
    while call("STREAMING::HAS_MODEL_LOADED", "u64->b", model) ~= true do
        if waited >= MODEL_WAIT_MS then
            return false
        end
        pause(100)
        waited = waited + 100
    end
    return true
end

local function find_bike(model, spot)
    for _, flags in ipairs(SEARCH_FLAGS) do
        local found = call(
            "VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h",
            spot[1], spot[2], spot[3], 4.0, model, flags
        )
        if exists(found) then
            return found
        end
    end
    return nil
end

local function park(model, spot)
    -- One the player left here themselves must not be mistaken for ours.
    for _, other in ipairs(place.spots) do
        if find_bike(model, other) ~= nil then
            rest("a Multivia already stands at " .. place.name)
            return
        end
    end
    if not load_model(model) then
        call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", model)
        retry_at_ms = clock_ms + 30000
        log("the model did not load in time, trying again")
        return
    end
    local accepted = call(
        "VISE::_CREATE_VEHICLE", "u64,v3,f32->i32",
        model, spot[1], spot[2], spot[3] + LIFT, spot[4]
    )
    local found = nil
    if accepted == 1 then
        local waited = 0
        while found == nil and waited < CREATE_WAIT_MS do
            pause(100)
            waited = waited + 100
            found = find_bike(model, spot)
        end
    end
    call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", model)
    if found == nil then
        -- Stop here: trying again could leave several bikes in the world that nobody clears away.
        state = "off"
        log("could not place the bike (create answered " .. tostring(accepted) .. "), stopped until the next start")
        return
    end
    bike = found
    call("ENTITY::SET_ENTITY_HEADING", "h,f32->", bike, spot[4])
    call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", bike, true, 0, true)
    state = "parked"
    log(string.format("parked at %s (%.1f, %.1f, %.1f)", place.name, spot[1], spot[2], spot[3]))
end

local function step()
    if state == "off" then
        return
    end
    local ped, px, py = player_position()
    if ped == nil then
        return
    end

    if state == "resting" then
        if clock_ms >= rest_until_ms then
            state = "roll"
        end
        return
    end

    if state == "parked" then
        if not exists(bike) then
            bike = nil
            rest("the parked bike is gone")
            return
        end
        if call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false) == bike then
            -- From here on it is a normal vehicle to the game, like any other you take.
            by_reference("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", bike)
            bike = nil
            rest("you took the bike")
            return
        end
        local bx, by = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
        if bx ~= nil and distance(px, py, bx, by) > REMOVE_DISTANCE then
            remove_bike()
            state = "waiting"
        end
        return
    end

    local model = vise.mm3_64(MODEL)
    if call("STREAMING::IS_MODEL_VALID", "u64->b", model) ~= true then
        log_once("no model", "the multivia add-on is not loaded, nothing to park")
        return
    end

    if state == "roll" then
        roll(px, py)
        return
    end

    -- waiting: the place is picked, park the bike once the player comes near.
    if clock_ms < retry_at_ms then
        return
    end
    local first = place.spots[1]
    if distance(px, py, first[1], first[2]) > SPAWN_DISTANCE then
        return
    end
    if call("VISE::_IS_MISSION_ACTIVE", "->b") == true then
        return
    end
    if call("ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION", "v3->b", first[1], first[2], first[3]) ~= true then
        return
    end
    local spot = free_spot()
    if spot == nil then
        retry_at_ms = clock_ms + 10000
        log_once("full " .. place.name, "every spot at " .. place.name .. " is taken, waiting for a free one")
        return
    end
    park(model, spot)
end

vise.on_unload(function(reason)
    if reason ~= "shutdown" then
        remove_bike()
    end
end)

vise.on_tick(function()
    if vise.native.available() then
        step()
    end
    pause(POLL_MS)
end)
