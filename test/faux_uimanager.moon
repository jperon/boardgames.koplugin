-- Faux UIManager pour tests purs (pas de KOReader).
--   u\scheduleIn delai, fn  -- enregistre la tâche, renvoie fn
--   u\unschedule fn         -- retire la tâche
--   u\setDirty / u\close    -- sans effet, journalisés
--   u\avancer! [max]        -- exécute les tâches planifiées jusqu'à épuisement
-- Les tâches peuvent se replanifier (sondages successifs) ; `avancer!` boucle
-- donc sur la file jusqu'à ce qu'elle soit vide ou `max` tâches exécutées.
with {}
  .nouveau = (opts={}) ->
    u = {
      planifies: {}
      dirty: {}
      fermes: {}
      taches_executees: 0
    }
    setmetatable u, __index: .methodes
    u

  .methodes =
    scheduleIn: (delai, fn) =>
      @planifies[#@planifies + 1] = {delai: delai, fn: fn}
      fn

    unschedule: (fn) =>
      reste = {}
      for p in *@planifies
        reste[#reste + 1] = p unless p.fn == fn
      @planifies = reste
      nil

    setDirty: (widget, ...) =>
      @dirty[#@dirty + 1] = widget
      true

    close: (widget) =>
      @fermes[#@fermes + 1] = widget
      true

    avancer: (max=10000) =>
      n = 0
      while #@planifies > 0 and n < max
        file = @planifies
        @planifies = {}
        for p in *file
          p.fn!
          n += 1
      @taches_executees += n
      n
