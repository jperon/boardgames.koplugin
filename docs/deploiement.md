# Déploiement du plugin Board Games sur Android

Deux choses distinctes se déploient sur l'appareil :

1. **l'APK KOReader**, qui contient le moteur (dont Stockfish, voir
   `docs/stockfish.md`) ;
2. **le plugin `boardgames.koplugin`** (ce dépôt), poussé séparément.

> **Les plugins personnalisés ne sont PAS embarqués dans l'APK.** Un APK
> fraîchement installé ne contient donc pas ce plugin : il faut le pousser
> après (ou avoir mis à jour le dossier `custom_plugins/` avant de construire
> l'APK). Inversement, **un APK ancien déjà installé peut embarquer une
> ancienne copie du plugin** sous `custom_plugins/`, copiée dans l'espace de
> l'application ; cette copie interne **masque** celle poussée dans
> `/sdcard/koreader/plugins/`. Si le plugin poussé « ne change rien », c'est
> presque toujours qu'un ancien APK contient une vieille copie : **installer le
> nouvel APK** (construit sans ce plugin, ou avec la bonne version) pour lever
> le masquage.

> **Le déploiement sur un appareil réel ne se fait qu'avec l'accord explicite
> de l'utilisateur.** Les scripts sont sûrs par défaut (simulation), mais toute
> exécution réelle (`--oui`) modifie un appareil qui peut contenir des données
> personnelles : on ne la lance qu'après confirmation.

## 1. Installer l'APK KOReader

L'APK se construit depuis le dépôt KOReader principal (`platform/android/`) :

```sh
cd /chemin/vers/koreader
./kodev release android --full   # ou la procédure de build Android habituelle
```

Puis, pour un appareil connecté en USB (débogage USB activé) ou en réseau :

```sh
adb install -r /chemin/vers/koreader-android-arm64.apk
```

`-r` réinstalle en conservant les données si la signature est identique.
Sélectionner l'APK correspondant à l'architecture de l'appareil
(`arm64-v8a` ou `armeabi-v7a`).

## 2. Préparer et pousser le plugin

### Publication automatique (appstore)

Le workflow `.github/workflows/release.yml` publie **un seul** asset
`boardgames.koplugin.zip`, avec le dossier racine `boardgames.koplugin/` attendu
par l'appstore. Il construit dans Nix (`cachix/install-nix-action`) les quatre
exécutables `bin/linux-<arch>/stockfish` et les quatre
`bin/android-<abi>/libstockfish.so`, via `tools/build-all.sh`, puis appelle
`tools/package-plugin.sh --zip`. Aucun test n'y est lancé.

- Un tag `v<version>` crée une release **stable**, après vérification que
  `<version>` est exactement le champ `version` de `_meta.moon` (et de
  `_meta.lua` compilé).
- Un push sur `master` crée/déplace le tag `rolling` sur le commit, remplace
  l'asset (`gh release upload --clobber`) et maintient la release en
  **préversion** (`gh release edit --prerelease`). L'appstore la liste à part.

Pour reproduire le zip localement :

```sh
tools/build-all.sh                              # une fois par cible
tools/package-plugin.sh --zip boardgames.koplugin.zip
```

### 2a. Construire un paquet propre

`tools/package-plugin.sh` rassemble **uniquement** ce dont KOReader a besoin
à l'exécution (fichiers `.lua` compilés de la racine, `_meta.lua`, `main.lua`,
données `*.csv`, moteurs `bin/linux-<arch>/stockfish` et
`bin/android-<abi>/libstockfish.so`, dossier `icons/` s'il existe) **plus la documentation de
règles lisible sur la liseuse** : tous les `*.md` de la racine sauf les
documents de développement (`AGENTS.md`, `MOONSCRIPT.md`) et tous les
`docs/regles/*.md`, l'arborescence relative étant conservée (`docs/regles/…`
reste à cet endroit dans le paquet). Ajouter une doc de règles ne demande donc
**aucune** retouche du script : il suffit de créer le fichier.

