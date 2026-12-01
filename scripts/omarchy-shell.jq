# Update a widget wherever it is placed. If missing, insert it in its default
# section, before the specified neighbor when that neighbor is present.
def set_widget($section; $before; $settings):
  if any(.[] | arrays | .[]; .id? == $settings.id) then
    map_values(if type == "array" then
      map(if .id? == $settings.id then . + $settings else . end)
    else . end)
  else
    .[$section] |= ((. // []) |
      (map(.id? // "") | index($before) // length) as $at |
      .[0:$at] + [$settings] + .[$at:])
  end;

"kellen.notifications" as $notifications |
"omarchy.notifications" as $builtin |
.plugins //= [] |
if any(.plugins[]; .id? == $notifications) then .
else .plugins += [{id: $notifications}]
end |
.disabledPlugins = ((.disabledPlugins // []) - [$notifications]) |
if .disabledPlugins | index($builtin) then .
else
  .disabledPlugins += [$builtin] |
  .cloneSourceRestores = (((.cloneSourceRestores // []) - [$notifications]) + [$notifications])
end |
if .disabledPlugins | index("omarchy.idle") then .
else .disabledPlugins += ["omarchy.idle"]
end |
.idle.lock = 0 |
.bar.layout //= $defaults[0].bar.layout |
.bar.layout |= (
  set_widget("center"; null; {
    id: "omarchy.clock",
    format: "ddd d MMM h:mm AP",
    formatAlt: "d MMMM 'W'ww yyyy",
    verticalFormat: "HH\n—\nmm"
  }) |
  set_widget("centerEnd"; null; {
    id: "omarchy.elsewhen",
    cities: [
      {name: "Toronto", zone: "America/Toronto"},
      {name: "London", zone: "Europe/London"},
      {name: "Dubai", zone: "Asia/Dubai"},
      {name: "Tokyo", zone: "Asia/Tokyo"},
      {name: "Los Angeles", zone: "America/Los_Angeles"}
    ]
  }) |
  set_widget("right"; "omarchy.agents"; {
    id: "stappmus.activity-monitor",
    openExpanded: true
  })
)
