#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3
"""Query the Modrinth API for project metadata, versions, collections, search, and URLs."""

import argparse
import http.client
import json
import string
import sys
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.modrinth.com"
USER_AGENT = "minecraftpkgs/modrinth-utils"
VALID_URL_KINDS = frozenset(
    {"mod", "datapack", "resourcepack", "modpack", "shader", "plugin"}
)
SLUG_CHARS = frozenset(string.ascii_letters + string.digits + "_-")
LOADER_CATEGORIES = frozenset({"fabric", "forge", "neoforge", "quilt", "datapack"})


def api_get(path: str, params: dict[str, str] | None = None):
    url = f"{API}{path}"
    if params:
        url = f"{url}?{urllib.parse.urlencode(params)}"
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=20) as response:
        return json.loads(response.read())


def fetch_project(ref: str) -> dict:
    return api_get(f"/v2/project/{urllib.parse.quote(ref, safe='')}")


def parse_modrinth_url(url: str) -> str:
    """Extract and validate a Modrinth project slug from a full URL."""
    parts = urllib.parse.urlsplit(url)
    segments = [segment for segment in parts.path.split("/") if segment]
    host = (parts.hostname or "").removeprefix("www.")
    kind = segments[0] if len(segments) >= 2 else ""
    slug = segments[1] if len(segments) >= 2 else ""
    if (
        parts.scheme not in ("http", "https")
        or host != "modrinth.com"
        or kind not in VALID_URL_KINDS
        or not slug
        or any(ch not in SLUG_CHARS for ch in slug)
    ):
        raise ValueError(f"Not a Modrinth project URL: {url}")
    return slug


def show_mod(ref: str) -> None:
    proj = fetch_project(ref)
    print(f"{proj['title']} [{proj['project_type']}] {proj['slug']} ({proj['id']})")
    print(f"loaders: {', '.join(proj['loaders'])}")
    print(f"sides: client={proj['client_side']} server={proj['server_side']}")
    print(f"game versions: {', '.join(proj['game_versions'])}")
    print(f"source: {proj.get('source_url') or '-'}")
    print(f"issues: {proj.get('issues_url') or '-'}")
    print(f"wiki: {proj.get('wiki_url') or '-'}")
    print(f"description: {proj['description']}")


def show_sides(ref: str) -> None:
    proj = fetch_project(ref)
    sides = [
        side
        for side, field in (("client", "client_side"), ("server", "server_side"))
        if proj.get(field) != "unsupported"
    ]
    print(" ".join(sides))


def show_source(ref: str) -> None:
    print(fetch_project(ref).get("source_url") or "-")


def show_body(ref: str) -> None:
    print(fetch_project(ref).get("body") or "")


def show_versions(ref: str, game: str | None = None, loader: str | None = None) -> None:
    versions = api_get(f"/v2/project/{urllib.parse.quote(ref, safe='')}/version")
    for ver in versions:
        if game and game not in ver["game_versions"]:
            continue
        if loader and loader not in ver["loaders"]:
            continue
        print(
            "\t".join(
                [
                    ver["version_number"],
                    ver["date_published"][:10],
                    ",".join(ver["loaders"]),
                    ",".join(ver["game_versions"]),
                ]
            )
        )


def show_collection(collection_id: str) -> None:
    collection = api_get(f"/v3/collection/{urllib.parse.quote(collection_id, safe='')}")
    print(f"{collection['name']}\n{collection['description']}\n")
    projects = api_get(
        "/v2/projects",
        {"ids": json.dumps(collection["projects"], separators=(",", ":"))},
    )
    rows = sorted(projects, key=lambda proj: proj["title"].casefold())
    for proj in rows:
        print(
            "\t".join(
                [
                    proj["slug"],
                    proj["title"],
                    proj["project_type"],
                    ",".join(proj["loaders"]),
                    proj.get("source_url") or "-",
                    proj["description"],
                ]
            )
        )


def show_search(query: str, limit: int = 10) -> None:
    result = api_get("/v2/search", {"query": query, "limit": str(limit)})
    for hit in result["hits"]:
        loaders = [cat for cat in hit["categories"] if cat in LOADER_CATEGORIES]
        print(
            "\t".join(
                [
                    hit["slug"],
                    hit["title"],
                    hit["project_type"],
                    ",".join(loaders),
                    f"{hit['client_side']}/{hit['server_side']}",
                    hit["description"],
                ]
            )
        )


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="modrinth-utils.py",
        description="Query the Modrinth API for project metadata, versions, collections, search, and URLs.",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_mod = sub.add_parser("mod", help="Project summary")
    p_mod.add_argument("ref", metavar="<slug|id>")

    p_sides = sub.add_parser("sides", help="Supported sides (client/server)")
    p_sides.add_argument("ref", metavar="<slug|id>")

    p_source = sub.add_parser("source", help="Source code URL")
    p_source.add_argument("ref", metavar="<slug|id>")

    p_body = sub.add_parser("body", help="Project body/description markdown")
    p_body.add_argument("ref", metavar="<slug|id>")

    p_versions = sub.add_parser("versions", help="Versions, optionally filtered")
    p_versions.add_argument("ref", metavar="<slug|id>")
    p_versions.add_argument("game", nargs="?")
    p_versions.add_argument("loader", nargs="?")

    p_collection = sub.add_parser(
        "collection", help="Collection with resolved projects"
    )
    p_collection.add_argument("id", metavar="<id>")

    p_search = sub.add_parser("search", help="Search projects")
    p_search.add_argument("query", metavar="<query>")
    p_search.add_argument("limit", nargs="?", type=int, default=10)

    p_url = sub.add_parser("url", help="Resolve a Modrinth URL")
    p_url.add_argument("url", metavar="<modrinth-url>")

    sub.add_parser("help", help="Show this help message")
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        match args.command:
            case "mod":
                show_mod(args.ref)
            case "sides":
                show_sides(args.ref)
            case "source":
                show_source(args.ref)
            case "body":
                show_body(args.ref)
            case "versions":
                show_versions(args.ref, args.game, args.loader)
            case "collection":
                show_collection(args.id)
            case "search":
                show_search(args.query, args.limit)
            case "url":
                show_mod(parse_modrinth_url(args.url))
            case "help":
                parser.print_help()
    except ValueError as error:
        print(error, file=sys.stderr)
        return 2
    except (urllib.error.URLError, OSError, http.client.HTTPException) as error:
        print(f"modrinth-utils: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
