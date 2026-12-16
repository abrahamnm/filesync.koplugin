--- Simple UI Quick Action integration.
--- Publishes "toggle the file server" as a Quick Action for the Simple UI
--- plugin (https://github.com/doctorhetfield-cmd/simpleui.koplugin) so it can
--- be placed on its bottom bar / homescreen.
---
--- Simple UI exposes an external registration API in
--- features/sui_quickactions.lua (QA.register(descriptor)). The registry lives
--- in memory only, so registration must happen on every KOReader start.
---
--- Plugins are loaded alphabetically, so "filesync" is initialised before
--- "simpleui" and the Quick Actions module usually is not available yet on our
--- first attempt. We therefore retry a few times before giving up. When Simple
--- UI is not installed at all, every attempt is a silent no-op.
---
--- Simple UI only lets users rename or re-icon its own built-in actions, so
--- the label and icon of ours are customised from the FileSync menu instead
--- (see getMenuItem) and stored in FileSync's own settings.

local UIManager = require("ui/uimanager")
local Event = require("ui/event")
local logger = require("logger")
local Utils = require("filesync/utils")
local ok_i18n, plugin_gettext = pcall(require, "filesync/filesync_i18n")
local _ = ok_i18n and plugin_gettext or require("gettext")

local QA_MODULE = "features/sui_quickactions"
local CONFIG_MODULE = "infra/sui_config"

-- Icon formats Simple UI can draw (SUIStyle.SUPPORTED_ICON_EXTS).
local ICON_EXTS = { png = true, svg = true, jpg = true, jpeg = true }

local SimpleUI = {
    QA_ID = "filesync_toggle_server",
    LABEL_KEY = "filesync_simpleui_label",
    ICON_KEY = "filesync_simpleui_icon",
    RETRY_INTERVAL = 2, -- seconds between attempts while Simple UI loads
    MAX_ATTEMPTS = 5,

    _registered = false,
    _attempts = 0,
    _retry_scheduled = false,
}

--- Resolve Simple UI's Quick Actions module, or nil when unavailable.
--- Prefers the already-loaded module: `require` only resolves once Simple UI
--- itself has been loaded and its plugin directory added to package.path.
local function getQuickActions()
    local QA = package.loaded[QA_MODULE]
    if not QA then
        local ok, mod = pcall(require, QA_MODULE)
        QA = ok and mod or nil
    end
    if type(QA) == "table" and type(QA.register) == "function" then
        return QA
    end
    return nil
end

local function isServerRunning()
    local ok, running = pcall(function()
        return require("filesync/filesyncmanager"):isRunning()
    end)
    return ok and running == true
end

--- True for Simple UI's Nerd Font icon sentinel ("nerd:<hex codepoint>").
local function isNerdIcon(icon)
    return type(icon) == "string" and icon:match("^nerd:%x+$") ~= nil
end

--- True when `icon` is something Simple UI can draw: a Nerd Font sentinel or
--- an existing image file in a supported format.
local function isUsableIcon(icon)
    if type(icon) ~= "string" or icon == "" then return false end
    if isNerdIcon(icon) then return true end
    local ext = icon:match("%.([^./]+)$")
    if not ext or not ICON_EXTS[ext:lower()] then return false end
    local ok_lfs, lfs = pcall(require, "libs/libkoreader-lfs")
    if not ok_lfs or not lfs then return true end
    return lfs.attributes(icon, "mode") == "file"
end

local function readStringSetting(key)
    local value = G_reader_settings:readSetting(key)
    if type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

--- Whether Simple UI is installed and its Quick Actions API is loaded.
function SimpleUI:isAvailable()
    return getQuickActions() ~= nil
end

function SimpleUI:getDefaultLabel()
    return _("FileSync")
end

function SimpleUI:getDefaultIcon()
    return Utils.getPluginDir() .. "/filesync/qa_icon.svg"
end

--- The user's custom label, or nil when the default is used.
function SimpleUI:getCustomLabel()
    return readStringSetting(self.LABEL_KEY)
end

--- The user's custom icon, or nil when the default is used.
function SimpleUI:getCustomIcon()
    return readStringSetting(self.ICON_KEY)
end

function SimpleUI:getLabel()
    return self:getCustomLabel() or self:getDefaultLabel()
end

--- The icon to show. A custom icon file that has since been removed falls
--- back to the default instead of leaving an empty slot.
function SimpleUI:getIcon()
    local custom = self:getCustomIcon()
    if custom and isUsableIcon(custom) then
        return custom
    end
    return self:getDefaultIcon()
end

--- Set the custom label; nil or blank restores the default.
function SimpleUI:setLabel(label)
    label = type(label) == "string" and label:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if label == "" then
        G_reader_settings:delSetting(self.LABEL_KEY)
    else
        G_reader_settings:saveSetting(self.LABEL_KEY, label)
    end
    self:refresh()
end

--- Set the custom icon (image path or Nerd Font sentinel); nil restores the
--- default.
--- @return boolean: false when the icon cannot be drawn by Simple UI
function SimpleUI:setIcon(icon)
    if icon == nil or icon == "" then
        G_reader_settings:delSetting(self.ICON_KEY)
    elseif isUsableIcon(icon) then
        G_reader_settings:saveSetting(self.ICON_KEY, icon)
    else
        return false
    end
    self:refresh()
    return true
end

--- Repaint Simple UI's bars and screens so a new label/icon shows at once.
function SimpleUI:refresh()
    local ok, err = pcall(function()
        local FM = package.loaded["apps/filemanager/filemanager"]
        local plugin = FM and FM.instance and FM.instance._simpleui_plugin
        if plugin and type(plugin._rebuildAllNavbars) == "function" then
            plugin:_rebuildAllNavbars()
        end
        local Screens = package.loaded["engines/sui_screen_engine"]
        if type(Screens) == "table" and type(Screens.refreshAllLiveImmediate) == "function" then
            Screens.refreshAllLiveImmediate(false)
        end
    end)
    if not ok then
        logger.warn("filesync: Simple UI refresh failed: " .. tostring(err))
    end
end

--- Build the Quick Action descriptor handed to Simple UI.
function SimpleUI:getDescriptor()
    return {
        id = self.QA_ID,
        -- Base label/icon, used by Simple UI versions without the dynamic
        -- hooks below.
        label = self:getDefaultLabel(),
        icon = self:getDefaultIcon(),
        -- Called on every render: pick up the user's customisation.
        get_label = function() return self:getLabel() end,
        get_icon = function() return self:getIcon() end,
        -- Called on every render: Simple UI dims the icon while the server is
        -- stopped, like its own Wi-Fi toggle.
        is_active = function() return isServerRunning() end,
        -- Runs without leaving the Simple UI screen, and opens widgets
        -- (battery warning, QR code) that outlive the execute() call.
        is_in_place = true,
        is_async_in_place = true,
        execute = function()
            -- Reuse the Dispatcher event so the toggle logic stays in main.lua.
            UIManager:broadcastEvent(Event:new("ToggleFileSyncServer"))
        end,
    }
end

function SimpleUI:showLabelDialog(touchmenu_instance)
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    local function done(label)
        self:setLabel(label)
        UIManager:close(dialog)
        if touchmenu_instance then touchmenu_instance:updateItems() end
    end
    dialog = InputDialog:new{
        title = _("Quick action label"),
        input = self:getLabel(),
        input_hint = self:getDefaultLabel(),
        buttons = {
            {
                {
                    text = _("Cancel"),
                    id = "close",
                    callback = function()
                        UIManager:close(dialog)
                    end,
                },
                {
                    text = _("Default"),
                    callback = function()
                        done(nil)
                    end,
                },
                {
                    text = _("Save"),
                    is_enter_default = true,
                    callback = function()
                        done(dialog:getInputText())
                    end,
                },
            },
        },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

local function showUnsupportedIcon()
    local InfoMessage = require("ui/widget/infomessage")
    UIManager:show(InfoMessage:new{
        text = _("Unsupported icon. Please choose a PNG, SVG or JPG file."),
        timeout = 3,
    })
end

--- Pick a new icon. Uses Simple UI's own icon picker (icon packs, Nerd Font
--- symbols, file browser) and falls back to KOReader's file chooser on
--- Simple UI versions without it.
function SimpleUI:chooseIcon()
    local function onSelect(icon)
        if not self:setIcon(icon) then showUnsupportedIcon() end
    end

    local QA = getQuickActions()
    if QA and type(QA.showIconPicker) == "function" then
        local ok, err = pcall(QA.showIconPicker, {
            icon = self:getCustomIcon(),
            default_label = _("Default"),
            allow_nerd = true,
            on_select = onSelect,
        })
        if ok then return end
        logger.warn("filesync: Simple UI icon picker failed: " .. tostring(err))
    end

    local PathChooser = require("ui/widget/pathchooser")
    local custom = self:getCustomIcon()
    local start_dir = custom and not isNerdIcon(custom) and custom:match("^(.*)/[^/]+$")
        or G_reader_settings:readSetting("home_dir")
        or Utils.getPluginDir()
    UIManager:show(PathChooser:new{
        select_directory = false,
        select_file = true,
        path = start_dir,
        file_filter = function(filename)
            local ext = filename:match("%.([^.]+)$")
            return ext ~= nil and ICON_EXTS[ext:lower()] == true
        end,
        onConfirm = onSelect,
    })
end

--- FileSync menu entry to customise the Quick Action. Greyed out when Simple
--- UI is not installed.
function SimpleUI:getMenuItem()
    local T = require("ffi/util").template
    return {
        text = _("Simple UI quick action"),
        help_text = _("Customize the name and icon of the FileSync quick action of the Simple UI plugin. Its icon is dimmed while the server is stopped."),
        enabled_func = function() return self:isAvailable() end,
        sub_item_table = {
            {
                text_func = function()
                    return T(_("Label: %1"), self:getLabel())
                end,
                keep_menu_open = true,
                callback = function(touchmenu_instance)
                    self:showLabelDialog(touchmenu_instance)
                end,
            },
            {
                text = _("Icon"),
                keep_menu_open = true,
                callback = function()
                    self:chooseIcon()
                end,
            },
            {
                text = _("Restore default label and icon"),
                enabled_func = function()
                    return self:getCustomLabel() ~= nil or self:getCustomIcon() ~= nil
                end,
                keep_menu_open = true,
                callback = function(touchmenu_instance)
                    self:setLabel(nil)
                    self:setIcon(nil)
                    if touchmenu_instance then touchmenu_instance:updateItems() end
                end,
            },
        },
    }
end

function SimpleUI:_scheduleRetry()
    if self._retry_scheduled or self._attempts >= self.MAX_ATTEMPTS then return end
    self._retry_scheduled = true
    UIManager:scheduleIn(self.RETRY_INTERVAL, function()
        self._retry_scheduled = false
        self:register()
    end)
end

--- Register the Quick Action with Simple UI.
--- Idempotent and safe to call when Simple UI is not installed.
--- @return boolean: true when the action is registered
function SimpleUI:register()
    if self._registered then return true end

    self._attempts = self._attempts + 1
    local QA = getQuickActions()
    if not QA then
        self:_scheduleRetry()
        return false
    end

    local ok, err = pcall(function()
        QA.register(self:getDescriptor())
        -- Simple UI memoizes the validated bottom bar tab list on first use and
        -- drops ids it does not know yet, so invalidate that cache after a late
        -- registration.
        local ok_config, Config = pcall(require, CONFIG_MODULE)
        if ok_config and type(Config) == "table" and Config.invalidateTabsCache then
            Config.invalidateTabsCache()
        end
    end)
    if not ok then
        logger.warn("filesync: Simple UI quick action registration failed: " .. tostring(err))
        return false
    end

    self._registered = true
    logger.dbg("filesync: registered Simple UI quick action")
    return true
end

return SimpleUI
