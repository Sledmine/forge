local engine = Engine
local getTagData = engine.tag.getTagData
local getTagEntry = engine.tag.getTagEntry
local logger = Balltze.logger
local hsc = require "hsc"
local common = require "forge.common"
local script = require "script"
local getObjectNameByNameIndex = common.getObjectNameByNameIndex
local getObjectHandleByNameOrIndex = common.getObjectHandleByNameOrIndex

---@class forgeScenarioReflection
---@field x number
---@field y number
---@field z number
---@field yaw number
---@field pitch number
---@field roll number
---@field teamIndex number?
---@field reflectionId integer?

local reflection = {}

---@return Scenario|nil
local function getScenarioData()
    local entries = engine.tag.filterTags("scenario", "")
    if not entries or #entries == 0 then
        logger.debug("Scenario reflection: no scenario tag found")
        return nil
    end

    local entry = entries[1]
    if not entry or not entry.handle then
        logger.debug("Scenario reflection: scenario tag entry has no handle")
        return nil
    end

    local scenario = getTagData(entry.handle, "scenario")
    if not scenario then
        logger.debug("Scenario reflection: failed to get scenario tag data")
        return nil
    end
    return scenario
end

local vehicleReflectionTypes = {
    banshee = 0,
    warthog = 1,
    ghost = 2,
    scorpion = 3,
    ["shade turret"] = 4,
    ["rocket warthog"] = 5,
    ["civ warthog"] = 6,
    ["gauss warthog"] = 7,
    ["transport warthog"] = 8,
    wraith = 9,
    ["heretic banshee"] = 10
}

---@param tagPath string?
---@return string
local function normalizeTagPath(tagPath)
    return (tagPath or ""):lower():gsub("\\", "\\")
end

---@param position Point3d
---@param forgeReflection forgeScenarioReflection
---@param zOffset number?
local function setPosition(position, forgeReflection, zOffset)
    position.x = forgeReflection.x
    position.y = forgeReflection.y
    position.z = forgeReflection.z - (zOffset or 0.05)
end

---@param tagPath string
---@return "ctf"|"slayer"|"oddball"|"kingOfTheHill"|"race"|"terminator"|"allGames"
local function getSpawnType(tagPath)
    local path = normalizeTagPath(tagPath)
    if path:find("ctf", 1, true) then
        return "ctf"
    elseif path:find("slayer", 1, true) then
        return "slayer"
    elseif path:find("oddball", 1, true) then
        return "oddball"
    elseif path:find("king", 1, true) then
        return "kingOfTheHill"
    elseif path:find("race", 1, true) then
        return "race"
    elseif path:find("terminator", 1, true) then
        return "terminator"
    end
    return "allGames"
end

---@param scenario Scenario
---@param forgeReflection forgeScenarioReflection
---@param tagPath string
---@param disable boolean?
---@return boolean
local function reflectPlayerSpawn(scenario, forgeReflection, tagPath, disable)
    logger.debug("Scenario reflection: updating player spawn '{}'", tagPath)
    local locations = scenario.playerStartingLocations
    if not locations then
        logger.debug("Scenario reflection: player starting locations unavailable")
        return false
    end

    if disable and forgeReflection.reflectionId then
        local location = locations[forgeReflection.reflectionId]
        if location then
            logger.debug("Scenario reflection: disabling player spawn slot {}",
                         forgeReflection.reflectionId)
            location.type0 = "none"
            location.type1 = "none"
            location.type2 = "none"
            location.type3 = "none"
        end
        return true
    end

    local location = forgeReflection.reflectionId and locations[forgeReflection.reflectionId]
    if not location then
        for index, candidate in ipairs(locations) do
            if candidate.type0 == "none" or candidate.type1 == "none" or candidate.type2 == "none" or
                candidate.type3 == "none" then
                location = candidate
                forgeReflection.reflectionId = index
                break
            end
        end
    end
    if not location then
        return false
    end

    setPosition(location.position, forgeReflection)
    location.facing = math.rad(tonumber(forgeReflection.yaw) or 0)
    local path = normalizeTagPath(tagPath)
    location.teamIndex = path:find("red", 1, true) and 0 or
                             (path:find("blue", 1, true) and 1 or
                                 tonumber(forgeReflection.teamIndex) or 0)
    local spawnType = getSpawnType(tagPath)
    location.type0 = spawnType
    location.type1 = spawnType
    location.type2 = spawnType
    location.type3 = spawnType
    return true
end

