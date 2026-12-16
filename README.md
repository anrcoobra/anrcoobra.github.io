# COOBRA — site web

Site institutionnel bilingue du projet COOBRA, publié avec GitHub Pages à l’adresse `https://coobra.github.io/`.

## Structure

```text
.
├── assets/                 # Logo original, identité visuelle, styles et scripts de l’interface
├── media/                  # Publications et médias du projet
│   ├── publications/       # Articles et autres publications PDF
│   ├── slides/             # Diaporamas PDF
│   ├── presentations/      # Présentations HTML
│   ├── protocols/          # Protocoles et matériaux méthodologiques
│   ├── images/             # Illustrations et couvertures éditoriales
│   ├── audio/              # Enregistrements audio
│   ├── video/              # Vidéos et captations
│   ├── documents/          # Documents complémentaires
│   ├── captions/           # Sous-titres et transcriptions
│   └── catalogue.json      # Index des médias audio et vidéo
├── ressources/             # Page française des ressources
├── en/resources/            # Page anglaise des ressources
├── projet/, recherche/, equipe/, contact/, questionnaire/, accessibilite/
├── en/                     # Pages anglaises
├── index.html
├── 404.html
└── .nojekyll
```

Le logo original utilisé par l’en-tête et le pied de page doit être présent sous `assets/coobra-logo-original.png`. Les deux seuls répertoires racine dédiés aux ressources du site sont `assets/` et `media/`. Les pages et leurs routes restent organisées par rubrique.

## Médias

Tous les contenus éditoriaux et audiovisuels sont placés sous `media/`. Les répertoires `articles`, `diapositives`, `presentations-html`, `protocoles`, `images-decouvertes` et `documents-decouverts` de l’ancien export correspondent respectivement à `publications`, `slides`, `presentations`, `protocols`, `images` et `documents`. Les répertoires `audio` et `video` gardent leur nom. Le catalogue existant peut être placé à `media/catalogue.json` : les alias de chemins sont résolus par le site.

Tous les contenus éditoriaux et audiovisuels sont placés sous `media/`. Les répertoires `articles`, `diapositives`, `presentations-html`, `protocoles`, `images-decouvertes` et `documents-decouverts` de l’ancien export correspondent respectivement à `publications`, `slides`, `presentations`, `protocols`, `images` et `documents`. Les répertoires `audio` et `video` gardent leur nom. Le catalogue existant peut être placé à `media/catalogue.json` : les alias de chemins sont résolus par le site.

Les chemins des documents sont relatifs à `media/`. Les PDF sont proposés avec un aperçu intégré et un lien d’ouverture/téléchargement. Les fichiers audio et vidéo sont présentés par les lecteurs natifs du navigateur. Les sous-titres WebVTT sont associés aux vidéos lorsqu’ils sont présents dans `captions/`.

`media/catalogue.json` alimente les espaces audio et vidéo. Sa structure est :

```json
{
  "schemaVersion": 1,
  "files": [],
  "externalVideos": []
}
```

Chaque entrée de `files` doit contenir au minimum `file`, `name`, `extension`, `category` et `bytes`. Les chemins sont relatifs à `media/`. Les catégories prises en charge sont `video`, `audio`, `images`, `documents` et `transcriptions`. Les vidéos externes utilisent `url` et peuvent aussi définir `title`.

## Publication

Le dépôt GitHub doit s’appeler `coobra.github.io`. Dans **Settings → Pages**, sélectionner **Deploy from a branch**, branche `main`, dossier `/(root)`. Le fichier `.nojekyll` est conservé à la racine.

Aucun serveur Drupal, PHP ou base de données n’est nécessaire.
