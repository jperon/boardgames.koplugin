local io
io = _G.io
local HERITAGE = {
  init = true,
  handleEvent = true,
  handleInput = true,
  onShow = true,
  onCloseWidget = true,
  onInput = true,
  onTap = true,
  onTapClose = true,
  onHold = true,
  onSwipe = true,
  onTwoFingerTap = true,
  onMenuHold = true,
  onHelp = true,
  paintTo = true,
  free = true,
  close = true,
  getGes = true,
  registerTouchZones = true,
  unregisterTouchZones = true,
  setTouchZones = true,
  multiForward = true,
  forwardEvent = true,
  getInnerContainer = true,
  getSize = true,
  addWidget = true,
  setModal = true,
  getModal = true,
  isModal = true,
  hasFocus = true,
  resetLayout = true,
  onFocus = true,
  onSetDimensions = true,
  onResize = true,
  onBackground = true,
  onForeground = true,
  onDispatcherRefresh = true,
  ui = true,
  parent = true,
  ges_events = true,
  screen = true,
  dimen = true,
  board = true
}
local lignes_de
lignes_de = function(texte)
  return (texte .. "\n"):gmatch("(.-)\n")
end
local collecter_definitions
collecter_definitions = function(texte)
  local defs = { }
  for ligne in lignes_de(texte) do
    local _continue_0 = false
    repeat
      if ligne:match("^%s*%-%-") then
        _continue_0 = true
        break
      end
      local nom = ligne:match("^%s*%.([%w_]+)%s*=")
      if not nom then
        nom = ligne:match("^%s*@([%w_]+)%s*=")
      end
      if not nom then
        nom = ligne:match("^%s*([%w_]+)%s*:")
      end
      if nom then
        defs[nom] = true
      end
      if ligne:match("^%s*@.*=") then
        for p in ligne:gmatch("@([%w_]+)") do
          defs[p] = true
        end
      end
      for params in ligne:gmatch("%(([^()]-@[%w_]+[^()]-)%)") do
        for p in params:gmatch("@([%w_]+)") do
          defs[p] = true
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return defs
end
local collecter_acces
collecter_acces = function(texte)
  local acces = { }
  local num = 0
  for ligne in lignes_de(texte) do
    local _continue_0 = false
    repeat
      num = num + 1
      if ligne:match("^%s*%-%-") then
        _continue_0 = true
        break
      end
      for nom in ligne:gmatch("@([%w_]+)") do
        if not (acces[nom]) then
          acces[nom] = {
            lignes = { }
          }
        end
        acces[nom].lignes[#acces[nom].lignes + 1] = num
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return acces
end
local auditer
auditer = function(chemin)
  local f = io.open(chemin, "r")
  if not (f) then
    return { }
  end
  local texte = f:read("*a")
  f:close()
  local defs = collecter_definitions(texte)
  local acces = collecter_acces(texte)
  local anomalies = { }
  for nom, info in pairs(acces) do
    local _continue_0 = false
    repeat
      if defs[nom] then
        _continue_0 = true
        break
      end
      if HERITAGE[nom] then
        _continue_0 = true
        break
      end
      anomalies[#anomalies + 1] = {
        nom,
        info.lignes
      }
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  table.sort(anomalies, function(a, b)
    return a[1] < b[1]
  end)
  return anomalies
end
local fichiers = {
  ...
}
if #fichiers == 0 then
  for nom in io.popen("ls board_games_*.moon"):lines() do
    fichiers[#fichiers + 1] = nom
  end
end
local total = 0
for _index_0 = 1, #fichiers do
  local chemin = fichiers[_index_0]
  local anomalies = auditer(chemin)
  if #anomalies == 0 then
    print("OK  " .. tostring(chemin))
  else
    print("!!  " .. tostring(chemin))
    for _index_1 = 1, #anomalies do
      local _des_0 = anomalies[_index_1]
      local nom, lignes
      nom, lignes = _des_0[1], _des_0[2]
      total = total + 1
      local num_p = table.concat((function()
        local _accum_0 = { }
        local _len_0 = 1
        for _index_2 = 1, #lignes do
          local l = lignes[_index_2]
          _accum_0[_len_0] = tostring(l)
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)(), ",")
      print("      appels sur @" .. tostring(nom) .. " sans définition (lignes " .. tostring(num_p) .. ")")
    end
  end
end
print("Anomalies : " .. tostring(total))
return os.exit(total > 0 and 1 or 0)
