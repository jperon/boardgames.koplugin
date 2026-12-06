# Moteur d'échecs Stockfish 11

Le plugin joue aux échecs contre [Stockfish 11](https://github.com/official-stockfish/Stockfish/releases/tag/sf_11)
via un client UCI : `bg_uci.moon` (protocole, transport, localisation) et
`bg_uci_session.moon` (cycle de vie partagé par l'adversaire et l'analyse).
Ce binaire est un **moteur classique** : pas de réseau
NNUE, donc quelques centaines de Ko à ~1,3 Mo au lieu des plus de
100 Mo du Stockfish 18 moderne. Son ELO reste largement au-dessus de ce qu'un
joueur humain peut raisonnablement battre sur un lecteur d'ebook, et sa
légèreté le rend installable partout, y compris sur les appareils anciens ou
sans beaucoup de mémoire.

## Où le plugin cherche le binaire

**Deux candidats, un seul.** `bg_uci.moon` (`Uci.candidats!` /
`Uci.localiser_binaire!`) cherche, dans cet ordre :

1. le binaire **embarqué à côté du plugin** :
   - **Android** : `bin/android-<abi>/libstockfish.so` — **seule voie
     Android** ;
   - **tous les autres systèmes** (Linux, Kobo, Kindle, PocketBook,
     Cervantes, reMarkable) : `bin/linux-<arch>/stockfish`, avec `<arch>` =
     `armv7`, `aarch64`, `x86_64` ou `i686` ;
   - **macOS** : aucun binaire n'est construit sous Linux/Nix, donc aucun
     candidat embarqué (voir le point 2) ;
2. `stockfish` — le binaire du PATH (KOReader fait `cd` dans `<racine>/koreader`,
   mais un PATH ne dépend pas de ce répertoire). C'est la seule voie sur macOS
   et l'installation manuelle la plus simple partout ailleurs.

Le premier fichier **présent et régulier** est utilisé ; les **exécutables**
doivent en plus être exécutables. La bibliothèque Android est dispensée du bit
d'exécution : le plugin la copie dans le dossier privé de l'application avant
de la charger (voir plus bas).

L'architecture est détectée par **un seul code** : une table unique
`uname -m` → `{linux = <arch>, android = <abi>}` (`Uci.cible_machine`), un seul
repli `ffi.arch` (`Uci.cible_ffi`) quand `uname` est redéclaré par KOReader, un
seul nom d'ABI lu depuis `android.abi` sous Android, et une seule fonction
`Uci.cible!` qui construit le chemin embarqué. Il n'y a plus deux familles
parallèles de fonctions `arch_*` / `abi_*`.

### Emplacements retirés (et pourquoi)

- `resources/bin/stockfish` : héritage de `kochess.koplugin`. Aucun script de
  ce dépôt ne l'y écrit ; le garder ne servait qu'à entretenir une copie
  manuelle supplémentaire, jamais nécessaire.
- `koreader/stockfish` et `<plugin>/bin/stockfish` : deux autres copies
  manuelles, redondantes avec le binaire embarqué et avec le `stockfish` du
  PATH. Les conserver obligeait à tester plusieurs fichiers à chaque
  démarrage et à documenter trois arborescences pour le même moteur.
- `android.nativeLibraryDir/libstockfish.so` : exigeait un APK modifié que ce
  plugin n'a pas, et Android 10+ interdit de toute façon d'exécuter son
  contenu.

Ces retraits ne changent rien à l'installation recommandée : déposer le binaire
dans le paquet du plugin (emplacements embarqués) ou installer `stockfish`
dans le PATH.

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

Deux façons, une seule à choisir :

1. **Paquet du plugin (recommandé)** : copier le binaire compilé pour la bonne
   architecture dans l'arborescence du plugin, au chemin embarqué attendu, puis
   le rendre exécutable (sauf `.so` Android) :

   ```sh
   cp bin/linux-armv7/stockfish \
     <plugin>/bin/linux-armv7/stockfish
   chmod +x <plugin>/bin/linux-armv7/stockfish
   ```

   `tools/package-plugin.sh` embarque automatiquement ces deux arborescences.
2. **PATH** : installer un `stockfish` exécutable dans le PATH de l'appareil.
   C'est la voie la plus simple sur un système de bureau et la seule sur macOS
   (aucun binaire macOS n'est construit ici).

Aucun autre emplacement n'est cherché : copier le binaire à la racine de
KOReader, dans `resources/bin/` ou dans `koreader/` n'a aucun effet.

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
4. `Uci.transport_processus` est le **seul** constructeur de processus. Il
   prépare avant le fork, via `Uci.action_fils`, l'unique action qui diffère
   selon la plateforme : `execvp` d'un exécutable (Linux, Kobo, …) ou
   `dlopen(copie_privee)` + `dlsym("stockfish_uci_main")` + appel de la fonction
   (Android). Le fils fait ensuite `dup2` des tubes, exécute cette action puis
   `_exit`. La copie du `.so` est faite par le PÈRE avant le fork : après le
   fork d'un processus Android (JVM + threads), le fils ne fait QUE du natif —
   ni JNI, ni allocation Lua inutile (les noms C sont alloués avant le fork),
   jamais de retour dans la boucle de l'UIManager. Le père garde le même client
   UCI et le même transport sur toutes les plateformes.

Un moteur tué (`kill -9`) ou plante pendant une réflexion est détecté par le
tube/`waitpid` non bloquant : la session UCI partagée
(`bg_uci_session.moon`, utilisée par `adversaire_uci` et `bg_eval_uci`) reap
l'ancien fils, en ouvre un nouveau et rejoue la position, au plus une fois par
recherche. KOReader survit toujours au crash de son moteur.

## Un seul chemin de dialogue UCI

Tout ce qui dialogue avec Stockfish est dans deux modules :

- **`bg_uci.moon`** : le protocole (`uci`/`isready`, `setoption`, `position`,
  `go`, `info`, `bestmove`, `quit`) et l'unique transport à pipes + `fork` +
  `poll`. L'action du fils est le seul point de divergence Android / autres
  systèmes. C'est aussi le seul endroit où l'architecture est détectée et le
  binaire recherché.
- **`bg_uci_session.moon`** : l'unique cycle de vie d'une recherche —
  démarrage, envoi de la position et de `go`, sondages planifiés, délai minimum
  de rendu, mort du moteur et relance, annulation, erreurs et arrêt propre.
  `adversaire_uci.moon` et `bg_eval_uci.moon` n'y ajoutent que leurs crochets
  (niveau et Chess960 pour l'un, MultiPV et `go depth`/`go movetime` pour
  l'autre).

Il n'existe plus de transport « bibliothèque » parallèle, ni de boucle de
sondage propre à chaque client, ni de double détection d'architecture. Les
évaluateurs déportés (`bg_eval_fork.moon`) et le fond d'analyse
(`bg_analyse_fond.moon`) appellent ce chemin ; ils ne parlent pas au moteur
eux-mêmes. `coups_uci.moon` est purement la conversion de notation.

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
