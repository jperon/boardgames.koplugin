-- bg_annotations.moon
-- Libellés FRANÇAIS des annotations d'analyse d'un coup, PARTAGÉS entre la
-- visionneuse (bg_visionneuse, écran « Analyse ») et le plateau de jeu
-- (bg_plateau, options « Évaluer chaque coup » / « Montrer le meilleur coup »).
--
-- Module pur, sans dépendance : aucune ressource KOReader n'est requise, donc
-- il est chargeable aussi bien par la visionneuse que par la base.
--
-- =========================================================================
-- API
-- =========================================================================
--   Annotations.CLASSE_FR              table des classes -> libellé français
--   Annotations.nombre_fr v            perte écrite à la française
--   Annotations.libelle_classe a       « bon coup (−0,03) »
--
Annotations = {}

-- Libellés français des classes de bg_analyse (mêmes chaînes que celles du
-- plan, tâche 21).
Annotations.CLASSE_FR = {
  meilleur: "meilleur coup"
  excellent: "excellent"
  bon: "bon coup"
  imprecision: "imprécision"
  erreur: "erreur"
  gaffe: "gaffe"
  grand_coup: "grand coup"
  occasion_manquee: "occasion manquée"
  brillant: "brillant"
}

-- Perte écrite à la française : « (0,00) » sans signe lorsqu'elle s'annule,
-- « (−0,12) » avec le signe moins (U+2212) sinon.
Annotations.nombre_fr = (v) ->
  s = string.format("%.2f", tonumber(v) or 0)
  s = s\gsub "%.", ","
  s == "0,00" and s or "−" .. s

-- Qualification d'UN coup : « classe française (perte) », sans le camp ni le
-- meilleur coup alternatif (c'est le format de la zone de texte d'état du
-- jeu, où le camp et le coup joué sont déjà connus par ailleurs).
Annotations.libelle_classe = (a) ->
  return nil unless a and a.classe
  "#{Annotations.CLASSE_FR[a.classe] or a.classe} (#{Annotations.nombre_fr a.perte})"

{
  :Annotations
}