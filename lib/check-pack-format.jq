# Validate a resourcepack or datapack's pack.mcmeta against Minecraft's version.json.
# Mojang switched from integer pack_format/supported_formats to [major, minor] min_format/max_format
# after legacy formats 64 (resource) and 81 (data); supported_formats itself started at format 15.

def component:
  if type == "number" and . >= 0 and . <= 2147483647 then floor
  else error("Invalid pack format component: \(.)") end;

def bound($minor):
  if type == "number" then [., $minor]
  elif type == "array" and length == 1 then . + [$minor]
  elif type == "array" and length == 2 then .
  else error("Invalid pack format bound: \(.)") end | map(component);

def supported:
  if type == "number" then [., .]
  elif type == "object" then [.min_inclusive, .max_inclusive]
  elif type == "array" and length == 2 then .
  else error("Invalid supported_formats: \(.)") end | map(component);

.pack_version as $v |
([$v[$kind + "_major"], $v[$kind + "_minor"]] | map(component)) as $target |
# Last pack_format versions before Mojang required min_format/max_format tuples.
({resource: 64, data: 81}[$kind]) as $lastLegacy |
if ($meta | length) != 1 or ($meta[0].pack | type) != "object" then error("Invalid pack.mcmeta") end |
$meta[0].pack |
(if has("pack_format") then .pack_format | component else null end) as $main |
(if has("supported_formats") then .supported_formats | supported else null end) as $legacy |
(if has("min_format") != has("max_format") then error("Declare both min_format and max_format")
 # Minecraft treats a bare integer max_format as [major, Integer.MAX_VALUE] so any minor matches.
 elif has("min_format") then [(.min_format | bound(0)), (.max_format | bound(2147483647))]
 elif $main == null then error("Missing pack_format")
 elif ($legacy[1] // $main) > $lastLegacy then error("Formats above \($lastLegacy) require min_format and max_format")
 else ($legacy // [$main, $main]) | map([., 0]) end) as [$min, $max] |
if $min > $max then error("Invalid format range \($min) to \($max)")
elif $min[0] > $lastLegacy and $legacy then error("Remove supported_formats for modern packs")
elif $min[0] <= $lastLegacy and has("min_format") and ($main == null or $legacy == null)
then error("Legacy support requires pack_format and supported_formats")
elif $legacy and ($legacy[0] != $min[0] or ($legacy[1] != $max[0] and $legacy[1] != $lastLegacy))
then error("supported_formats disagrees with min_format or max_format")
# supported_formats was introduced in pack format 15 (1.20.2).
elif $main != null and (has("min_format") or $legacy) and ($main < 15 or $main < $min[0] or $main > $max[0])
then error("Invalid pack_format \($main) for range \($min) to \($max)")
elif $allow or ($min <= $target and $target <= $max) then true
else error("Pack supports \($min) to \($max), Minecraft requires \($target)") end
