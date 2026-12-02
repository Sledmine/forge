local engine = Engine

local common = {}

---@param objectName string
---@return integer|nil
function common.getObjectScenarioIndexByName(objectName)
    local scenarioEntry = engine.tag.filterTags("scenario", "")[1]
    assert(scenarioEntry, "Failed to load scenario tag")
    local scenario = engine.tag.getTagData(scenarioEntry.handle, "scenario")
    assert(scenario, "Failed to load scenario tag")
    local names = table.map(scenario.objectNames, function(object)
        return object.name
    end)
    local objectIndex = table.indexof(names, objectName)
    if objectIndex then
        return objectIndex
    end
    return nil
end

---Get an object name given an object index
---@param objectNameIndex integer
---@return string|nil
function common.getObjectNameByNameIndex(objectNameIndex)
    local scenarioEntry = engine.tag.filterTags("scenario", "")[1]
    assert(scenarioEntry, "Failed to load scenario tag")
    local scenario = engine.tag.getTagData(scenarioEntry.handle, "scenario")
    assert(scenario, "Failed to load scenario tag")
    local names = table.map(scenario.objectNames, function(object)
        return object.name
    end)
    local objectName = names[objectNameIndex + 1]
    if objectName then
        return objectName
    end
    return nil
end

---Get object handle by object name or object index
---@param objectNameOrIndex string|integer
---@param targetType ObjectType
---@return ObjectHandle|nil
function common.getObjectHandleByNameOrIndex(objectNameOrIndex, targetType)
    local objects = {}
    if not targetType then
        for index = 1, engine.object.getObjectCount() do
            local object = engine.object.getObject(index)
            if targetType == nil or object.objectType == targetType then
                table.insert(objects, object.handle)
            end
        end
    else
        objects = engine.object.filterObjects(targetType)
    end
    if type(objectNameOrIndex) == "string" then
        return table.find(objects, function(handle)
            local object = engine.object.getObject(handle)
            local objectName = common.getObjectNameByNameIndex(object.nameListIndex)
            if objectName == objectNameOrIndex then
                return object
            end
        end)
    elseif type(objectNameOrIndex) == "number" then
        return table.find(objects, function(handle)
            local object = engine.object.getObject(handle)
            if object.nameListIndex == objectNameOrIndex then
                return object
            end
        end)
    end
    return nil
end

return common
