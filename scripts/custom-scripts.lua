-- Misc small helpers: show active shaders, smart paste from clipboard.
-- Copyright (c) 2026 taitoz
-- SPDX-License-Identifier: GPL-3.0-or-later
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.

-- 1. Show active shaders (clean, one per line)
mp.register_script_message("show-shaders", function()
    local shaders = mp.get_property_native("glsl-shaders")
    if not shaders or #shaders == 0 then
        mp.osd_message("No shaders active", 3)
        return
    end
    local names = {}
    for _, path in ipairs(shaders) do
        names[#names + 1] = "• " .. (path:match("([^/\\]+)$") or path)
    end
    mp.osd_message(table.concat(names, "\n"), 5)
end)

-- 2. Smart Paste (strips Windows "Copy as path" quotes, trims, prevents crashes)
mp.register_script_message("smart-paste", function(mode)
    -- Refresh the property; required because clipboard-monitor defaults to no
    mp.commandv("update-clipboard", "text", "500")

    local text = mp.get_property("clipboard/text")
    if text then text = text:match("^%s*(.-)%s*$") end -- trim
    if not text or text == "" then
        mp.osd_message("Clipboard empty!")
        return
    end

    -- Safely strip a surrounding pair of double quotes
    if #text > 1 and text:sub(1, 1) == '"' and text:sub(-1) == '"' then
        text = text:sub(2, -2)
    end

    local append = (mode == "append")
    mp.commandv("loadfile", text, append and "append-play" or "replace")
    mp.osd_message(append and "Added to playlist" or "Playing from clipboard")
end)

-- 3. PiP toggle (switches between the [pip] and [pip-off] profiles)
local pip_on = false
mp.register_script_message("toggle-pip", function()
    pip_on = not pip_on
    mp.commandv("apply-profile", pip_on and "pip" or "pip-off")
    mp.osd_message("PiP: " .. (pip_on and "on" or "off"))
end)
