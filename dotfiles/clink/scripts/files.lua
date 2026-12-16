local data = os.getenv("XDG_DATA_HOME")
if data then os.setenv("_ZO_DATA_DIR", path.join(data, "zoxide")) end

-- Clink's upstream fzf.lua reads these variables when a key is pressed.
local exclude = " --hidden --exclude .git --exclude node_modules"
local files = "fd --type f" .. exclude
local dirs = "fd --type d" .. exclude
local preview = '--preview "preview.cmd {}"'

os.setenv("BAT_THEME", "ansi")
os.setenv("FZF_DEFAULT_OPTS", table.concat({
    "--height=70% --layout=reverse --border=rounded --info=inline --cycle",
    "--preview-window=right,55%,border-left,wrap --bind=ctrl-/:toggle-preview",
}, " "))
os.setenv("FZF_DEFAULT_COMMAND", files)
os.setenv("FZF_CTRL_T_COMMAND", files)
os.setenv("FZF_ALT_C_COMMAND", dirs)
os.setenv("FZF_ALT_C_OPTS", preview)

-- Drop file selections and block acceptance until the new list has loaded.
local function destination(key, prompt, command)
    return '--bind "' .. key .. ':unbind(enter,double-click)+clear-query+clear-multi'
        .. '+change-multi(0)+change-prompt(' .. prompt .. '/ )+reload(' .. command .. ')"'
end

os.setenv("FZF_CTRL_T_OPTS", table.concat({
    preview, '--prompt "file/ "',
    '--bind "enter:accept,double-click:accept,load:rebind(enter,double-click)"',
    -- A final / survives Windows argument quoting on directories with spaces.
    destination("alt-d", "dir", dirs .. " --path-separator /"),
    destination("alt-z", "z", "zoxide query -l"),
}, " "))
