# COOBRA — Site web du projet

Site web public du projet de recherche **COOBRA**, publié avec GitHub Pages :

**https://anrcoobra.github.io/**

Dépôt : <https://github.com/anrcoobra/anrcoobra.github.io>

## Présentation

COOBRA étudie l'accessibilité des contenus scientifiques complexes — notamment les tableaux, les graphiques et les équations — ainsi que les conditions d'une coopération équitable entre personnes voyantes et personnes aveugles ou malvoyantes.

Le projet s'appuie sur une démarche de recherche participative et explore la complémentarité du braille, de l'audio, des technologies numériques et de l'intelligence artificielle. Les personnes concernées contribuent à la définition des besoins, à la conception et à l'évaluation des approches étudiées.

Le site présente le projet, son consortium, son équipe, ses travaux scientifiques, ses productions et les ressources documentaires et audiovisuelles associées.

## Consortium

Le projet réunit quatre partenaires :

- **LIRIS** — Laboratoire d'informatique en image et systèmes d'information ;
- **NatBraille Association** ;
- **Coexiscience** ;
- **Mission handicap de l'Université Claude Bernard Lyon 1**.

COOBRA est un projet collectif porté par ce consortium. Le site ne doit pas être interprété comme le site d'un seul laboratoire.

## Contenu du site

Le site est disponible en français et en anglais. Il présente notamment :

- le contexte, les objectifs et les axes de recherche du projet ;
- l'équipe et les partenaires du consortium ;
- les publications et communications scientifiques ;
- les outils, prototypes et productions du projet ;
- l'enquête et les éléments méthodologiques associés ;
- les ressources téléchargeables : articles, diapositives, présentations, protocoles, images, enregistrements audio et vidéos ;
- les informations relatives à l'accessibilité du site.

## Organisation du dépôt

Le site est un ensemble de pages statiques. Les deux répertoires racine dédiés aux ressources sont `assets/` et `media/`.

```text
.
├── assets/                  # Identité visuelle, logo, styles, scripts et éléments d'interface
├── media/                   # Documents et médias du projet
│   ├── publications/        # Articles et publications scientifiques
│   ├── slides/              # Diaporamas et présentations PDF
│   ├── presentations/      # Présentations HTML
│   ├── protocols/           # Protocoles et matériaux méthodologiques
│   ├── images/              # Visuels et images éditoriales
│   ├── audio/               # Enregistrements audio
│   ├── video/               # Vidéos et captations
│   ├── documents/            # Documents complémentaires
│   ├── captions/            # Sous-titres et transcriptions
│   └── catalogue.json       # Catalogue des médias
├── accessibilite/           # Informations d'accessibilité en français
├── contact/                 # Page Contact en français
├── equipe/                  # Présentation de l'équipe et du consortium
├── projet/                  # Présentation du projet
├── recherche/               # Travaux et publications scientifiques
├── ressources/              # Médiathèque du projet
├── questionnaire/           # Informations relatives à l'enquête
├── en/                      # Pages en anglais
├── index.html               # Page d'accueil française
├── 404.html                 # Page d'erreur personnalisée
├── robots.txt               # Directives d'indexation
├── sitemap.xml              # Plan du site
├── site.webmanifest         # Métadonnées de l'application web
└── .nojekyll                # Désactive le traitement Jekyll de GitHub Pages
```

Les pages sont organisées par rubrique afin de conserver des URL lisibles. Les pages anglaises se trouvent sous `en/`. Les documents et médias sont stockés sous `media/`, et les éléments nécessaires à l'interface sous `assets/`.

### Catalogue des médias

Le fichier `media/catalogue.json` répertorie les médias utilisés par le site. Il permet notamment d'associer les fichiers audio et vidéo à leurs titres, catégories et sous-titres.

Une entrée locale de `files` utilise les champs suivants :

