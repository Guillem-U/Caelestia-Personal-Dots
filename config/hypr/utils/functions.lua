local history_by_mon = {}
local is_cycling = false
local cycle_mon = nil
local cycle_index = 1
local check_timer_active = false

local function ws_belongs_to_mon(id, mon_name)
    if not id or id <= 0 then return false end
    if mon_name == "HDMI-A-1" then
        return id >= 11 and id <= 20
    elseif mon_name == "eDP-1" then
        return id >= 1 and id <= 10
    end
    return true
end

local function get_ws_monitor(ws)
    if ws and ws.id then
        if ws.id >= 11 and ws.id <= 20 then
            return "HDMI-A-1"
        elseif ws.id >= 1 and ws.id <= 10 then
            return "eDP-1"
        end
    end
    if ws and ws.monitor and ws.monitor ~= "" then
        return ws.monitor
    end
    local am = hl.get_active_monitor()
    return (am and am.name) or "eDP-1"
end

local function ensure_mon_history(mon_name)
    if history_by_mon[mon_name] and #history_by_mon[mon_name] > 0 then
        return history_by_mon[mon_name]
    end

    local h = {}
    local seen = {}
    local function add_ws(id)
        if ws_belongs_to_mon(id, mon_name) and not seen[id] then
            seen[id] = true
            table.insert(h, id)
        end
    end

    -- 1. Active workspace on this monitor
    for _, m in ipairs(hl.get_monitors() or {}) do
        if m.name == mon_name and m.active_workspace and m.active_workspace.id then
            add_ws(m.active_workspace.id)
        end
    end

    -- 2. Existing workspaces on this monitor
    for _, ws in ipairs(hl.get_workspaces() or {}) do
        if ws.id and ws.monitor == mon_name then
            add_ws(ws.id)
        end
    end

    -- 3. Default range for this monitor
    if mon_name == "HDMI-A-1" then
        for i = 11, 20 do add_ws(i) end
    else
        for i = 1, 10 do add_ws(i) end
    end

    history_by_mon[mon_name] = h
    return h
end

local function get_occupied_set()
    local occ = {}
    for _, w in ipairs(hl.get_windows() or {}) do
        if w.workspace and w.workspace.id and w.workspace.id > 0 then
            occ[w.workspace.id] = true
        end
    end
    return occ
end

local function rebalance_mon_history(mon_name)
    local h = ensure_mon_history(mon_name)
    local occ = get_occupied_set()
    local occupied = {}
    local empty = {}

    for _, id in ipairs(h) do
        if occ[id] then
            table.insert(occupied, id)
        else
            table.insert(empty, id)
        end
    end

    local new_h = {}
    for _, id in ipairs(occupied) do table.insert(new_h, id) end
    for _, id in ipairs(empty) do table.insert(new_h, id) end
    history_by_mon[mon_name] = new_h
    return new_h
end

hl.on("workspace.active", function(ws)
    if not ws or not ws.id or ws.id <= 0 then return end
    if is_cycling then return end

    local mon_name = get_ws_monitor(ws)
    if not ws_belongs_to_mon(ws.id, mon_name) then return end
    local h = ensure_mon_history(mon_name)

    for idx, id in ipairs(h) do
        if id == ws.id then
            table.remove(h, idx)
            break
        end
    end
    table.insert(h, 1, ws.id)
    rebalance_mon_history(mon_name)
end)

local function rebalance_all_monitors()
    if is_cycling then return end
    for mon_name, _ in pairs(history_by_mon) do
        rebalance_mon_history(mon_name)
    end
end

hl.on("window.close", rebalance_all_monitors)
hl.on("window.destroy", rebalance_all_monitors)
hl.on("window.move_to_workspace", rebalance_all_monitors)

local function check_super_release()
    local super_down = hl.is_key_down("Super_L") or hl.is_key_down("Super_R")
    if super_down then
        hl.timer(check_super_release, { timeout = 25, type = "oneshot" })
    else
        if is_cycling then
            is_cycling = false
            local h = cycle_mon and history_by_mon[cycle_mon]
            if h and cycle_index > 1 and cycle_index <= #h then
                local selected_ws = table.remove(h, cycle_index)
                table.insert(h, 1, selected_ws)
            end
            if cycle_mon then
                rebalance_mon_history(cycle_mon)
            end
            cycle_mon = nil
            cycle_index = 1
        end
        check_timer_active = false
    end
end

