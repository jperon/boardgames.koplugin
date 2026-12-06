_ = require"gettext"
print "Board Games"
{
  name: "board_games"
  -- Version de publication : le tag GitHub `v<version>` doit etre identique
  -- (verifie par .github/workflows/release.yml). L'appstore lit aussi ce champ.
  version: "1.0.0"
  fullname: _"Board Games"
  description: _("A collection of board games: Chess, Checkers, Othello, Rithmomachia, Latrunculorum, Go and Traversal")
}
