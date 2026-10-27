-- bg_rotation.moon
-- Utilitaire GENERIQUE de dessin de piece tournee de 180 degres.
-- Reutilisable par tout futur jeu : quand le joueur assis EN HAUT doit lire
-- la position (ctx.pieces_tournees, calcule par bg_plateau), les pieces sont
-- blittees tournees au lieu d'etre redessinees dans l'autre sens.
--
-- API :
--   Rot.blit_tourne bb, sprite_bb, cx, cy, cache
--     Blitte une copie tournee de 180 degres de `sprite_bb`
--     (`sprite_bb\rotatedCopy 180`), centree en (cx, cy). `cache` est une
--     table OPTIONNELLE fournie par l'appelant : la copie tournee y est
--     memorisee par sprite source (pas de recreation a chaque redessin) et
--     n'est PAS liberee ; sans cache, la copie est liberee apres le blit.
--   Rot.dessiner_tourne bb, w, h, cx, cy, fond, fn
--     Cree un Blitbuffer temporaire w x h (meme type que bb, ou TYPE_BB8),
--     le remplit de `fond`, appelle `fn tmp, w/2, h/2` pour y dessiner la
--     piece centree, puis blitte la copie tournee centree en (cx, cy) ;
--     libere le temporaire et sa copie tournee.

Blitbuffer = require "ffi/blitbuffer"
import floor from math

Rot = {}

-- Blitte `sprite_bb` tourne de 180 degres, centre en (cx, cy).
Rot.blit_tourne = (bb, sprite_bb, cx, cy, cache) ->
  rs = nil
  if cache
    rs = cache[sprite_bb]
    unless rs
      rs = sprite_bb\rotatedCopy 180
      cache[sprite_bb] = rs
  else
    rs = sprite_bb\rotatedCopy 180
  bb\blitFrom rs, floor(cx - rs\getWidth! / 2), floor(cy - rs\getHeight! / 2)
  unless cache
    rs\free! if rs.free
  nil

-- Dessine `fn` dans un tampon w x h rempli de `fond`, puis blitte le tampon
-- tourne de 180 degres, centre en (cx, cy). `fn` recoit (tmp, cx_tmp, cy_tmp)
-- = le centre du tampon ; les coordonnees qu'elle trace sont donc RELATIVES
-- au tampon (decaler de -rect.x / -rect.y si elles etaient absolues).
Rot.dessiner_tourne = (bb, w, h, cx, cy, fond, fn) ->
  type = Blitbuffer.TYPE_BB8
  type = bb\getType! if bb.getType
  tmp = Blitbuffer.new w, h, type
  tmp\fill fond
  fn tmp, floor(w / 2), floor(h / 2)
  rs = tmp\rotatedCopy 180
  bb\blitFrom rs, floor(cx - w / 2), floor(cy - h / 2)
  rs\free! if rs.free
  tmp\free! if tmp.free
  nil

Rot