---@param scenario Scenario
---@param forgeReflection forgeScenarioReflection
---@param tagPath string
---@param disable boolean?
---@return boolean
local function reflectNetgameFlag(scenario, forgeReflection, tagPath, disable)
    logger.debug("Scenario reflection: updating netgame flag '{}'", tagPath)
    local locations = scenario.netgameFlags
    if not locations then
        return false
    end

    local path = normalizeTagPath(tagPath)
    local flagType
    local teamIndex = tonumber(forgeReflection.teamIndex) or 0
    if path:find("flag stand", 1, true) then
        flagType = "ctfFlag"
        teamIndex = path:find("red", 1, true) and 0 or 1
    elseif path:find("oddball", 1, true) then
        flagType = "oddballBallSpawn"
    elseif path:find("receiver", 1, true) then
        flagType = "teleportTo"
    elseif path:find("sender", 1, true) then
        flagType = "teleportFrom"
    end
    if not flagType then
        logger.debug("Scenario reflection: unknown netgame flag tag '{}'", tagPath)
        return false
    end

    if disable and forgeReflection.reflectionId then
        local location = locations[forgeReflection.reflectionId]
        if location then
            logger.debug("Scenario reflection: disabling netgame flag slot {}",
                         forgeReflection.reflectionId)
            location.type = "vegasBank"
        end
        return true
    end

    local location = forgeReflection.reflectionId and locations[forgeReflection.reflectionId]
    if not location then
        for index, candidate in ipairs(locations) do
            if flagType == "teleportTo" or flagType == "teleportFrom" then
                if candidate.type == "vegasBank" then
                    location = candidate
                    forgeReflection.reflectionId = index
                    break
                end
            elseif candidate.type == flagType and candidate.teamIndex == teamIndex then
                location = candidate
                forgeReflection.reflectionId = index
                break
            end
        end
    end
    if not location then
        return false
    end

    setPosition(location.position, forgeReflection, 0.15)
    location.facing = math.rad(tonumber(forgeReflection.yaw) or 0)
    location.type = flagType
    location.teamIndex = teamIndex
    return true
end

---@param scenario Scenario
---@param forgeReflection forgeScenarioReflection
---@param tagPath string
---@param disable boolean?
---@return boolean
local function reflectNetgameEquipment(scenario, forgeReflection, tagPath, disable)
    logger.debug("Scenario reflection: updating netgame equipment '{}'", tagPath)
    local locations = scenario.netgameEquipment
    if not locations then
        return false
    end

    if disable and forgeReflection.reflectionId then
        local location = locations[forgeReflection.reflectionId]
        if location then
            logger.debug("Scenario reflection: disabling equipment slot {}",
                         forgeReflection.reflectionId)
            location.type0 = "none"
            location.type1 = "none"
            location.type2 = "none"
            location.type3 = "none"
        end
        return true
    end

    local location = forgeReflection.reflectionId and locations[forgeReflection.reflectionId]
    if not location then
        for index, candidate in ipairs(locations) do
            if candidate.type0 == "none" or candidate.type1 == "none" or candidate.type2 == "none" or
                candidate.type3 == "none" then
                location = candidate
                forgeReflection.reflectionId = index
                break
            end
        end
    end
    if not location then
        return false
    end

    setPosition(location.position, forgeReflection, 0.2)
    location.facing = math.rad(tonumber(forgeReflection.yaw) or 0)

    local desiredWeapon = normalizeTagPath(tagPath):match("([^\\]+)$")
    if desiredWeapon then
        desiredWeapon = desiredWeapon:gsub(" spawn", "")
        local matches = engine.tag.filterTags("item_collection", desiredWeapon)
        if matches and matches[1] then
            location.itemCollection.tagHandle = matches[1].handle
            location.flags.levitate = true
        end
    end

    location.type0 = "allGames"
    location.type1 = "allGames"
    location.type2 = "allGames"
    location.type3 = "allGames"
    return true
end

