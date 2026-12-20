local Dispatcher = require("dispatcher")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ok_i18n, plugin_gettext = pcall(require, "filesync/filesync_i18n")
local _ = ok_i18n and plugin_gettext or require("gettext")

-- Determine plugin directory from this file's path
local _plugin_dir = debug.getinfo(1, "S").source:match("@(.+)/[^/]+$") or "."
local plugin_meta = dofile(_plugin_dir .. "/_meta.lua")

local FileSync = WidgetContainer:extend{
    name = "filesync",
    is_doc_only = false,
}

function FileSync:onDispatcherRegisterActions()
    Dispatcher:registerAction("toggle_filesync_server", {
        category = "none",
        event = "ToggleFileSyncServer",
        title = _("Toggle FileSync server"),
        general = true,
    })
end

function FileSync:init()
    self:onDispatcherRegisterActions()
    -- Bring pre-v1.7.0 installs still saving port 8080 onto the port-80
    -- default, so the mDNS name resolves without a ":8080" suffix. Runs once.
    require("filesync/filesyncmanager"):migrateSettings()
    -- Publish the server toggle as a Simple UI quick action (no-op when the
    -- Simple UI plugin is not installed).
    require("filesync/simpleui"):register()
    self.ui.menu:registerToMainMenu(self)
end

--- Items of the "Book folders" menu: add a folder, then the folders added so
--- far (tap one to remove it). The list is rebuilt after each change.
function FileSync:getBookFoldersMenu()
    local FileSyncManager = require("filesync/filesyncmanager")
    local UIManager = require("ui/uimanager")
    local T = require("ffi/util").template

    local function refresh(touchmenu_instance)
        touchmenu_instance.item_table = self:getBookFoldersMenu()
        touchmenu_instance.page = 1
        touchmenu_instance:updateItems()
    end

    local items = {
        {
            text = _("Add folder"),
            keep_menu_open = true,
            callback = function(touchmenu_instance)
                local PathChooser = require("ui/widget/pathchooser")
                UIManager:show(PathChooser:new{
                    select_file = false,
                    path = G_reader_settings:readSetting("home_dir"),
                    onConfirm = function(path)
                        local ok, err = FileSyncManager:addBookDir(path)
                        if not ok then
                            local InfoMessage = require("ui/widget/infomessage")
                            UIManager:show(InfoMessage:new{ text = err })
                        end
                        refresh(touchmenu_instance)
                    end,
                })
            end,
        },
    }
    for _i, dir in ipairs(FileSyncManager:getBookDirs()) do
        table.insert(items, {
            text = dir,
            keep_menu_open = true,
            callback = function(touchmenu_instance)
                local ConfirmBox = require("ui/widget/confirmbox")
                UIManager:show(ConfirmBox:new{
                    text = T(_("Stop listing books from %1?"), dir),
                    ok_text = _("Remove"),
                    ok_callback = function()
                        FileSyncManager:removeBookDir(dir)
                        refresh(touchmenu_instance)
                    end,
                })
            end,
        })
    end
    return items
end