local function cycle_workspace(direction)
    return function()
        local mon = hl.get_active_monitor()
        local mon_name = (mon and mon.name) or "eDP-1"
        local h = ensure_mon_history(mon_name)

        local active = hl.get_active_workspace()
        local active_id = active and active.id

        if not is_cycling then
            is_cycling = true
            cycle_mon = mon_name

            if active_id and ws_belongs_to_mon(active_id, mon_name) then
                for i, id in ipairs(h) do
                    if id == active_id then
                        table.remove(h, i)
                        break
                    end
                end
                table.insert(h, 1, active_id)
            end

            h = rebalance_mon_history(mon_name)
            if h[1] == active_id then
                cycle_index = 1
            else
                -- Active workspace is empty while others have apps: start at 0 so +1 lands on h[1]
                cycle_index = (direction and direction < 0) and 2 or 0
            end
        end

        local count = #h
        if count > 1 then
            cycle_index = cycle_index + (direction or 1)
            if cycle_index > count then
                cycle_index = 1
            elseif cycle_index < 1 then
                cycle_index = count
            end

            local target_ws = h[cycle_index]
            if target_ws then
                hl.dispatch(hl.dsp.focus({ workspace = target_ws }))
            end
        end

        if not check_timer_active then
            check_timer_active = true
            hl.timer(check_super_release, { timeout = 40, type = "oneshot" })
        end
    end
end

local function goto_previous_ws()
    return cycle_workspace(1)
end

-- MRU Window Cycling within the active workspace (ALT + Tab)
local win_history = {}
local win_is_cycling = false
local win_cycle_list = {}
local win_cycle_index = 1
local win_check_timer_active = false

local function touch_win_history(addr)
    if not addr or addr == "" then return end
    for i, a in ipairs(win_history) do
        if a == addr then
            table.remove(win_history, i)
            break
        end
    end
    table.insert(win_history, 1, addr)
end

hl.on("window.active", function(win)
    if not win or not win.address then return end
    if win_is_cycling then return end
    touch_win_history(win.address)
end)

local function check_alt_release()
    local alt_down = hl.is_key_down("Alt_L") or hl.is_key_down("Alt_R")
    if alt_down then
        hl.timer(check_alt_release, { timeout = 25, type = "oneshot" })
    else
        if win_is_cycling then
            win_is_cycling = false
            local selected = win_cycle_list[win_cycle_index]
            if selected then
                touch_win_history(selected)
            end
            win_cycle_list = {}
            win_cycle_index = 1
        end
        win_check_timer_active = false
    end
end

local function cycle_window(direction)
    return function()
        if not win_is_cycling then
            local active_ws = hl.get_active_workspace()
            local ws_id = active_ws and active_ws.id
            if not ws_id then return end

            local ws_addrs = {}
            local present = {}
            for _, w in ipairs(hl.get_windows() or {}) do
                if w.workspace and w.workspace.id == ws_id and w.address then
                    present[w.address] = true
                end
            end

            local added = {}
            for _, addr in ipairs(win_history) do
                if present[addr] and not added[addr] then
                    added[addr] = true
                    table.insert(ws_addrs, addr)
                end
            end
            for addr, _ in pairs(present) do
                if not added[addr] then
                    table.insert(ws_addrs, addr)
                end
            end

            if #ws_addrs <= 1 then return end

            local active_win = hl.get_active_window()
            if active_win and active_win.address and present[active_win.address] then
                for i, addr in ipairs(ws_addrs) do
                    if addr == active_win.address then
                        if i ~= 1 then
                            table.remove(ws_addrs, i)
                            table.insert(ws_addrs, 1, active_win.address)
                        end
                        break
                    end
                end
            end

            win_is_cycling = true
            win_cycle_list = ws_addrs
            win_cycle_index = 1
        end

        local count = #win_cycle_list
        if count > 1 then
            win_cycle_index = win_cycle_index + (direction or 1)
            if win_cycle_index > count then
                win_cycle_index = 1
            elseif win_cycle_index < 1 then
                win_cycle_index = count
            end

            local target_addr = win_cycle_list[win_cycle_index]
            if target_addr then
                hl.dispatch(hl.dsp.focus({ window = "address:" .. target_addr }))
            end
        end

        if not win_check_timer_active then
            win_check_timer_active = true
            hl.timer(check_alt_release, { timeout = 25, type = "oneshot" })
        end
    end
end