---@param scenario Scenario
---@param forgeReflection forgeScenarioReflection
---@param tagPath string
---@param disable boolean?
---@return boolean
local function reflectVehicleSpawn(scenario, forgeReflection, tagPath, disable)
    -- logger.debug("Scenario reflection: updating vehicle spawn '{}'", tagPath)
    local locations = scenario.vehicles
    if not locations then
        logger.warn("Scenario reflection: vehicle locations unavailable")
        return false
    end

    if disable and forgeReflection.reflectionId then
        local location = locations[forgeReflection.reflectionId]
        if location then
            logger.debug("Scenario reflection: disabling vehicle slot {}",
                         forgeReflection.reflectionId)
            -- TODO Check with Mango values like this that should be set to null, not "65535"
            location.type = 65535
            local objectName = getObjectNameByNameIndex(location.name)
            if objectName then
                hsc.object_destroy(objectName)
            end
        end
        return true
    end

    local location = forgeReflection.reflectionId and locations[forgeReflection.reflectionId]
    if not location then
        for index = 2, #locations do
            if locations[index].type == 65535 then
                location = locations[index]
                logger.debug("Scenario reflection: found available vehicle slot {} for '{}'", index,
                             tagPath)
                forgeReflection.reflectionId = index
                break
            end
        end
    end
    if not location then
        logger.error("Scenario reflection: no available vehicle slots for '{}'", tagPath)
        return false
    end

    local path = normalizeTagPath(tagPath)
    local tagName = path:match("([^\\]+)$") or path
    tagName = tagName:gsub(" spawn", "")
    setPosition(location.position, forgeReflection)
    -- For some weird reason, rotation values from Balltze are.. inverted?
    -- so we need to swap them around to get the correct rotation
    location.rotation.yaw = math.rad(tonumber(forgeReflection.pitch) or 0)
    location.rotation.pitch = math.rad(tonumber(forgeReflection.yaw) or 0)
    location.rotation.rotation = math.rad(tonumber(forgeReflection.roll) or 0)
    location.type = vehicleReflectionTypes[tagName] or 0

    local objectName = getObjectNameByNameIndex(location.name)
    if objectName then
        --logger.debug("Scenario reflection: re-creating vehicle object '{}'", objectName)
        hsc.object_create_anew(objectName)
        local objectHandle = getObjectHandleByNameOrIndex(location.name, "vehicle")
        if objectHandle then
            local object = engine.object.getObject(objectHandle)
            if object then
                -- We need to reset vehicle velocity at least a tick after creation
                -- otherwise it will keep moving in the direction it was created due to physics
                script.thread(function()
                    script.sleep(1)
                    --logger.debug("Scenario reflection: resetting velocity for vehicle object '{}'", objectName)
                    object.velocity.x = 0
                    object.velocity.y = 0
                    object.velocity.z = 0
                    object.rotationVelocity.pitch = 0
                    object.rotationVelocity.yaw = 0
                    object.rotationVelocity.rotation = 0
                end)()
            end
        end
    end

    return true
end

---@return boolean
function reflection.reset()
    local scenario = getScenarioData()
    if not scenario then
        return false
    end

    if scenario.playerStartingLocations then
        for _, location in ipairs(scenario.playerStartingLocations) do
            location.type0 = "none"
            location.type1 = "none"
            location.type2 = "none"
            location.type3 = "none"
        end
    end
    if scenario.netgameFlags then
        for _, location in ipairs(scenario.netgameFlags) do
            location.type = "vegasBank"
        end
    end
    if scenario.netgameEquipment then
        for _, location in ipairs(scenario.netgameEquipment) do
            location.type0 = "none"
            location.type1 = "none"
            location.type2 = "none"
            location.type3 = "none"
        end
    end
    if scenario.vehicles then
        for index = 2, #scenario.vehicles do
            local location = scenario.vehicles[index]
            local objectName = getObjectNameByNameIndex(location.name)
            if objectName then
                logger.debug("Scenario reflection: destroying vehicle object '{}'", objectName)
                hsc.object_destroy(objectName)
            end
            location.type = 65535
        end
    end
    return true
end

---@param objectHandleOrTagHandle ObjectHandle|integer|TagHandle|TagEntry
---@param forgeReflection forgeScenarioReflection
---@param disable boolean?
---@return boolean
function reflection.update(objectHandleOrTagHandle, forgeReflection, disable)
    local tagEntry
    if type(objectHandleOrTagHandle) == "number" then
        local object = engine.object.getObject(objectHandleOrTagHandle)
        if object then
            tagEntry = getTagEntry(object.tagHandle)
        end
    else
        tagEntry = getTagEntry(objectHandleOrTagHandle)
    end
    if not tagEntry then
        logger.debug("Scenario reflection: could not resolve tag entry for object/tag handle")
        return false
    end

    local scenario = getScenarioData()
    if not scenario then
        logger.error("Scenario reflection: could not get scenario data")
        return false
    end

    local path = normalizeTagPath(tagEntry.path)
    if path:find("spawning", 1, true) then
        if path:find("gametypes", 1, true) then
            return reflectPlayerSpawn(scenario, forgeReflection, tagEntry.path, disable)
        elseif path:find("vehicles", 1, true) or path:find("objects", 1, true) then
            return reflectVehicleSpawn(scenario, forgeReflection, tagEntry.path, disable)
        elseif path:find("weapons", 1, true) then
            return reflectNetgameEquipment(scenario, forgeReflection, tagEntry.path, disable)
        end
    elseif path:find("objectives", 1, true) or path:find("teleporters", 1, true) then
        return reflectNetgameFlag(scenario, forgeReflection, tagEntry.path, disable)
    end

    --logger.debug("Scenario reflection: tag '{}' is not a reflective Forge object", tagEntry.path)
    return false
end

return reflection
