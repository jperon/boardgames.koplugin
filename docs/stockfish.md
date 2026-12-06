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

1. `<répertoire du plugin>/bin/android-<abi>/libstockfish.so` — **seule voie
   Android** ; `<abi>` vient de `android.abi`, de `uname -m` ou, en dernier
   repli, de `ffi.arch` (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`) ;
2. `resources/bin/stockfish` — emplacement hérité de `kochess.koplugin` ;
3. `stockfish` — relatif au répertoire de lancement (KOReader fait `cd` dans
   `<racine>/koreader`) ;
4. `koreader/stockfish` — même idée, chemin explicite ;
5. `<répertoire du plugin>/bin/stockfish` — installation manuelle à côté du
   plugin.

Le premier fichier **présent et régulier** est utilisé ; les **exécutables**
doivent en plus être executables. La bibliotheque Android est dispensee du bit
d'exécution : le plugin la copie dans le dossier prive de l'application avant
de la charger (voir plus bas). L'ancien candidat
`android.nativeLibraryDir/libstockfish.so` a ete **retire** : il exigeait un APK
specifique que ce plugin n'a pas, et Android 10+ interdit d'execver son contenu
de toute facon.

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
| `android-arm64-lib` | 1274 Kio (1 304 944 o) | `libstockfish.so` AArch64, API 21, dlopen |
| `android-armv7-lib` | 1108 Kio (1 135 020 o) | `libstockfish.so` ARMv7, API 21, dlopen |
| `generique`      | —                 | chaîne fournie par l'appelant (voir ci-dessous) |

Les deux cibles `*-lib` appliquent le patch versionne
`tools/stockfish11-uci-entry.patch` (empreinte epinglee dans le script) au tag
`sf_11` deja verifie par sha256. Elles ajoutent l'entree C
`int stockfish_uci_main(int in_fd, int out_fd)` : `dup2` des descripteurs puis
boucle UCI normale. Le script verifie le symbole exporte, l'architecture et la
liste `DT_NEEDED` (uniquement `libc`, `libm`, `libdl`, et eventuellement
`liblog`) avant d'installer le `.so`. Les cibles executables ne sont pas
patchees : leurs binaires restent ceux du tag officiel.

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

# Android (NDK requis) : executable (liseuse autre que Android moderne)
ANDROID_NDK_HOME=$HOME/Android/Sdk/ndk/26.1.10909125 \
  tools/build-stockfish11.sh android-arm64 ./stockfish-aarch64

# Android 10+ : bibliotheque a installer DANS le plugin
ANDROID_NDK_HOME=$HOME/Android/Sdk/ndk/26.1.10909125 \
  tools/build-stockfish11.sh android-arm64-lib ./libstockfish.so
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

## Android : dlopen, sans APK spécifique

Depuis Android 10, `execve` d'un fichier situé dans les données de l'application
est interdit (W^X) ; `dlopen`, lui, reste autorisé. Le plugin n'attend donc
**aucun APK modifié** : il embarque sa propre bibliotheque a cote de son code.

1. Compiler `libstockfish.so` pour la bonne ABI avec `android-arm64-lib` ou
   `android-armv7-lib` (NDK, API 21, libc++ statique, `DT_NEEDED` limite à
   Bionic). Le patch C versionne ajoute `stockfish_uci_main(in_fd, out_fd)`.
2. Copier le resultat dans
   `<plugin>/bin/android-<abi>/libstockfish.so` (`arm64-v8a`, `armeabi-v7a`,
   `x86` ou `x86_64`). `tools/package-plugin.sh` embarque ce dossier dans le
   paquet de deploiement ; `tools/deploy-android.sh` le pousse avec le reste du
   plugin.
3. Le plugin ne peut pas charger ce `.so` directement : KOReader est installe
   sous `/sdcard`, monte en `noexec` (un `dlopen(chemin)` echoue avec EACCES), et
   le seccomp de l'application interdit `memfd_create` (syscall 319, SIGSYS).
   Cote Lua, `Uci.bibliotheque_privee` copie donc le `.so` **une seule fois**
   (tant que la taille ne change pas) dans `android.dir`, le dossier prive de
   l'application fourni par le frontend KOReader, ou le chargement est autorise.
4. `Uci.transport_processus` reconnait le `.so` sur Android et fork un
   **processus enfant persistant** : le fils fait `dup2` des tubes,
   `dlopen(copie_privee)`, `dlsym("stockfish_uci_main")`, appelle la fonction
   puis `_exit`. La copie est faite par le PERE avant le fork : apres le fork
   d'un processus Android (JVM + threads), le fils ne fait QUE du natif — ni
   JNI, ni allocation Lua inutile (les noms C sont alloues avant le fork),
   jamais de retour dans la boucle de l'UIManager. Le pere garde le client UCI
   actuel : memes tubes, memes délais, `waitpid`, et `kill` en dernier recours.
   Sur Kobo et partout ailleurs, la voie `fork`/`execvp` reste strictement
   inchangee.

Un moteur tue (`kill -9`) ou plante pendant une reflexion est detecte par le
tube/`waitpid` non bloquant : `adversaire_uci` (et `bg_eval_uci` pour l'analyse)
reap l'ancien fils, en ouvre un nouveau et rejoue la position, au plus une fois
par recherche. KOReader survit toujours au crash de son moteur.

Verification reelle effectuee sur `hibreak.y:5555` (arm64-v8a, API 34,
KOReader `org.koreader.launcher`) : programme d'essai NDK dans `/data/local/tmp`
(`fork` + `dlopen` + `uci`/`isready`/`position startpos`/`go depth 12`), puis
partie contre la machine dans KOReader et `kill -9` du fils pendant une
reflexion (SIGKILL envoye depuis le processus de l'app, seul habilité a tuer
son propre fils) : le journal montre « moteur relance apres la mort du
processus » puis un nouveau coup machine. `/data/local/tmp` et le dossier
d'essai sous `/sdcard/koreader` sont nettoyes apres l'essai.

## Pourquoi la version 11

- **Classique, sans NNUE** : le réseau de neurones du Stockfish moderne pèse
  plus de 100 Mo. Stockfish 11 tient en ~1 Mo, ce qui est négligeable dans un
  APK ou sur la mémoire d'une liseuse.
- **ELO honnête** : assez fort pour offrir une opposition crédible à tous les
  niveaux du plugin, sans prétendre au niveau d'un moteur de compétition.
- **Portable** : se compile en statique et sans dépendance exotique sur toutes
  les cibles KOReader (Kobo, Kindle, PocketBook, reMarkable, Android), là où
  les versions récentes exigent le réseau NNUE et bien plus de mémoire.
