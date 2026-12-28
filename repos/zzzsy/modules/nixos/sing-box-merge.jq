# Replace entries with matching tags, retaining unrelated subscription entries.
def overlay_tags($extra):
  ($extra | map(.tag)) as $tags
  | map(select(.tag as $tag | $tags | index($tag) | not)) + $extra;

# Merge endpoint overlays without replacing subscription arrays.
def overlay_network($overlay):
  .endpoints = ((.endpoints // []) | overlay_tags($overlay.endpoints))
  | .dns.servers = ((.dns.servers // []) | overlay_tags($overlay.dns.servers))
  | .dns.rules = ($overlay.dns.rules + (.dns.rules // []))
  # Keep leading sniffing/DNS interception ahead of learned VPN routes.
  | .route.rules = (
      (.route.rules // []) as $rules
      | ($rules | map(.action != "sniff" and .action != "hijack-dns")
          | index(true) // length) as $offset
      | $rules[:$offset] + $overlay.route.rules + $rules[$offset:]
    );

if type != "object" or (.outbounds | type != "array" or length == 0) then
  error("subscription must contain a non-empty outbounds array")
else
  .services as $subscriptionServices
  | . * $local[0]
  | .services = (
      [($subscriptionServices // [])[] | select(.type != "api")]
      | overlay_tags($local[0].services // [])
    )
  | del(.experimental.clash_api)
  | if $ovpn then overlay_network($vpn[0]) else . end
  # Prefer tailnet destinations over any overlapping OpenVPN routes.
  | if $tailscale[0] != {} then overlay_network($tailscale[0]) else . end
  | .outbounds |= (
      if any(.tag == "direct") then .
      else . + [{type: "direct", tag: "direct"}]
      end
    )
  # Keep Transmission direct even when the VPN overlay is enabled.
  # Preserve sniffing/DNS interception and all existing subscription routes.
  | .route.rules = (
      (.route.rules // []) as $rules
      | ($rules | map(.action != "sniff" and .action != "hijack-dns")
          | index(true) // length) as $offset
      | $rules[:$offset] + [{
          process_name: ["transmission-daemon"],
          action: "route",
          outbound: "direct"
        }] + $rules[$offset:]
    )
end
