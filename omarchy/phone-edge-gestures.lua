-- Hyprland still sees touchpad gestures while Deskflow captures input.
-- The bridge socket accepts these only while the phone owns input.
local home = os.getenv("HOME")
if not home then return end
local send = "'" .. (home .. "/.local/lib/phone-edge/phone-edge-gesture"):gsub("'", "'\\''") .. "'"

for direction, command in pairs({ up = "u", down = "d", left = "l", right = "r" }) do
  if _G.omarchy_default_gestures ~= false then
    hl.gesture({ fingers = 3, direction = direction, action = "unset" })
  end

  local horizontal = direction == "left" or direction == "right"
  local sign = direction == "left" and -1 or 1
  local distance = 0
  local action = {
    finish = function(event)
      if event.cancelled then return end
      local suffix = ""
      if horizontal then
        -- One switch for a short swipe, more Tab presses for longer swipes.
        suffix = tostring(math.min(5, 1 + math.floor(math.max(0, distance) / 90)))
      end
      hl.exec_cmd(send .. " " .. command .. suffix)
    end,
  }
  if horizontal then
    action.start = function() distance = 0 end
    action.update = function(event) distance = distance + sign * event.delta.x end
  end

  hl.gesture({ fingers = 3, direction = direction, action = action })
end
