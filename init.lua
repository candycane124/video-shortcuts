-- Tabs whose URL contains any of these are treated as "the video"
local videoSites = { "youtube.com", "learn.uwaterloo.ca", "coursera.org", "vimeo.com" }

-- JS that finds a <video> even inside shadow DOM and same-site iframes
local FIND = [==[
  function find(root){
    var v = root.querySelector('video'); if (v) return v;
    var all = root.querySelectorAll('*');
    for (var i = 0; i < all.length; i++) {
      var e = all[i];
      if (e.shadowRoot) { var r = find(e.shadowRoot); if (r) return r; }
      if (e.tagName === 'IFRAME') {
        try { var d = e.contentDocument; if (d) { var r2 = find(d); if (r2) return r2; } } catch (x) {}
      }
    }
    return null;
  }
]==]

local function videoJS(body)
  if not hs.application.get("Google Chrome") then return nil end

  local js = "(function(){" .. FIND .. " var v = find(document); if (!v) return 'none'; "
             .. body .. "})()"
  js = js:gsub("%s+", " ")

  local sites = {}
  for _, s in ipairs(videoSites) do table.insert(sites, '"' .. s .. '"') end

  local script = string.format([==[
    tell application "Google Chrome"
      repeat with w in windows
        repeat with t in tabs of w
          set u to URL of t
          repeat with s in {%s}
            if u contains (s as text) then
              set r to (execute t javascript "%s")
              if r is not "none" then return r
            end if
          end repeat
        end repeat
      end repeat
    end tell
    return ""
  ]==], table.concat(sites, ", "), js)

  local ok, result = hs.osascript.applescript(script)
  return ok and result or nil
end

local function showSpeed(result)
  local n = tonumber(result)
  if n then hs.alert.show(string.format("Speed %.2fx", n), 0.6) end
end

local SKIP = 3      -- seconds
local STEP = 0.25   -- speed increment

local function back()   videoJS("v.currentTime -= " .. SKIP .. "; return 'ok';") end
local function fwd()    videoJS("v.currentTime += " .. SKIP .. "; return 'ok';") end
local function faster() showSpeed(videoJS("v.playbackRate = Math.min(4, v.playbackRate + " .. STEP .. "); return String(v.playbackRate);")) end
local function slower() showSpeed(videoJS("v.playbackRate = Math.max(0.25, v.playbackRate - " .. STEP .. "); return String(v.playbackRate);")) end
local function reset()  showSpeed(videoJS("v.playbackRate = 1; return String(v.playbackRate);")) end
local function toggle() videoJS("if (v.paused) { v.play(); } else { v.pause(); } return 'ok';") end

local c = {"ctrl"}
hs.hotkey.bind(c, ",", back)        -- Ctrl+,  back 3s
hs.hotkey.bind(c, ".", fwd)         -- Ctrl+.  forward 3s
hs.hotkey.bind(c, "-", slower)      -- Ctrl+-  slower
hs.hotkey.bind(c, "=", faster)      -- Ctrl+=  faster
hs.hotkey.bind(c, "0", reset)       -- Ctrl+0  back to 1x
hs.hotkey.bind({"ctrl", "alt"}, "space", toggle)  -- backup play/pause (F8 still works)