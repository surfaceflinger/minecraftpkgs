{
  datapacks,
  jq,
  mojang,
  resourcepacks,
  runCommand,
  unzip,
}:

let
  packs = resourcepacks.legacyPackages."26.3".resourcepacks;
  archive = pack: "${pack}/share/minecraft/resourcepacks/${pack.packFileName}";
  moreMatcha = datapacks.legacyPackages."26.3".datapacks.more-matchas-delight;
  cultural = datapacks.legacyPackages."26.3".datapacks.cultural-matcha;
in
assert packs.mod-menu-helper.meta.license.spdxId == "BSD-3-Clause";
runCommand "pack-assets"
  {
    nativeBuildInputs = [
      jq
      unzip
    ];
  }
  ''
    unzip -p ${archive packs.sodium-translations} LICENSE.md | grep -F 'Unofficial Sodium Translations team'
    unzip -p ${archive packs.matcha-flavoured-mod-tweaks} LICENSE | grep -F 'bungasynek'
    unzip -tq ${archive packs.matcha-flavoured} assets/minecraft/textures/colormap/dry_foliage.png
    unzip -p ${cultural}/share/minecraft/datapacks/${cultural.packFileName} data/c/tags/item/foods/{potato,vegetable}.json |
      jq -se 'length == 2 and all(.[].values[]; .required == false and (.id | type == "string"))'
    unzip -p ${moreMatcha}/share/minecraft/datapacks/${moreMatcha.packFileName} \
      data/morematchadelight/recipe/cutting/diced_potato_from_slices.json |
      jq -e '.ingredients == ["rusticdelight:potato_slices"] and .result[0].item.id == "moredelight:diced_potatoes"'
    unzip -p ${moreMatcha}/share/minecraft/datapacks/${moreMatcha.packFileName} \
      data/moredelight/advancement/recipes/cooking/carrot_soup.json |
      jq -e '.criteria.has_any_ingredient.conditions.items == [{items:"minecraft:carrot"}]'

    unzip -p ${(mojang.getVersion "26.3").clientJar} version.json > version.json
    check() {
      jq -e --arg kind "$1" --argjson allow "$2" --slurpfile meta <(echo "$3") \
        -f ${../lib/check-pack-format.jq} version.json >/dev/null
    }
    reject() {
      if check "$@" 2>/dev/null; then
        echo "Unexpectedly accepted $3" >&2
        exit 1
      fi
    }

    check resource false '{"pack":{"min_format":[97,1],"max_format":97}}'
    reject resource false '{"pack":{"min_format":97,"max_format":[97,0]}}'
    check resource false '{"pack":{"min_format":15,"max_format":97,"pack_format":15,"supported_formats":[15,64]}}'
    reject resource true '{"pack":{"min_format":15,"max_format":97,"pack_format":15,"supported_formats":[15,63]}}'
    reject resource true '{"pack":{"pack_format":97,"min_format":97}}'
    reject resource true '{"pack":{"pack_format":65}}'
    check data true '{"pack":{"pack_format":81}}'
    reject data true '{"pack":{"pack_format":82}}'
    reject data true '{"pack":{"min_format":[121,1],"max_format":[121,0]}}'

    touch "$out"
  ''
