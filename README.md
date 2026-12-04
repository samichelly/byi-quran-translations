# byi-quran-translations

Fichiers de traductions du Coran pour l'application Boost Your Iman. Ils sont publiés comme pièces jointes de releases GitHub, pour un téléchargement à la demande.

Le français et l'anglais restent embarqués dans l'application. Les autres langues sont téléchargées une fois, vérifiées par empreinte SHA-256, puis conservées sur l'appareil. Si un fichier manque ou est corrompu, l'application retombe sur le français ou l'anglais. Mode hors ligne : une traduction déjà téléchargée reste utilisable, et on peut la supprimer.

Ce dépôt ne contient pas le texte arabe. Aucune traduction n'est publiée ici tant que la PR `#223` du dépôt principal (`samichelly/boost_your_iman`) n'est pas fusionnée, et tant que la licence de chaque fichier n'est pas confirmée.

## Format

Chaque traduction est un fichier `translation_<code>.json`, au même format que `assets/content/quran/ayahs/` du dépôt principal (après fusion de `#223`).

Chaque release versionnée joint ces fichiers et un `manifest.json` de la forme :

```json
{
  "version": "v1.0.0",
  "files": [
    {
      "code": "de",
      "name": "translation_de.json",
      "url": "https://github.com/samichelly/byi-quran-translations/releases/download/v1.0.0/translation_de.json",
      "sha256": "…",
      "size": 0
    }
  ]
}
```

Le script `tools/publish_translations.sh` crée la release, calcule le SHA-256, joint les fichiers et le manifeste. Il refuse de publier tant que `#223` n'est pas fusionnée.

## Licence et sources

Les traductions reprises par l'application viennent notamment de [Tanzil](https://tanzil.net) et [Quranenc](https://quranenc.com). **La licence de redistribution de chaque traduction est à confirmer avant la première publication.**
