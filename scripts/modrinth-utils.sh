#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq coreutils
set -euo pipefail

API="https://api.modrinth.com"
UA="minecraftpkgs/modrinth-utils"

usage() {
  cat <<'EOF'
Usage: modrinth-utils.sh <command> [args]

Commands:
  mod <slug|id>                         Project summary
  sides <slug|id>                       Supported sides (client/server)
  source <slug|id>                      Source code URL
  body <slug|id>                        Project body/description markdown
  versions <slug|id> [game] [loader]    Versions, optionally filtered
  collection <id>                       Collection with resolved projects
  search <query> [limit]                Search projects
  url <modrinth-url>                    Resolve a Modrinth URL
EOF
}

api() {
  curl --fail --silent --show-error --location --user-agent "$UA" "$@"
}

project() {
  api "$API/v2/project/$1"
}

show_mod() {
  project "$1" | jq -r '
    "\(.title) [\(.project_type)] \(.slug) (\(.id))",
    "loaders: \(.loaders | join(", "))",
    "sides: client=\(.client_side) server=\(.server_side)",
    "game versions: \(.game_versions | join(", "))",
    "source: \(.source_url // "-")",
    "issues: \(.issues_url // "-")",
    "wiki: \(.wiki_url // "-")",
    "description: \(.description)"
  '
}

show_sides() {
  project "$1" | jq -r '
    [
      (if .client_side != "unsupported" then "client" else empty end),
      (if .server_side != "unsupported" then "server" else empty end)
    ]
    | join(" ")
  '
}

show_versions() {
  local ref=$1 game=${2:-} loader=${3:-}
  api "$API/v2/project/$ref/version" | jq -r --arg game "$game" --arg loader "$loader" '
    .[]
    | select(($game == "" or (.game_versions | index($game))) and ($loader == "" or (.loaders | index($loader))))
    | "\(.version_number)\t\(.date_published[0:10])\t\(.loaders | join(","))\t\(.game_versions | join(","))"
  '
}

show_collection() {
  local id=$1 collection ids
  collection=$(api "$API/v3/collection/$id")
  ids=$(jq -c '.projects' <<<"$collection")
  jq -r '"\(.name)\n\(.description)\n"' <<<"$collection"
  api --get "$API/v2/projects" --data-urlencode "ids=$ids" | jq -r '
    .[]
    | [.slug, .title, .project_type, (.loaders | join(",")), (.source_url // "-"), .description]
    | @tsv
  ' | sort -f -t $'\t' -k2
}

show_search() {
  local query=$1 limit=${2:-10}
  api --get "$API/v2/search" --data-urlencode "query=$query" --data "limit=$limit" | jq -r '
    .hits[]
    | [.slug, .title, .project_type, ([.categories[] | select(. == "fabric" or . == "forge" or . == "neoforge" or . == "quilt" or . == "datapack")] | join(",")), "\(.client_side)/\(.server_side)", .description]
    | @tsv
  '
}

[ "$#" -ge 1 ] || {
  usage
  exit 2
}

command=$1
shift

case "$command" in
  mod) show_mod "${1:?missing slug or id}" ;;
  sides) show_sides "${1:?missing slug or id}" ;;
  source) project "${1:?missing slug or id}" | jq -r '.source_url // "-"' ;;
  body) project "${1:?missing slug or id}" | jq -r '.body' ;;
  versions) show_versions "$@" ;;
  collection) show_collection "${1:?missing collection id}" ;;
  search) show_search "$@" ;;
  url)
    url=${1:?missing URL}
    IFS=/ read -r scheme empty host kind slug _ <<< "${url%%[?#]*}"
    case "$kind" in
      mod|datapack|resourcepack|modpack|shader|plugin) ;;
      *) slug= ;;
    esac
    if [[ $scheme != https: && $scheme != http: || -n $empty || ${host#www.} != modrinth.com || -z $slug || $slug == *[!a-zA-Z0-9_-]* ]]; then
      echo "Not a Modrinth project URL: $url" >&2
      exit 2
    fi
    show_mod "$slug"
    ;;
  help | -h | --help) usage ;;
  *)
    usage
    exit 2
    ;;
esac