Restent exclus les sources `.moon`, la documentation de développement
(`AGENTS.md`, `MOONSCRIPT.md`, `docs/superpowers/`, `docs/deploiement.md`,
`docs/stockfish.md`, `docs/formats.md` et tout autre sous-dossier de `docs/`),
`test/`, `tools/`, les sauvegardes `*.sav` et les réglages utilisateur
`bg_reglages_*.lua`. `Rithmomachia.md` est en plus **obligatoire** (ouvert au
runtime par `show_rules`) : son absence fait échouer le script. Le script
échoue aussi si un module requis par un `require` du code embarqué manque.

```sh
tools/package-plugin.sh /tmp/boardgames.koplugin
```

Le script imprime la liste des fichiers et la taille totale.

### 2b. Pousser sur l'appareil

`tools/deploy-android.sh` déploie le paquet sur **un** appareil, désigné
obligatoirement par `-s <série>`. Par défaut le script est en **simulation** :
il affiche les commandes `adb` sans les exécuter. Il faut ajouter `--oui`
pour agir réellement.

```sh
# Simulation (rien n'est modifié) :
tools/deploy-android.sh -s 1A2B3C4D --paquet /tmp/boardgames.koplugin

# Déploiement réel, après avoir confirmé le modèle affiché :
tools/deploy-android.sh -s 1A2B3C4D --paquet /tmp/boardgames.koplugin --oui
```

Sans `--paquet`, le script construit le paquet à la volée
(`package-plugin.sh` dans un dossier temporaire).

Le numéro `-s` peut être un numéro de série USB (`adb devices`) ou une adresse
réseau `ip:port` pour `adb connect ip:port`.

Avant toute modification, le script interroge l'appareil
(`get-state`, `getprop ro.product.model`) et affiche son modèle : **vérifier
que c'est le bon appareil avant de valider**. Le mode réel :

1. supprime **uniquement** le dossier
   `/sdcard/koreader/plugins/boardgames.koplugin` ;
2. le recrée et y pousse le paquet ;
3. liste le dossier distant et compare le nombre de fichiers au paquet.

Il ne touche **jamais** aux sauvegardes de parties (`/sdcard/koreader/*.sav`)
ni aux réglages de KOReader.

### Sécurité : une seule cible à la fois

`-s` n'a **aucune valeur par défaut**. Un appareil connecté par erreur ne sera
jamais modifié par mégarde : sans `-s`, le script refuse de continuer.

## 3. Vérifier

- Relancer KOReader sur l'appareil (quitter puis rouvrir l'application).
- Le menu **Outils → Board Games** doit apparaître.
- En cas de doute sur les fichiers poussés :

```sh
adb -s 1A2B3C4D shell ls -1 /sdcard/koreader/plugins/boardgames.koplugin
```

## 4. Rollback

Le déploiement remplace le dossier du plugin. Pour revenir en arrière :

- **Restaurer une copie précédente du plugin** : repousser un ancien paquet
  avec `deploy-android.sh --oui` (ou `adb push` manuel vers le même dossier).
  Conserver une copie horodatée avant chaque mise à jour :
  ```sh
  adb -s 1A2B3C4D pull /sdcard/koreader/plugins/boardgames.koplugin /tmp/boardgames-$(date +%F).bak
  ```
- **Supprimer le plugin** : supprimer uniquement son dossier, ce qui rend les
  jeux indisponibles sans affecter le reste de KOReader :
  ```sh
  adb -s 1A2B3C4D shell rm -rf /sdcard/koreader/plugins/boardgames.koplugin
  ```
- **Revenir à l'APK précédent** : réinstaller l'ancien APK (`adb install -r`).
  Se souvenir qu'un APK ancien peut réintroduire une ancienne copie du plugin
  dans l'espace applicatif (voir l'avertissement en tête).

Les sauvegardes de parties et les réglages de KOReader (dans
`/sdcard/koreader/`) ne sont pas concernés par le rollback : ils ne sont
jamais supprimés par ces opérations.

## Résumé des commandes

```sh
# 1. APK
adb install -r koreader-android-arm64.apk

# 2. Plugin (toujours simuler d'abord)
tools/package-plugin.sh /tmp/boardgames.koplugin
tools/deploy-android.sh -s <série> --paquet /tmp/boardgames.koplugin        # simulation
tools/deploy-android.sh -s <série> --paquet /tmp/boardgames.koplugin --oui  # réel
```
