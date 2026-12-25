{
  datapacks,
  jq,
  mojang,
  resourcepacks,
  runCommand,
  unzip,
}:

let
  resourcePacksFor26_3 = resourcepacks.legacyPackages."26.3".resourcepacks;
  datapacksFor26_3 = datapacks.legacyPackages."26.3".datapacks;

  # Pack zip path inside a built resourcepack/datapack package derivation.
  resourceZip = pack: "${pack}/share/minecraft/resourcepacks/${pack.packFileName}";
  datapackZip = pack: "${pack}/share/minecraft/datapacks/${pack.packFileName}";

  # Fabric mod metadata doesn't exist for resourcepacks; Mod Menu Helper's Nix license is checked at eval time.
in
# What this checks: Mod Menu Helper's recipe declares BSD-3-Clause as its license.
# Why it is important: Mod Menu Helper bundles code under BSD-3-Clause; mislabeling it misstates redistribution terms.
# What it prevents: Incorrect license metadata in pack manifests.
assert resourcePacksFor26_3.mod-menu-helper.meta.license.spdxId == "BSD-3-Clause";
runCommand "pack-assets"
  {
    nativeBuildInputs = [
      jq
      unzip
    ];
  }
  ''
    set -euo pipefail

    # Read a single file out of a zip archive.
    zip_entry() {
      unzip -p "$1" "$2"
    }

    # Fail with a readable message if `jq` expression returns false or an error.
    check_json() {
      local label="$1" zip_path="$2" entry_path="$3" jq_expr="$4"
      if ! zip_entry "$zip_path" "$entry_path" | jq -e "$jq_expr" >/dev/null; then
        echo "FAILED check: $label ($entry_path in $zip_path)" >&2
        exit 1
      fi
    }

    # What this checks: Sodium Translations, Matcha Mod Tweaks, and Matcha Flavoured ship their upstream LICENSE and exact textures.
    # Why it is important: Resource packs have upstream licenses that require including copyright notices when redistributing,
    # and pack.mcmeta / textures must match what the game expects (e.g. lowercase dry_foliage.png on case-sensitive Linux).
    # What it prevents: License non-compliance and broken texture references on Linux.
    zip_entry ${resourceZip resourcePacksFor26_3.sodium-translations} LICENSE.md | grep -F 'Unofficial Sodium Translations team'
    zip_entry ${resourceZip resourcePacksFor26_3.matcha-flavoured-mod-tweaks} LICENSE | grep -F 'bungasynek'
    unzip -tq ${resourceZip resourcePacksFor26_3.matcha-flavoured} assets/minecraft/textures/colormap/dry_foliage.png

    # What this checks: Cultural Matcha food tags mark every entry optional (`required: false`).
    # Why it is important: Those tags reference items from More Delight and Rustic Delight, which are not always both installed.
    # What it prevents: Minecraft failing to load tags (and breaking recipes) when one optional food mod is removed.
    check_json \
      "Cultural Matcha food tags are optional" \
      ${datapackZip datapacksFor26_3.cultural-matcha} \
      data/c/tags/item/foods/potato.json \
      'all(.values[]; .required == false and (.id | type == "string"))'
    check_json \
      "Cultural Matcha vegetable tag entries are optional" \
      ${datapackZip datapacksFor26_3.cultural-matcha} \
      data/c/tags/item/foods/vegetable.json \
      'all(.values[]; .required == false and (.id | type == "string"))'

    # What this checks: More Matcha's Delight ships v2 content (Rustic Delight slicing recipe) and 26.3-compatible unlock predicates.
    # Why it is important: The bundled upstream v1.2 zip lacked v2 content, and 26.3 ignores singular `item` keys in advancement
    # ingredient predicates, preventing recipe unlock advancements from triggering.
    # What it prevents: Shipping stale v1.2 datapack content and broken recipe unlocks on Minecraft 26.3.
    check_json \
      "More Matcha's Delight v2 uses the sliced potato cutting recipe" \
      ${datapackZip datapacksFor26_3.more-matchas-delight} \
      data/morematchadelight/recipe/cutting/diced_potato_from_slices.json \
      '.ingredients == ["rusticdelight:potato_slices"] and .result[0].item.id == "moredelight:diced_potatoes"'

    check_json \
      "Carrot soup unlocks when carrying a carrot (26.3 items list syntax)" \
      ${datapackZip datapacksFor26_3.more-matchas-delight} \
      data/moredelight/advancement/recipes/cooking/carrot_soup.json \
      '.criteria.has_any_ingredient.conditions.items == [{items:"minecraft:carrot"}]'

    # Pull Minecraft 26.3's real pack format bounds from its own version.json so expectations match the game client.
    unzip -p ${(mojang.getVersion "26.3").clientJar} version.json > version.json

    # allowIncompatible=false checks both metadata syntax AND that the format range includes Minecraft 26.3's real format.
    # allowIncompatible=true checks ONLY metadata syntax (used by packs like Mod Menu Helper with explicit opt-in).
    check_format() {
      local kind="$1" allow_incompatible="$2" metadata_json="$3"
      jq -e --arg kind "$kind" --argjson allow "$allow_incompatible" --slurpfile meta <(echo "$metadata_json") \
        -f ${../lib/helpers/check-pack-format.jq} version.json >/dev/null
    }

    expect_format_accepted() {
      local label="$1" kind="$2" allow_incompatible="$3" json="$4"
      if ! check_format "$kind" "$allow_incompatible" "$json" 2>/dev/null; then
        echo "FAILED: expected format ACCEPTED ($label): $json" >&2
        exit 1
      fi
    }

    expect_format_rejected() {
      local label="$1" kind="$2" allow_incompatible="$3" json="$4"
      if check_format "$kind" "$allow_incompatible" "$json" 2>/dev/null; then
        echo "FAILED: expected format REJECTED ($label), but accepted: $json" >&2
        exit 1
      fi
    }

    # What this checks: Well-formed modern min_format/max_format and legacy pack_format declarations pass syntax checks.
    # Why it is important: Resource packs in Minecraft 26.x can declare both modern range fields and legacy fields.
    # What it prevents: False rejections of valid pack.mcmeta layouts.
    expect_format_accepted \
      "modern range format matching 26.3" resource false '{"pack":{"min_format":[97,1],"max_format":97}}'
    expect_format_accepted \
      "legacy pack_format with supported_formats overlay covering 26.3" resource false '{"pack":{"min_format":15,"max_format":97,"pack_format":15,"supported_formats":[15,64]}}'
    expect_format_accepted \
      "legacy data pack_format 81 syntax with allowIncompatible=true" data true '{"pack":{"pack_format":81}}'

    # What this checks: Invalid pack.mcmeta combinations (inverted ranges, missing half of a range, disagreeing legacy overlays,
    # or modern formats declared only via numeric pack_format) are rejected even when allowIncompatible=true.
    # Why it is important: allowIncompatible only bypasses the version mismatch check — Minecraft still rejects malformed pack.mcmeta structure.
    # What it prevents: Broken pack.mcmeta structure being smuggled past checks via allowIncompatible=true.
    expect_format_rejected \
      "min_format higher than max_format" resource false '{"pack":{"min_format":97,"max_format":[97,0]}}'
    expect_format_rejected \
      "supported_formats max 63 disagrees with max_format 97" resource true '{"pack":{"min_format":15,"max_format":97,"pack_format":15,"supported_formats":[15,63]}}'
    expect_format_rejected \
      "min_format declared without max_format" resource true '{"pack":{"pack_format":97,"min_format":97}}'
    expect_format_rejected \
      "pack_format 65 above legacy limit 64 needs min/max_format" resource true '{"pack":{"pack_format":65}}'
    expect_format_rejected \
      "data pack_format 82 above legacy limit 81 needs min/max_format" data true '{"pack":{"pack_format":82}}'
    expect_format_rejected \
      "min_format [121,1] higher than max_format [121,0]" data true '{"pack":{"min_format":[121,1],"max_format":[121,0]}}'

    touch "$out"
  ''