local function wsaction(action, range, i)
    return function()
        local activews = hl.get_active_workspace()
        if activews then
            local id = activews.id
            local s  = (i - 1) * 10 + (id % 10)
            local t  = math.floor((id - 1) / 10) * 10 + i
            local z  = (range == "group") and s or t

            if action == "move" then
                return hl.dispatch(hl.dsp.window.move({ workspace = z }))
            else
                return hl.dispatch(hl.dsp.focus({ workspace = z }))
            end
        end
    end
end

local function resize_by_screen(x, y)
    local screen = hl.get_active_monitor()
    if screen and type(screen.width) == "number" and type(screen.height) == "number" then
        if not (x == 0 and y == 0) then
            local w = (x and x > 0) and math.floor(screen.width * x / 100) or screen.width
            local h = (y and y > 0) and math.floor(screen.height * y / 100) or screen.height
            return { x = w, y = h, relative = false }
        end
    end
end

local function resize_active_window(x, y)
    return function() -- returning the function so hl reloads everytime correctly
        local win = hl.get_active_window()
        if win and win.size then
            local w = (win.size.x * (x / 100)) or 800
            local h = (win.size.y * (y / 100)) or 600

            hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = true }))
        else
            hl.dispatch(hl.dsp.no_op())
        end
    end
end

local function resizer(window, pattern, x_percent, y_percent, actions, exact, field)
    local value = window and window[field or "title"]
    if value and string.find(value, pattern, 1, exact) then
        local disp = (type(actions) == "table") and actions or { actions }
        for _, x in ipairs(disp) do
            hl.dispatch(x)
        end

        -- Target the matched window explicitly. Without window=, resize/set_prop
        -- act on the currently focused window instead, mangling whatever tiled
        -- window happened to be focused when this matched.
        local sz = resize_by_screen(x_percent, y_percent)
        if sz then
            sz.window = window
            hl.dispatch(hl.dsp.window.resize(sz))
        end
        hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "true", window = window }))
    end
end

local function move_actions(win)
    local screen = hl.get_active_monitor()

    if screen and screen.width and screen.height and win and win.size then
        local monitor_height = screen.height / screen.scale
        local monitor_width  = screen.width / screen.scale

        local scale_factor   = (monitor_height / 4) / win.size.y

        local target_width   = win.size.x * scale_factor
        local target_height  = win.size.y * scale_factor

        local x_resize       = math.floor(math.max(200, target_width))
        local y_resize       = math.floor(math.max(150, target_height))

        local offset         = math.min(monitor_width, monitor_height) * 0.03

        local move_x         = math.floor(screen.x + monitor_width - x_resize - offset)
        local move_y         = math.floor(screen.y + monitor_height - y_resize - offset)

        return {
            hl.dsp.window.resize({ x = x_resize, y = y_resize, window = win }),
            hl.dsp.window.move({ x = move_x, y = move_y, relative = false, window = win }),
        }
    end
end

-- Toggle function
local home       = os.getenv("HOME")
local config_dir = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local json       = require("utils.json") -- rxi's peak library

-- Default config
local function default_config()
    return {
        communication = {
            whatsapp = { enable = true, match = { { class = "whatsapp" } }, move = true },
        },
        special = {
            easyeffects = {
                enable  = true,
                match   = { { class = "com.github.wwmm.easyeffects" } },
                command = { "easyeffects" },
                move    = true,
            },
        },
        music = {
            spotify = {
                enable  = true,
                match   = { { class = "spotify_player" }, { initial_title = "spotify_player" } },
                command = { "kitty", "--class", "spotify_player", "--title", "spotify_player", "-e", "spotify_player" },
                move    = true,
            },
            feishin = { enable = true, match = { { class = "feishin" } }, move = true },
        },
        sysmon = {
            btop = {
                enable  = true,
                match   = { { class = "btop", title = "btop", workspace = { name = "special:sysmon" } } },
                command = { "foot", "-a", "btop", "-T", "btop", "fish", "-C", "exec btop" },
            },
        },
        todo = {
            todoist = { enable = true, match = { { class = "todoist" } }, command = { "todoist" }, move = true },
        },
    }
end

local function merge(default_conf, user_conf)
    for category, apps in pairs(user_conf) do
        default_conf[category] = default_conf[category] or {}

        for app_name, options in pairs(apps) do
            default_conf[category][app_name] = default_conf[category][app_name] or {}

            for key, value in pairs(options) do
                default_conf[category][app_name][key] = value
            end
        end
    end