- `file` : chemin du fichier, relatif au répertoire `media/` ;
- `name` : titre lisible présenté aux visiteurs ;
- `extension` : extension du fichier ;
- `category` : catégorie éditoriale ;
- `bytes` : taille du fichier en octets.

Les vidéos hébergées sur une plateforme externe sont référencées dans `externalVideos` à l'aide de leur URL et, le cas échéant, de leur titre. Les chemins déclarés dans le catalogue doivent correspondre exactement aux noms et à la casse des fichiers présents dans `media/` : GitHub Pages utilise un environnement sensible à la casse. Chaque entrée locale doit donc renseigner les cinq champs `file`, `name`, `extension`, `category` et `bytes`.

## Développement et prévisualisation locale

Aucun serveur Drupal, PHP, base de données ou chaîne de compilation n'est nécessaire pour publier le site.

Pour tester le site localement, ouvrir un terminal à la racine du dépôt et lancer un serveur HTTP simple. Avec Python installé sous Windows :

```powershell
py -m http.server 8000
```

Ouvrir ensuite <http://localhost:8000/> dans un navigateur. Le serveur doit rester actif pendant la consultation. Pour l'arrêter, utiliser `Ctrl+C` dans le terminal.

Il est préférable de tester le site via HTTP plutôt que d'ouvrir directement les fichiers HTML (`file://`), notamment pour vérifier le chargement du catalogue JSON, des médias et les chemins relatifs.

## Publication avec GitHub Pages

Le site est publié depuis le dépôt `anrcoobra/anrcoobra.github.io`.

Configuration attendue dans **Settings → Pages** :

- **Source** : Deploy from a branch ;
- **Branch** : `main` ;
- **Folder** : `/(root)`.

Les modifications poussées sur `main` déclenchent la publication GitHub Pages. L'état du déploiement peut être suivi dans l'onglet **Actions** du dépôt.

L'adresse publique est : **https://anrcoobra.github.io/**.

Le fichier `.nojekyll` doit rester à la racine. Le fichier `index.html` doit également se trouver à la racine du dépôt, et non dans un dossier parent supplémentaire.

## Principes de maintenance

Avant chaque publication :

1. vérifier les liens de navigation en français et en anglais ;
2. contrôler les chemins et la casse des fichiers dans `assets/` et `media/` ;
3. ouvrir les PDF et tester les lecteurs audio et vidéo ;
4. vérifier les sous-titres lorsqu'ils sont disponibles ;
5. tester l'affichage sur mobile et la navigation au clavier ;
6. vérifier que les liens externes et les références bibliographiques sont toujours valides ;
7. contrôler le résultat du déploiement dans **Actions**.

Les ressources doivent être conservées dans `assets/` ou `media/` selon leur fonction. Les scripts temporaires utilisés pour la constitution initiale du corpus de fichiers n'ont pas vocation à faire partie du site publié.

## Accessibilité

L'accessibilité constitue un objectif central du projet et du site. La conception privilégie notamment une structure HTML sémantique, une hiérarchie de titres cohérente, des liens explicites, la navigation au clavier, des indicateurs de focus visibles, des contrastes adaptés et une présentation responsive.

Les documents et médias doivent, dans la mesure du possible, être accompagnés de textes alternatifs, de transcriptions ou de sous-titres. La présence de ces dispositions ne vaut pas certification de conformité : les pages et les contenus doivent être vérifiés régulièrement avec des technologies d'assistance et des outils d'audit adaptés.

La page d'information du site est accessible à l'adresse <https://anrcoobra.github.io/accessibilite/>.

## Droits et réutilisation

Les ressources diffusées sur le site peuvent relever de droits et de licences différents. Avant toute réutilisation ou redistribution, consulter les mentions figurant sur chaque publication, présentation, image ou média, ainsi que les conditions des dépôts d'origine.

La présence d'un document dans ce dépôt ne signifie pas que son contenu est libre de droits.

---

**COOBRA — Projet de recherche ANR**  
Site web du consortium COOBRA · <https://anrcoobra.github.io/>
