--!strict
-- Mammoth Driving Lights: Shift+H steps them white, yellow, off (Principe Multivia only).
-- The lamps have two light states of their own, so the headlight key (H) does not touch them.
-- Without the part fitted nothing lights up.
local MULTIVIA = "0xD43A4FDE00EE53D6"
local WHITE, YELLOW = 0xD3E033B7, 0x30A142F2
local STEPS = { "white", "yellow", "off" }

local step_of: { [string]: number } = {} -- per bike
local was_down = false
local problems = 0

local function native(name: string, sig: string, ...: any): any
    local ok, answer = pcall(vise.native.call, name, sig, ...)
    if ok then return answer end
    problems += 1
    if problems <= 3 then vise.log("mammoth lights: " .. name .. " failed: " .. tostring(answer)) end
    return nil
end

local function valid(h: any): boolean
    return type(h) == "string" and vise.native.handle_valid(h)
end

local function bike(): any
    local ped = native("PLAYER::PLAYER_PED_ID", "->h")
    if not valid(ped) then return nil end
    local vehicle = native("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if not valid(vehicle) then return nil end
    local model = native("ENTITY::GET_ENTITY_MODEL", "h->u64", vehicle)
    if type(model) ~= "string" or string.upper(model) ~= string.upper(MULTIVIA) then return nil end
    if native("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", vehicle, -1) ~= ped then return nil end
    return vehicle
end

vise.on_tick(function()
    local down = vise.input.is_down("SHIFT") and vise.input.is_down("H")
    local pressed = down and not was_down
    was_down = down
    if not pressed or not vise.native.available() then return end
    local vehicle = bike()
    if vehicle == nil then return end
    local key: string = vehicle
    local step = (step_of[key] or #STEPS) % #STEPS + 1
    step_of[key] = step
    -- vehicle, state, on or off, no fade
    native("VEHICLE::_SET_LIGHTS_STATE", "h,u32,b,i32,i32->", vehicle, WHITE, STEPS[step] == "white", 0, 0)
    native("VEHICLE::_SET_LIGHTS_STATE", "h,u32,b,i32,i32->", vehicle, YELLOW, STEPS[step] == "yellow", 0, 0)
    vise.log("mammoth lights: " .. STEPS[step])
end)
