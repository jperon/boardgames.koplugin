-- test/faux_uimanager.moon
-- Faux UIManager pour tester les modules qui planifient des tâches
-- (contrôleurs d'adversaire) sans environnement KOReader.
-- Tâches collectées dans @queue ; @drain! relance tout jusqu'à vidange.
FauxUIManager = {}
FauxUIManager.__index = FauxUIManager

FauxUIManager.new = ->
  setmetatable {queue: {}, handles: 0}, FauxUIManager

FauxUIManager.scheduleIn = (ms, fn) =>
  @handles += 1
  @queue[#@queue + 1] = {h: @handles, fn: fn}
  @handles

FauxUIManager.unschedule = (handle) =>
  return unless handle
  @queue = [t for t in *@queue when t.h != handle]

-- Exécute toutes les tâches en attente, dans l'ordre, jusqu'à vidange.
FauxUIManager.drain = =>
  while #@queue > 0
    t = table.remove @queue, 1
    t.fn!

FauxUIManager.pending = => #@queue

FauxUIManager