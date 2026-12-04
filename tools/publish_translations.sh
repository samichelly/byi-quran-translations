#!/usr/bin/env bash
# Publie des fichiers translation_<code>.json comme pièces jointes d'une release
# GitHub, avec un manifest.json (URL + SHA-256).
#
# Usage :
#   publish_translations.sh --dir DIR --tag vX.Y.Z [--repo samichelly/byi-quran-translations] [--dry-run]
#
# Ne publie rien tant que samichelly/boost_your_iman#223 n'est pas fusionnée
# (garde-fou, même avec --dry-run le contrôle est affiché ; --dry-run n'uploade pas).
# Auth : GITHUB_TOKEN_BYI (REST uniquement). Le jeton n'est jamais affiché.
set -euo pipefail

DIR=""
TAG=""
REPO="samichelly/byi-quran-translations"
SRC_REPO="samichelly/boost_your_iman"
DRY=0
API=https://api.github.com
UPLOAD=https://uploads.github.com

usage(){ echo "Usage: $0 --dir DIR --tag vX.Y.Z [--repo owner/name] [--dry-run]" >&2; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dir) DIR=${2:-}; shift 2 ;;
    --tag) TAG=${2:-}; shift 2 ;;
    --repo) REPO=${2:-}; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    -h|--help) usage ;;
    *) echo "Option inconnue: $1" >&2; usage ;;
  esac
done

[ -n "$DIR" ] && [ -d "$DIR" ] || { echo "DIR invalide" >&2; exit 2; }
[[ "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "TAG invalide (attendu vX.Y.Z)" >&2; exit 2; }
[ -n "${GITHUB_TOKEN_BYI:-}" ] || { echo "GITHUB_TOKEN_BYI absent" >&2; exit 3; }

CFG=$(mktemp)
trap 'rm -f "$CFG"' EXIT
printf 'header = "Authorization: Bearer %s"\nheader = "Accept: application/vnd.github+json"\nheader = "X-GitHub-Api-Version: 2022-11-28"\n' "$GITHUB_TOKEN_BYI" > "$CFG"

# Garde-fou : #223 doit être fusionnée
pr=$(curl -s -m 30 --retry 2 -K "$CFG" "$API/repos/$SRC_REPO/pulls/223")
merged=$(printf '%s' "$pr" | jq -r '.merged // false')
if [ "$merged" != "true" ]; then
  echo "REFUS: la PR samichelly/boost_your_iman#223 n'est pas fusionnée. Aucune traduction n'est publiée." >&2
  exit 4
fi

shopt -s nullglob
files=( "$DIR"/translation_*.json )
if [ ${#files[@]} -eq 0 ]; then
  echo "Aucun fichier translation_*.json dans $DIR" >&2
  exit 2
fi

workdir=$(mktemp -d)
trap 'rm -rf "$workdir" "$CFG"' EXIT
manifest="$workdir/manifest.json"
items="[]"

for f in "${files[@]}"; do
  base=$(basename "$f")
  code=${base#translation_}
  code=${code%.json}
  sha=$(sha256sum -- "$f" | awk '{print $1}')
  size=$(wc -c < "$f" | tr -d ' ')
  url="https://github.com/$REPO/releases/download/$TAG/$base"
  items=$(jq -c --arg code "$code" --arg name "$base" --arg url "$url" --arg sha "$sha" --argjson size "$size" \
    '. + [{code:$code,name:$name,url:$url,sha256:$sha,size:$size}]' <<<"$items")
  echo "OK $base sha256=$sha size=$size"
done

jq -n --arg version "$TAG" --argjson files "$items" '{version:$version,files:$files}' > "$manifest"
echo "Manifest écrit ($workdir/manifest.json)"

if [ "$DRY" -eq 1 ]; then
  echo "DRY-RUN : aucune release créée."
  cat "$manifest"
  exit 0
fi

# Release (crée si absente)
rel=$(curl -s -m 30 -K "$CFG" "$API/repos/$REPO/releases/tags/$TAG")
rel_id=$(printf '%s' "$rel" | jq -r '.id // empty')
if [ -z "$rel_id" ]; then
  rel=$(jq -n --arg tag "$TAG" --arg name "$TAG" '{tag_name:$tag,name:$name,draft:false,prerelease:false,body:"Traductions du Coran pour Boost Your Iman. Vérifier le SHA-256 du manifeste avant usage."}' \
    | curl -s -m 30 -K "$CFG" -X POST -H "Content-Type: application/json" --data-binary @- "$API/repos/$REPO/releases")
  rel_id=$(printf '%s' "$rel" | jq -r '.id // empty')
fi
[ -n "$rel_id" ] || { echo "Impossible de créer ou lire la release $TAG" >&2; printf '%s\n' "$rel" | jq -c '{message,errors}' 2>/dev/null; exit 5; }

upload_asset(){
  local path=$1 name=$2 ctype=$3
  curl -s -m 300 -K "$CFG" -X POST \
    -H "Content-Type: $ctype" \
    --data-binary @"$path" \
    "$UPLOAD/repos/$REPO/releases/$rel_id/assets?name=$(printf '%s' "$name" | jq -sRr @uri)" \
    | jq -r '.browser_download_url // .message'
}

for f in "${files[@]}"; do
  base=$(basename "$f")
  echo "Upload $base"
  upload_asset "$f" "$base" "application/json"
done
echo "Upload manifest.json"
upload_asset "$manifest" "manifest.json" "application/json"
echo "Release $TAG publiée : https://github.com/$REPO/releases/tag/$TAG"
