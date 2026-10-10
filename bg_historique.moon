-- bg_historique.moon
-- Fondation partagee : pile d'instantanets d'une partie, pour l'annulation.
-- Logique PURE (aucun require KOReader), testable sans emulateur.
--
--   H = Historique.nouveau borne       -- borne par défaut : 300
--   H\pousser instantane               -- instantané = chaîne (jeu\exporter!)
--   H\annuler!                         -- retire et renvoie le dernier instantané,
--                                      -- ou nil si la pile est vide
--   H\peut_annuler!                    -- la pile contient-elle un instantané ?
--   H\vider!                           -- vide la pile
--   H\taille!                          -- nombre d'instantanés empilés
--
-- Convention d'usage : on empile l'état AVANT chaque coup ; annuler! restaure
-- donc l'état précédent en dépilant. La borne (300 par défaut) élimine les
-- instantanés les plus anciens.
Historique = {}
Historique.__index = Historique

Historique.BORNE = 300

Historique.nouveau = (borne) ->
  setmetatable {
    borne: borne or Historique.BORNE
    t: {}
  }, Historique

Historique.pousser = (instantane) =>
  @t[#@t + 1] = instantane
  while #@t > @borne
    table.remove @t, 1
  instantane

Historique.annuler = =>
  n = #@t
  return nil if n == 0
  table.remove @t, n

Historique.peut_annuler = => #@t > 0

Historique.vider = =>
  @t = {}
  true

Historique.taille = => #@t

{
  :Historique
}