# Board Games

Plugin KOReader réunissant Chess, Chess 960, Checkers, Dames, Othello,
Rithmomachia, Latrunculorum, Go et Traversal dans un seul menu « Board Games ».
Chess 960 n'est pas un jeu séparé : c'est le même module `board_games_chess`
ouvert avec l'option `chess960: true`, avec ses propres sauvegardes.

## Installation et construction

Copier le plugin dans `koreader/plugins/boardgames.koplugin/`. Aucun outil
système n'est nécessaire à l'exécution : `moonc` ne sert qu'au développement,
et `lpeg` est fourni par KOReader.

Sources MoonScript (`.moon`) et Lua compilé (`.lua`) sont fournis côte à côte.
Chaque module d'exécution a son `.lua.sha256` : le sha256 de son `.moon`, en 64
caractères hexadécimaux sans saut de ligne. `main.lua`, écrit à la main, installe
un chercheur générique en tête de `package.loaders` : pour un nom `a.b`, il teste
`a/b.moon` puis `a/b/init.moon`. Quand le sidecar confirme le `.lua`, il charge
ce dernier ; sinon il compile le `.moon` avec la bibliothèque MoonScript
embarquée (`moonscript.lua` et `moonscript/`, chargée seulement dans ce cas) et
réécrit au mieux le `.lua` et le sidecar. Un `.lua` périmé ou absent ne fait donc
jamais échouer le lancement ; les modules sans `.moon` sont laissés aux
chercheurs suivants. Le point d'entrée du plugin est `boardgames_main.moon`
(compilé en `boardgames_main.lua`) ; `main.lua` se termine par
`return require("boardgames_main")`.

Après avoir modifié un `.moon`, compiler puis rafraîchir les empreintes :

```
moonc boardgames_main.moon        # ou : moonc -p boardgames_main.moon > boardgames_main.lua
tools/refresh-lua.sh              # recompile TOUS les modules d'exécution + sidecars
```

`tools/refresh-lua.sh` parcourt les `.moon` récursivement, jamais `test/`,
`tools/`, `moonscript/`, `tmp/` ni `.git/` ; les `.lua` et `.lua.sha256`
réécrits doivent être commités avec le `.moon`.

Tests :

```
bash test/run.sh [nom ...]        # suite MoonScript (sans argument : tout, arene comprises)
luajit test/cache_spec.lua        # sidecars et .lua à jour (moonc requis)
test/loader_fallback.sh           # repli dans /tmp, luajit de l'émulateur
test/test_deploiement.sh          # paquet et scripts de déploiement, hors ligne
test/test_release_package.sh      # zip appstore, reproductibilité, version (< 2 s)
test/smoke_emulateur.sh chess     # émulateur KOReader sous Xvfb uniquement
```

`test/cache_spec.lua` échoue si un sidecar manque ou ne correspond pas, ou si un
`.lua` diffère de `moonc -p`. `test/loader_fallback.sh` modifie un `.moon` dans
une copie jetable sous `/tmp`, vérifie que le module chargé contient la
modification, que le sidecar est réécrit et que MoonScript vient du plugin, pas
d'une installation système. Comme `test_arene` oppose deux moteurs pendant une
dizaine de minutes, ne le lancer qu'une fois, en dernière vérification.

`tools/package-plugin.sh <destination>` prépare un paquet de déploiement propre :
`.lua` compilés, sources `.moon`, empreintes `.lua.sha256`, `moonscript.lua` et
`moonscript/`, données `*.csv` lues à l'exécution et documentation de règles,
les moteurs `bin/linux-<arch>/stockfish` et `bin/android-<abi>/libstockfish.so`.
`test/`, `tools/`, `docs/` (hors `docs/regles/`), `tmp/`, les sources de
Stockfish, les sauvegardes et réglages utilisateurs restent exclus. Le
compilateur embarqué et les sources permettent au chargeur de réparer un `.lua`
périmé ou absent directement sur la liseuse.

`tools/package-plugin.sh --zip boardgames.koplugin.zip` produit le **même**
contenu sous la racine `boardgames.koplugin/` attendue par l'appstore, de façon
reproductible (ordre trié, horodatages fixes). `_meta.lua` porte un champ
`version` : le tag de release `v<version>` doit être identique (vérifié par le
workflow). Les releases stables proviennent des tags `v*`, la préversion
`rolling` des pushes sur `master` (voir `.github/workflows/release.yml`).
