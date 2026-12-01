local exported = {}
local caller, owner, bucket, networkEntity = 'zloma_simplegarages', 7, 1, 42
local qbxState, grants, checks = 'started', 0, 0
local hasKeys, grantError = false, false

ZlomaCore = { Config = { Manual = { Keys = 'auto' } }, Debug = function() end }
function GetResourceState(name) return name == 'qbx_vehiclekeys' and qbxState or 'missing' end
function GetInvokingResource() return caller end
function GetGameTimer() return 0 end
function GetPlayerName(src) return src == 7 and 'Player' or nil end
function GetPlayerRoutingBucket() return bucket end
function GetEntityRoutingBucket() return 1 end
function NetworkGetEntityOwner() return owner end
function NetworkGetNetworkIdFromEntity() return 99 end
function NetworkGetEntityFromNetworkId() return networkEntity end
function DoesEntityExist(entity) return entity == 42 end
function GetEntityType() return 2 end
function GetVehicleNumberPlateText() return 'TEST' end
function GetEntityModel() return 123 end
function AddEventHandler() end

exports = setmetatable({
    qbx_vehiclekeys = {
        GiveKeys = function(_, src, vehicle)
            assert(src == 7 and vehicle == 42, 'Expected source and server entity handle')
            grants = grants + 1
            if grantError then error('provider failure') end
            -- The upstream export returns nil if the session already has keys.
            if hasKeys then return nil end
            hasKeys = true
            return true
        end,
        HasKeys = function(_, src, vehicle)
            assert(src == 7 and vehicle == 42)
            checks = checks + 1
            return hasKeys
        end
    }
}, { __call = function(_, name, fn) exported[name] = fn end })

dofile('shared/provider_catalog.lua')
dofile('shared/detection.lua')
dofile('server/vehicle_authority.lua')
local grant = exported.GiveAuthorizedVehicleKeys

assert(grant(7, 42) == false and grants == 0, 'Unregistered vehicle')
assert(exported.RegisterAuthorizedVehicle(42, 'TEST', 123))
assert(grant(7, 42, true) == true and grants == 1 and checks == 1, 'Auto Qbox')
ZlomaCore.Config.Manual.Keys = 'qbx_vehiclekeys'
assert(grant(7, 42, true) == true and grants == 2 and checks == 2, 'Manual Qbox and existing keys')

caller = 'zloma_garages'
assert(grant(7, 42, false) == false and grants == 2, 'Other resource binding')
caller = 'zloma_simplegarages'
assert(grant(8, 42, false) == false and grants == 2, 'Missing player')
bucket = 2
assert(grant(7, 42, false) == false and grants == 2, 'Different routing bucket')
bucket = 1
owner = 8
assert(grant(7, 42, true) == false and grants == 2, 'Client spawn owned by another player')
assert(grant(7, 42, false) == true and grants == 3, 'Server spawn can migrate')
networkEntity = 43
assert(grant(7, 42, false) == false and grants == 3, 'Stale network binding')
networkEntity = 42
grantError = true
local granted, reason = grant(7, 42, false)
assert(granted == false and reason:find('provider failure', 1, true) and grants == 4)
qbxState = 'stopped'
granted, reason = grant(7, 42, false)
assert(granted == false and reason == 'qbx_vehiclekeys_unavailable' and grants == 4)
ZlomaCore.Config.Manual.Keys = 'qb-vehiclekeys'
assert(grant(7, 42, false) == nil and grants == 4, 'Other provider uses existing delivery')
print('authorized_vehicle_keys_spec: passed')