end

-- Get a field from an object. Allows mapping camelCase to snake_case fields.
local function get_field(obj, key)
    local value = obj[key]
    if value == nil and type(key) == "string" then
        value = obj[(key:gsub("(%u)", "_%1")):lower()] -- Try convert camelCase to snake_case
    end
    return value
end

local function deep_match(actual, expected)
    if type(expected) == "table" then
        if type(actual) ~= "table" and type(actual) ~= "userdata" then
            return false
        end

        for key, sub_expected in pairs(expected) do
            if not deep_match(get_field(actual, key), sub_expected) then
                return false
            end
        end
        return true
    else
        return actual and string.find(tostring(actual), tostring(expected), 1, true)
    end
end

-- "if the client is running" etc function
local function get_clients(clients, app_config, target_special)
    local matched_clients = {}
    if app_config and app_config.match then
        for _, window in ipairs(clients) do
            for _, rule in ipairs(app_config.match) do
                local is_a_match = true
                for key, expected_value in pairs(rule) do
                    if not deep_match(get_field(window, key), expected_value) then
                        is_a_match = false
                        break
                    end
                end
                if is_a_match then
                    local client_workspace = window.workspace and window.workspace.name
                    table.insert(matched_clients, {
                        window = window,
                        is_in_place = (client_workspace == "special:" .. target_special),
                    })
                    break
                end
            end
        end
        return #matched_clients > 0, matched_clients
    end
    return false, matched_clients
end

local function shell_join(argv) -- uhh praise danny for this
    local quoted = {}
    for i, arg in ipairs(argv) do
        quoted[i] = "'" .. tostring(arg):gsub("'", [['"'"']]) .. "'"
    end
    return table.concat(quoted, " ")
end

-- Merge user config with defaults
local function load_toggle_config()
    local config = default_config()

    local user_file = io.open(config_dir .. "/caelestia/cli.json", "r") -- CLI config
    if not user_file then
        return config
    end

    local content = user_file:read("*a")
    user_file:close()

    local recognized, conf_or_error = pcall(json.decode, content)
    if recognized and type(conf_or_error) == "table" then
        merge(config, conf_or_error.toggles or {})
    else
        -- Invalid cli.json: notify and fall back to defaults.
        -- conf_or_error holds the parse error (string) or a non-table value on success.
        local reason = recognized and "Expected a JSON object" or tostring(conf_or_error):gsub("^.-:%d+: ", "")
        hl.exec_cmd("caelestia shell toaster error " ..
            shell_join({ "Failed to parse CLI config", reason }) .. " error")
    end

    return config
end

-- Ensure every configured app is present on the special workspace: spawn it if
-- it isn't running, otherwise move any stray clients onto the workspace.
local function place_apps(apps, special_workspace)
    local target = "special:" .. special_workspace
    local clients = hl.get_windows() or {}

    for _, app in pairs(apps) do
        if app.enable then
            local is_running, target_clients = get_clients(clients, app, special_workspace)

            if not is_running then
                if app.command then
                    hl.dispatch(hl.dsp.exec_cmd(shell_join(app.command), { workspace = target }))
                end
            elseif app.move then
                for _, target_client in ipairs(target_clients) do
                    if not target_client.is_in_place then
                        hl.dispatch(hl.dsp.window.move({ window = target_client.window, workspace = target, follow = false }))
                    end
                end
            end
        end
    end
end

local function toggle(special_workspace)
    return function()
        if special_workspace == "specialws" then
            special_workspace = "special"
        end

        local active_workspace = hl.get_active_special_workspace()
        local on_correct_ws = active_workspace and active_workspace.name == "special:" .. special_workspace

        -- Hide workspace if already active
        if on_correct_ws then
            return hl.dispatch(hl.dsp.workspace.toggle_special(special_workspace))
        end

        -- Focus workspace before apps
        hl.dispatch(hl.dsp.focus({ workspace = "special:" .. special_workspace }))

        local apps = load_toggle_config()[special_workspace]
        if apps then
            place_apps(apps, special_workspace)
        end
    end
end

return {
    resizer              = resizer,
    resize_by_screen     = resize_by_screen,
    resize_active_window = resize_active_window,
    wsaction             = wsaction,
    goto_previous_ws     = goto_previous_ws,
    cycle_workspace      = cycle_workspace,
    cycle_window         = cycle_window,
    move_actions         = move_actions,
    toggle               = toggle,
}