function FileSync:addToMainMenu(menu_items)
    menu_items.filesync = {
        text = _("FileSync"),
        sorting_hint = "network",
        sub_item_table = {
            {
                text_func = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    if FileSyncManager:isRunning() then
                        return _("Stop file server")
                    else
                        return _("Start file server")
                    end
                end,
                callback = function()
                    self:onToggleFileSyncServer()
                end,
                keep_menu_open = false,
            },
            {
                text = _("Server port"),
                callback = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    FileSyncManager:configurePort()
                end,
                keep_menu_open = true,
            },
            {
                text_func = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    local T = require("ffi/util").template
                    return T(_("Hostname: %1"), FileSyncManager:getHostname() .. ".local")
                end,
                help_text = _("Name under which the server is reachable on the local network (e.g. http://filesync.local). Works out of the box on macOS, iOS and Windows; Linux needs avahi; most Android browsers cannot resolve .local names, so use the IP address or QR code there."),
                callback = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    FileSyncManager:configureHostname()
                end,
                keep_menu_open = true,
            },
            {
                text = _("Safe mode"),
                help_text = _([[When enabled, the web interface only lists document and image formats KOReader can open, and hides sidecar metadata folders and hidden files.

Disable it to browse every file on the device, including hidden files and folders.]]),
                checked_func = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    return FileSyncManager:getSafeMode()
                end,
                callback = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    FileSyncManager:setSafeMode(not FileSyncManager:getSafeMode())
                end,
                keep_menu_open = true,
            },
            {
                text = _("Book folders"),
                help_text = _([[The e-ink page for e-reader browsers lists the books in KOReader's home folder and its subfolders. Add more folders here; each must be inside the device's main storage.]]),
                keep_menu_open = true,
                sub_item_table_func = function()
                    return self:getBookFoldersMenu()
                end,
            },
            {
                text = _("Show QR code"),
                enabled_func = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    return FileSyncManager:isRunning()
                end,
                callback = function()
                    local FileSyncManager = require("filesync/filesyncmanager")
                    FileSyncManager:showQRCode()
                end,
                keep_menu_open = false,
            },
            require("filesync/simpleui"):getMenuItem(),
            {
                text = _("Check for updates"),
                callback = function()
                    local Updater = require("filesync/updater")
                    Updater:checkForUpdates()
                end,
                keep_menu_open = true,
            },
            {
                text = _("About"),
                callback = function()
                    local UIManager = require("ui/uimanager")
                    local InfoMessage = require("ui/widget/infomessage")
                    local T = require("ffi/util").template
                    UIManager:show(InfoMessage:new{
                        text = T(_("FileSync v%1\n\nWireless file manager for KOReader.\n\nStart the server, scan the QR code with your phone, and manage your books from any browser on the same WiFi network.\n\nProject:\ngithub.com/abrahamnm/filesync.koplugin"), plugin_meta.version),
                    })
                end,
                keep_menu_open = true,
            },
        },
    }
end

function FileSync:onToggleFileSyncServer()
    local FileSyncManager = require("filesync/filesyncmanager")
    if FileSyncManager:isRunning() then
        -- A non-silent stop refreshes the file list and reports back itself.
        FileSyncManager:stop()
    else
        FileSyncManager:checkBatteryAndStart()
    end
end

function FileSync:onSuspend()
    local FileSyncManager = require("filesync/filesyncmanager")
    if FileSyncManager:isRunning() then
        FileSyncManager._was_running_before_suspend = true
        FileSyncManager:stop(true) -- silent stop
    end
end

function FileSync:onResume()
    local FileSyncManager = require("filesync/filesyncmanager")
    if FileSyncManager._was_running_before_suspend then
        FileSyncManager._was_running_before_suspend = false
        FileSyncManager:start(true) -- silent start (no QR code)
    end
end

function FileSync:onEnterStandby()
    self:onSuspend()
end

function FileSync:onLeaveStandby()
    self:onResume()
end

--- Called by KOReader's plugin manager (v2026.07+) when the user picks
--- "Delete plugin settings". Its presence is what makes those menu entries
--- appear: settings live as flat keys in G_reader_settings, so neither
--- settings_file nor settings_key applies here.
function FileSync:deletePluginSettings()
    local FileSyncManager = require("filesync/filesyncmanager")
    FileSyncManager:deleteSettings()
end

--- Called by KOReader's plugin manager before the plugin directory is removed.
--- Shuts the HTTP server down (and drops the Kindle firewall rules) so nothing
--- outlives the deletion; the caller restarts KOReader afterwards.
function FileSync:stopPlugin(force)
    local FileSyncManager = require("filesync/filesyncmanager")
    if not FileSyncManager:isRunning() then
        return true
    end
    local ok, err = pcall(function()
        FileSyncManager:stop(true) -- silent: no UI, the caller restarts KOReader
    end)
    if not ok and force then
        return true
    end
    return ok, err
end

function FileSync:onExit()
    local FileSyncManager = require("filesync/filesyncmanager")
    if FileSyncManager:isRunning() then
        FileSyncManager:stop(true)
    end
end

return FileSync
