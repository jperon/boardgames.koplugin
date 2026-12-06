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

1. moteur embarqué à côté du plugin :
   - **Android** : `bin/android-<abi>/libstockfish.so` — **seule voie
     Android** ; `<abi>` vient de `android.abi`, de `uname -m` ou, en dernier
     repli, de `ffi.arch` (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`) ;
   - **tous les autres systèmes** (Linux, Kobo, Kindle, PocketBook,
     Cervantes, reMarkable) : `bin/linux-<arch>/stockfish`, avec `<arch>` =
     `armv7`, `aarch64`, `x86_64` ou `i686`, choisie par `uname -m` (repli
     `ffi.arch`) dans `bg_uci.moon` ;
   - **macOS** : aucun binaire n'est construit sous Linux/Nix ; le plugin n'y
     cherche donc qu'un `stockfish` du PATH (candidats suivants) ;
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

| Cible            | Détail                                                  |
|------------------|---------------------------------------------------------|
| `native`         | x86-64 de la machine, pour l'émulateur ; vérifie `uci` + `bench` |
| `linux-armv7`    | ARMv7-**A** hard-float statique musl, **VFPv3-D16 sans NEON/FMA ni idiv** — tourne sur tout ARMv7-A (Cortex-A8 i.MX50 inclus) ; remplace l'ancienne cible `kobo` (même binaire, pas de doublon) |
| `linux-aarch64`  | AArch64 statique musl (Linux aarch64, AppImage)          |
| `linux-x86_64`   | x86-64 statique musl (Linux de bureau, AppImage)         |
| `linux-i686`     | i686 statique musl                                       |
| `android-arm64`  | AArch64, NDK clang, API 21, PIE (exécutable)             |
| `android-armv7`  | ARMv7, NDK clang, API 21, PIE (exécutable)               |
| `android-arm64-lib` | `libstockfish.so` arm64-v8a, API 21, dlopen            |
| `android-armv7-lib` | `libstockfish.so` armeabi-v7a, API 21, dlopen          |
| `android-x86-lib`   | `libstockfish.so` x86, API 21, dlopen                   |
| `android-x86_64-lib` | `libstockfish.so` x86_64, API 21, dlopen               |
| `generique`      | chaîne fournie par l'appelant (voir ci-dessous)          |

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

Les cibles `linux-*` utilisent `zig c++` (paquet nixpkgs `zig`, déjà dans le
cache binaire) avec un triple **musl** : binaires statiques, indépendants de la
glibc de l'appareil, sans recompiler une chaîne croisée depuis les sources
(`pkgsCross.*-musl` était intraitable en CI). `tools/build-all.sh` enchaîne les
huit compilations (quatre Linux, quatre Android) en priorité basse et obtient
le **NDK stable** de nixpkgs via `androidenv.composeAndroidPackages {
includeNDK = true; }` (comme `scoretk/flake.nix`), sans préversion rc.
Exemples :

```sh
# Emulateur, sur la machine de développement (x86-64) :
tools/build-stockfish11.sh native

# Kobo / Kindle hard-float / PocketBook / reMarkable (ARMv7-A) :
nix-shell -p zig --run \
  'tools/build-stockfish11.sh linux-armv7 bin/linux-armv7/stockfish'

# Linux aarch64, x86-64 et i686 :
nix-shell -p zig --run \
  'tools/build-stockfish11.sh linux-aarch64 bin/linux-aarch64/stockfish'
nix-shell -p zig --run \
  'tools/build-stockfish11.sh linux-x86_64 bin/linux-x86_64/stockfish'
nix-shell -p zig --run \
  'tools/build-stockfish11.sh linux-i686 bin/linux-i686/stockfish'

# Tout d'un coup (CI incluse) : quatre Linux + quatre Android :
tools/build-all.sh

# Android 10+ : bibliotheque a installer DANS le plugin, pour les 4 ABI
# (ANDROID_NDK_HOME peut venir de nixpkgs/composeAndroidPackages, voir
#  build-all.sh, ou d'un NDK stable installe localement)
ANDROID_NDK_HOME=/chemin/vers/ndk-stable \
  tools/build-stockfish11.sh android-arm64-lib bin/android-arm64-v8a/libstockfish.so
ANDROID_NDK_HOME=/chemin/vers/ndk-stable \
  tools/build-stockfish11.sh android-armv7-lib bin/android-armeabi-v7a/libstockfish.so
ANDROID_NDK_HOME=/chemin/vers/ndk-stable \
  tools/build-stockfish11.sh android-x86-lib bin/android-x86/libstockfish.so
ANDROID_NDK_HOME=/chemin/vers/ndk-stable \
  tools/build-stockfish11.sh android-x86_64-lib bin/android-x86_64/libstockfish.so
```

### Pourquoi `linux-armv7` vise ARMv7-A/VFPv3-D16

Le binaire est compilé avec `zig c++ -target arm-linux-musleabihf
-mcpu=generic+v7a+vfp3d16-neon` : ARMv7-A de base, VFPv3-D16, **ni NEON, ni
FMA VFPv4, ni division entière (idiv)**. L'ancien réglage `-mcpu=cortex_a7`
émettait `Tag_FP_arch: VFPv4`, `Tag_Advanced_SIMD_arch: NEONv1 with Fused-MAC`
et `Tag_DIV_use: Allowed` : le binaire mourait en `SIGILL` sur le Cortex-A8
de l'i.MX50 des Kobo anciens, qui n'a ni VFPv4/FMA ni idiv. La cible couvre
désormais tous les ARMv7-A hard-float des liseuses (Kobo i.MX50/i.MX6,
Kindle, PocketBook, reMarkable, Cortex-A8 comme Cortex-A9), sans dégrader
les appareils plus récents. Le script vérifie les attributs avec `readelf -A`
et refuse tout binaire portant VFPv4/FMA, NEON ou `Tag_DIV_use: Allowed`.

Vérification possible sur la machine de développement (qemu émulant un
Cortex-A8) :

```sh
nix-shell -p qemu --run \
  'printf "uci\nisready\nquit\n" | qemu-arm -cpu cortex-a8 bin/linux-armv7/stockfish | grep readyok'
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
cp bin/linux-armv7/stockfish /media/onboard/koreader/stockfish
chmod +x /media/onboard/koreader/stockfish
```

Variantes utiles : `resources/bin/stockfish` près de la racine KOReader, ou
`<dossier du plugin>/bin/stockfish` pour garder le binaire à côté du plugin
(certains appareils montent la racine en lecture seule : préférez alors le
dossier utilisateur).

- **Kobo, PocketBook, reMarkable (ARMv7 hard-float)** : cible `linux-armv7`.
- **Linux aarch64 / x86-64 / i686** : cibles `linux-aarch64`, `linux-x86_64`,
  `linux-i686` ; le paquet publié contient déjà les quatre binaires.
- **Kindle** : cible `generique` avec la chaîne Kindle, binaire **statique**
  (soft-float) selon le modèle ; les modèles hard-float utilisent
  `linux-armv7`.
- **macOS** : aucun binaire n'est construit ici (pas de chaîne macOS sous
  Linux/Nix) ; installer `stockfish` dans le PATH.
- **Android** : rien à installer à la main, voir ci-dessous.

## Android : dlopen, sans APK spécifique

Depuis Android 10, `execve` d'un fichier situé dans les données de l'application
est interdit (W^X) ; `dlopen`, lui, reste autorisé. Le plugin n'attend donc
**aucun APK modifié** : il embarque sa propre bibliotheque a cote de son code.

1. Compiler `libstockfish.so` pour la bonne ABI avec `android-arm64-lib`,
   `android-armv7-lib`, `android-x86-lib` ou `android-x86_64-lib` (NDK, API 21,
   libc++ statique, `DT_NEEDED` limite à Bionic). Le patch C versionne ajoute
   `stockfish_uci_main(in_fd, out_fd)`.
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
