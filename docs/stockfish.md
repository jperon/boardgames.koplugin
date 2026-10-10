# Moteur d'échecs Stockfish 11

Le plugin joue aux échecs contre [Stockfish 11](https://github.com/official-stockfish/Stockfish/releases/tag/sf_11)
via un client UCI (`bg_uci.moon`). Ce binaire est un **moteur classique** : pas
de réseau NNUE, donc quelques centaines de Ko à ~1,3 Mo au lieu des plus de
100 Mo du Stockfish 18 moderne. Son ELO reste largement au-dessus de ce qu'un
joueur humain peut raisonnablement battre sur un lecteur d'ebook, et sa
légèreté le rend installable partout, y compris sur les appareils anciens ou
sans beaucoup de mémoire.

## Où le plugin cherche le binaire

Par ordre de priorité (`bg_uci.moon`, `Uci.candidats!`) :

1. `libstockfish.so` dans le répertoire des bibliothèques natives Android
   (`android.nativeLibraryDir`) — emplacement de l'APK ;
2. `resources/bin/stockfish` — emplacement hérité de `kochess.koplugin` ;
3. `stockfish` — relatif au répertoire de lancement (KOReader fait `cd` dans
   `<racine>/koreader`) ;
4. `koreader/stockfish` — même idée, chemin explicite ;
5. `<répertoire du plugin>/bin/stockfish` — installation manuelle à côté du
   plugin.

Le premier fichier **présent, régulier et exécutable** est utilisé.

## Compiler le binaire

Le script `tools/build-stockfish11.sh` compile le tag officiel `sf_11`
téléchargé une seule fois (vérifié par sha256) :

```sh
tools/build-stockfish11.sh <cible> [destination]
```

Cibles :

| Cible            | Sortie mesurée    | Détail                                    |
|------------------|-------------------|-------------------------------------------|
| `native`         | 354 Kio (362 768 o)  | x86-64, pour l'émulateur ; vérifie `uci` + `bench` |
| `kobo`           | 1270 Kio (1 301 212 o) | ARMv7 **hard-float statique** (koxtoolchain `arm-kobo-linux-gnueabihf`) |
| `android-arm64`  | 1037 Kio (1 062 424 o) | AArch64, NDK clang, API 21, PIE (libc++ statique) |
| `android-armv7`  | 908 Kio (930 652 o)  | ARMv7, NDK clang, API 21, PIE (libc++ statique) |
| `generique`      | —                 | chaîne fournie par l'appelant (voir ci-dessous) |

La destination par défaut est `./stockfish-<cible>`. Le script échoue si le
binaire dépasse **3 Mo** ou si l'architecture lue par `readelf -h` n'est pas
celle attendue.

Exemples :

```sh
# Emulateur, sur la machine de développement (x86-64) :
tools/build-stockfish11.sh native

# Kobo : indiquer où trouver le koxtoolchain si son bin n'est pas dans le PATH
KOBO_TOOLCHAIN_BIN=/opt/x-tools/arm-kobo-linux-gnueabihf/bin \
  tools/build-stockfish11.sh kobo ./stockfish-kobo

# Android (NDK requis) :
ANDROID_NDK_HOME=$HOME/Android/Sdk/ndk/26.1.10909125 \
  tools/build-stockfish11.sh android-arm64 ./stockfish-aarch64
```

### Chaînes non présentes ici : cible `generique`

Pour Kindle (soft-float), PocketBook, reMarkable, etc., dont la chaîne n'est
pas installée sur cette machine, le script s'appuie sur les variables
`CXX`, `ARCH`, `COMP`, `EXTRACXXFLAGS`, `EXTRALDFLAGS` fournies par
l'appelant (elles sont passées telles quelles au `Makefile` de Stockfish) :

```sh
# Kindle (Kindle 4 et compatibles, ARM soft-float), exemple :
ARCH=armv7 COMP=gcc \
  CXX=arm-kindle5-linux-gnueabi-g++ \
  EXTRALDFLAGS="-static" \
  tools/build-stockfish11.sh generique ./stockfish-kindle
```

Adaptez le préfixe et les drapeaux à la chaîne et à l'appareil visés
(`arm-linux-gnueabihf` pour la plupart des PocketBook/reMarkable récents,
`arm-none-linux-gnueabi` pour les Kindle anciens, etc.).

## Installation manuelle

Copier le binaire compilé pour la bonne architecture à l'un des emplacements
cherchés par le plugin, puis le rendre exécutable :

```sh
# Exemple KOReader installé dans /media/onboard/koreader (chemin courant
# = <racine>/koreader au lancement) :
cp stockfish-kobo /media/onboard/koreader/stockfish
chmod +x /media/onboard/koreader/stockfish
```

Variantes utiles : `resources/bin/stockfish` près de la racine KOReader, ou
`<dossier du plugin>/bin/stockfish` pour garder le binaire à côté du plugin
(certains appareils montent la racine en lecture seule : préférez alors le
dossier utilisateur).

- **Kobo** : cible `kobo` (ARMv7 hard-float statique) — le plus courant.
- **Kindle** : cible `generique` avec la chaîne Kindle, binaire **statique**
  (soft-float) selon le modèle.
- **PocketBook / reMarkable** : cible `generique` avec la chaîne
  `arm-linux-gnueabihf` (hard-float) et un binaire statique.
- **Android** : rien à installer à la main, voir ci-dessous.

## Android

Le binaire est embarqué dans l'APK sous le nom `libstockfish.so` (le
chargeur Android n'exécute des fichiers de l'espace applicatif que sous ce
nom, contrainte W^X depuis Android 10). Le script de construction
`platform/android/fetch-stockfish.sh` du dépôt KOReader compile Stockfish 11
pour l'ABI demandée (`arm64-v8a` ou `armeabi-v7a`) avec le NDK et la dépose
dans `libs/libstockfish.so`. Les autres ABI sont ignorées (message + `exit 0`).
Le résultat (~0,9 à 1,1 Mo) remplace l'ancien téléchargement du Stockfish 18
officiel (>100 Mo).

## Pourquoi la version 11

- **Classique, sans NNUE** : le réseau de neurones du Stockfish moderne pèse
  plus de 100 Mo. Stockfish 11 tient en ~1 Mo, ce qui est négligeable dans un
  APK ou sur la mémoire d'une liseuse.
- **ELO honnête** : assez fort pour offrir une opposition crédible à tous les
  niveaux du plugin, sans prétendre au niveau d'un moteur de compétition.
- **Portable** : se compile en statique et sans dépendance exotique sur toutes
  les cibles KOReader (Kobo, Kindle, PocketBook, reMarkable, Android), là où
  les versions récentes exigent le réseau NNUE et bien plus de mémoire.
