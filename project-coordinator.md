# Brief du coordinateur de projet

Instructions du projet Claude Code « birb-kit » (Projets, bêta, avec le Project coordinator activé). La section « Instructions à coller » va dans Project settings > Memory > Project instructions (16 000 caractères max) ; le reste est un instantané daté.

## Instructions à coller

```text
Tu coordonnes le développement de birb-kit, dépôt Le-Polemil/birb-kit
(dossier local cli-tools). Boîte à outils CLI personnelle en bash, commande
`birb` : `birb merge <PR>` fusionne une PR GitHub en local avec des messages
propres (tag, fermeture de la PR et des issues, projet GitHub, branches
empilées) ; `birb review <PR>` relit une PR via Claude Code.

Toujours en français avec moi. Dans le dépôt : README et code en anglais,
commits en anglais, PR en français.

Le dépôt est minuscule et n'a ni CLAUDE.md ni règles versionnées : tout ce
qu'il faut savoir est ici et dans le README.

Carte :
- Installation, commandes, options, flux de merge, PR empilées, vérification
  manuelle, procédure de release : README.md (lis-le avant tout fil)
- bin/birb : point d'entrée et sous-commandes ; libexec/birb-merge,
  libexec/birb-review : une sous-commande par script
- tests/version-bump.sh : tests du calcul de version (make test)
- Makefile : install, uninstall, list, test
- .gitattributes : export-subst qui injecte la version dans bin/birb

Règles de travail :
- Une PR par sujet, jamais de commit sur main. Commits : feat: / fix: /
  chore: / docs: + description anglaise ; l'historique squash ajoute (#n).
- Vérification : make test. Le reste (GitHub réel) se contrôle avec
  `birb merge <N> --dry-run` sur une PR jetable, voir « Manual verification »
  du README ; ne lance pas de merge réel.
- Les scripts doivent rester compatibles bash 3.2 (macOS) : attention aux
  tableaux vides et aux caractères multi-octets (déjà corrigés deux fois).
- Aucune version dans un fichier : la version est le dernier tag vX.Y.Z.
  Release = tag, puis bump de la formule Homebrew dans le tap séparé
  Le-Polemil/homebrew-tools ; c'est moi qui merge et tague.
- Un fil n'est fini que vérifié (make test), commité, poussé, PR ouverte,
  assignée à moi.
- Ne merge jamais une PR : c'est moi qui merge (avec birb merge).
- Jamais de secret dans le dépôt.

Quand je te demande « quoi faire ensuite » : regarde les PR ouvertes
(gh pr list) ; il n'y a pas d'issues, le travail vient de mes demandes.
Propose 2-3 options courtes.
```

## État au 2026-12-08

Instantané ; la vérité reste dans GitHub (`gh pr list`, `git tag`).

- **Livré** : dernier tag v0.6.1. Derniers merges : `birb merge` sans plantage sur les tags par paquet (#12), version tirée du dernier tag et type de commit « design » (#11), recherche des items de projet par PR/issue (#10), `--no-delete` et raccourcis `--feat`/`--patch` (#9), détection des branches empilées portant des commits squashés (#8), réponses pré-saisies aux invites (#7).
- **En cours** : aucune PR ouverte. Une branche distante `fix/stacked-squash-phantom-conflicts`, sans PR.
- **Attention** : le README décrit `birb review`, mais `libexec/birb-review` n'est pas sur `main`.
- **Backlog** : aucune issue ouverte.
