-- ShowApp - show/hide an application with with a key binding.
--
-- Usage inside the main `init.lua`:
-- hs.loadSpoon("ShowApp")
-- spoon.ShowApp:bind({
--     hotkey = {
--         modifiers = { "control", },
--         key = "`",
--     },
--     bundleIds = {"com.jetbrains.intellij", "com.jetbrains.intellij.ce",},
--     launchIfNeeded = true,
-- })
--
-- NOTE: To find out the bundle id, run the following snippet with an app name, e.g. Firefox:
-- osascript -e 'id of app "Firefox"'

local SPOON = {}
SPOON.__index = SPOON

-- Metadata
SPOON.name = "ShowApp"
SPOON.version = "3.1.0"
SPOON.author = "amrwc"
SPOON.homepage = "https://github.com/amrwc/hammerspoon-spoons"
SPOON.license = "MIT - https://opensource.org/licenses/MIT"

local logger = hs.logger.new(SPOON.name)
logger.setLogLevel("info")

local function log_info(content)
    logger.i(SPOON.name .. ": " .. content)
end
local function log_debug(content)
    logger.d(SPOON.name .. ": " .. content)
end
local function log_warn(content)
    logger.w(SPOON.name .. ": " .. content)
end
local function log_error(content)
    logger.e(SPOON.name .. ": " .. content)
end

local function validate_config_or_throw(config)
    local errors = {}
    local function append_missing_or_empty(prop)
        table.insert(errors, prop .. " missing or empty")
    end
    if not config.hotkey then
        append_missing_or_empty("hotkey")
    elseif not config.hotkey.key or #config.hotkey.key == 0 then
        append_missing_or_empty("hotkey.key")
    end
    if not config.bundleIds or #config.bundleIds == 0 then
        append_missing_or_empty("bundleIds")
    end
    if #errors ~= 0 then
        error("Config validation failed, errors: " .. hs.inspect(errors))
    end
end

-- Returns all running apps matching `bundleIds`, ordered by `bundleIds`’ order.
local function find_apps_by_bundle_ids(bundleIds)
    local apps = {}
    for _, bundleId in ipairs(bundleIds) do
        local foundApps = hs.application.applicationsForBundleID(bundleId)
        if #foundApps == 0 then
            log_debug("No " .. bundleId .. " window was found")
        end
        for _, app in ipairs(foundApps) do
            table.insert(apps, app)
        end
    end
    return apps
end

-- Returns the index of `app` in `apps`, or nil if it isn't there.
local function index_of_app(apps, app)
    if not app then
        return nil
    end
    for i, candidate in ipairs(apps) do
        if candidate:pid() == app:pid() then
            return i
        end
    end
    return nil
end

local function maybe_launch(bundleIds)
    for i, bundleId in ipairs(bundleIds) do
        log_debug("Launching or focusing " .. bundleId)
        local succeeded = hs.application.launchOrFocusByBundleID(bundleId)
        if succeeded then
            return
        end
        log_error("Failed to launch " .. bundleId)
    end
end

local function maybe_activate(app)
    log_debug("Activating " .. app:bundleID())
    local activationSucceeded = app:activate(true)
    if not activationSucceeded then
        log_error("Failed to activate " .. app:bundleID())
    end
end

local function maybe_hide(app)
    log_debug("Hiding " .. app:bundleID())
    local hidingSucceeded = app:hide()
    -- NOTE: Ignoring the success boolean because, for some reason,
    --       it returns false even when it works.
    -- if not hidingSucceeded then
    --     log_error("Failed to hide " .. app:bundleID())
    -- end
end

local function callback(config)
    local apps = find_apps_by_bundle_ids(config.bundleIds)
    if #apps == 0 then
        if config.launchIfNeeded then
            log_info(hs.inspect(config.bundleIds) .. " not running, launching first found app")
            maybe_launch(config.bundleIds)
        end
        return
    end

    local frontmostIndex = index_of_app(apps, hs.application.frontmostApplication())
    if not frontmostIndex then
        -- None of the matching apps is frontmost, show the first one.
        maybe_activate(apps[1])
        return
    end

    if #apps > 1 then
        -- One of the matching apps is frontmost, iterate to the next one (wrapping around).
        local nextApp = apps[(frontmostIndex % #apps) + 1]
        log_debug("Iterating from " .. apps[frontmostIndex]:bundleID() .. " to " .. nextApp:bundleID())
        maybe_activate(nextApp)
        return
    end

    local app = apps[frontmostIndex]
    if config.hideIfFrontmost then
        log_debug(app:bundleID() .. " is the frontmost application, hiding it")
        maybe_hide(app)
        return
    end

    maybe_activate(app)
end

-- `config` example:
-- { hotkey = { modifiers = { "control", }, key = "`" }, bundleIds = {"com.jetbrains.intellij", "com.jetbrains.intellij.ce",}, launchIfNeeded = true }
-- `modifiers` in `hotkey` is optional.
function SPOON:bind(config)
    validate_config_or_throw(config)
    hs.hotkey.bind(
        config.hotkey.modifiers,
        config.hotkey.key,
        function() callback(config) end
    )
end

function SPOON:init()
end

return SPOON

-- Changelog
--
-- 3.1.0:
-- - Iterate through running apps matching bundleIds: if one of them is frontmost,
--   the hotkey activates the next one (in bundleIds’ order, wrapping around).
-- - hideIfFrontmost now only applies when exactly one matching app is running.
--
-- 3.0.0:
-- - Change bundleId in config to bundleIds to support multiple ids for the same hotkey.
-- - Now, bundleIds’ order determines which app takes precedence.
--
-- 2.0.1:
-- - Reflect the Spoon renaming from 2.0.0 inside the comment at the top.
--
-- 2.0.0:
-- - Rename the Spoon from ‘QuakeMode’ to ‘ShowApp’.
--
-- 1.2.0:
-- - Add and implement `hideIfFrontmost` config option.
--
-- 1.1.0:
-- - Define an validate the configuration passed in.
-- - Make launching the app configurable.
--
-- 1.0.0:
-- - Implement a working solution for focusing (showing) and hiding the given application’s windows.
