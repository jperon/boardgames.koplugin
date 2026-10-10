-- Faux UIManager pour tests purs (pas de KOReader). Version unifiée (U1 + U2).
--   u\scheduleIn delai, fn  -- enregistre la tâche {delai, fn}, renvoie fn
--   u\unschedule fn         -- retire la tâche (fn ou valeur renvoyée par scheduleIn)
--   u\setDirty / u\close    -- sans effet, journalisés (u.dirty, u.fermes)
--   u\avancer! [max]        -- exécute les tâches planifiées jusqu'à épuisement
--   u\drain!                -- alias de avancer!
--   u\pending!              -- nombre de tâches en attente
--   u\avancer_temps dt_s    -- avance l'horloge virtuelle (u.temps) de dt_s et
--                              exécute les tâches échues (échéance <= temps) ;
--                              sert à tester les délais sans attendre pour de vrai.
-- Les tâches sont dans u.planifies, aussi accessible sous le nom u.queue (même table).
with {}
  .nouveau = (opts={}) ->
    file = {}
    u = {
      planifies: file
      queue: file
      dirty: {}
      fermes: {}
      taches_executees: 0
      temps: 0
    }
    setmetatable u, __index: .methodes
    u

  .new = .nouveau

  .methodes =
    scheduleIn: (delai, fn) =>
      @planifies[#@planifies + 1] = {delai: delai, fn: fn, echeance: @temps + delai}
      fn

    unschedule: (fn) =>
      return nil unless fn
      i = 1
      while i <= #@planifies
        if @planifies[i].fn == fn
          table.remove @planifies, i
        else
          i += 1
      nil

    setDirty: (widget, ...) =>
      @dirty[#@dirty + 1] = widget
      true

    close: (widget) =>
      @fermes[#@fermes + 1] = widget
      true

    pending: => #@planifies

    avancer: (max=10000) =>
      n = 0
      while #@planifies > 0 and n < max
        p = table.remove @planifies, 1
        p.fn!
        n += 1
      @taches_executees += n
      n

    drain: (max) => @avancer max

    -- Avance l'horloge virtuelle de `dt_s` secondes, puis exécute les tâches
    -- dont l'échéance est atteinte (y compris celles replanifiées en cours).
    avancer_temps: (dt_s) =>
      @temps += dt_s
      n = 0
      encore = true
      while encore
        encore = false
        i = 1
        while i <= #@planifies
          if (@planifies[i].echeance or 0) <= @temps
            p = table.remove @planifies, i
            p.fn!
            n += 1
            encore = true
          else
            i += 1
      @taches_executees += n
      n
