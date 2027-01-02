# `upcloud-firewall` Module

Firewall rules of one [UpCloud](https://upcloud.com) server. Takes the same `rules` as [`hcloud-firewall`](../hcloud-firewall/), and converts them for UpCloud:

- Every CIDR becomes a rule of its own, with a start and end address and its address family.
- The last two rules are the defaults: other incoming traffic is dropped, other outgoing traffic is accepted or dropped (`default_outgoing_action`).
- Mistakes stop the plan, so that no rule gets lost or opens more than expected.

The firewall has to be on at the server, which is the default of [`upcloud-ephemeral-server`](../upcloud-ephemeral-server/). It filters the public and utility network, but not private networks.

> [!IMPORTANT]
> **Answers to DNS, NTP and ping need incoming rules.** The firewall doesn't remember connections. Answers to outgoing TCP connections get through, but answers to outgoing UDP and ICMP don't, [says UpCloud](https://upcloud.com/docs/products/networking/firewall/). Without a rule for DNS, the server can't resolve names.

## Usage

```hcl
module "firewall" {
  source = "git::https://github.com/bumuellp/tofu-bum.git//modules/upcloud-firewall?ref=<version>"

  server_id = module.server.id

  rules = [
    { direction = "in", protocol = "tcp", port = "443", source_ips = ["0.0.0.0/0", "::/0"], description = "HTTPS" },

    # Answers arrive at a random high port. Only allow the servers that are asked.
    {
      direction   = "in"
      protocol    = "udp"
      port        = "1024-65535"
      source_ips  = ["94.237.127.9/32", "94.237.40.9/32"] # DNS servers of UpCloud, compare with the server
      description = "Answers to DNS"
    },
    {
      direction   = "in"
      protocol    = "udp"
      port        = "1024-65535"
      source_ips  = ["192.0.2.123/32"] # the NTP server that is configured on the server
      description = "Answers to NTP"
    },

    # Also allows others to ping the server
    { direction = "in", protocol = "icmp", source_ips = ["0.0.0.0/0", "::/0"], description = "Ping and its answers" },
  ]
}
```

Some NTP clients send from port 123 instead of a high port. Their answers need `port = "123"`.

To limit outgoing traffic, drop it by default and allow what is needed:

```hcl
  default_outgoing_action = "drop"

  rules = [
    { direction = "out", protocol = "udp", port = "53", destination_ips = ["94.237.127.9/32", "94.237.40.9/32"], description = "DNS" },
    { direction = "out", protocol = "tcp", port = "443", destination_ips = ["0.0.0.0/0", "::/0"], description = "HTTPS" },
    # ... and the incoming rules from above
  ]
```

## Inputs

| Name | Description | Default |
| :--- | :--- | :--- |
| `server_id` | ID of the server that the rules belong to. | required |
| `rules` | Traffic to allow, see below. | `[]` |
| `default_outgoing_action` | What happens to outgoing traffic without a matching rule: `accept` or `drop`. | `"accept"` |

Each rule has these fields:

| Name | Description |
| :--- | :--- |
| `direction` | `in` or `out`. |
| `protocol` | `tcp`, `udp` or `icmp`. UpCloud doesn't know `gre` and `esp`. |
| `port` | Destination port for `tcp` and `udp`: `"80"`, `"80-90"` or `"any"`. Not allowed for `icmp`. |
| `source_ips` | CIDRs, for `in` only. Use `["0.0.0.0/0", "::/0"]` for every address. |
| `destination_ips` | CIDRs, for `out` only. |
| `description` | Optional, up to 250 characters. |

## Outputs

| Name | Description |
| :--- | :--- |
| `id` | ID of the rules, the same as the ID of the server. |

## Differences to `hcloud-firewall`

- **The rules belong to exactly one server.** Use the module once per server. It replaces all rules of the server, also those that were added elsewhere.
- **Outgoing rules need `default_outgoing_action = "drop"`.** Hetzner blocks other outgoing traffic as soon as there is one outgoing rule. Here they would have no effect with `accept`, so the module refuses that.
- **At most 1000 rules per server**, including the two default rules. Each CIDR counts as one.
- **The rules arrive after the server was created.** Until then the defaults of a new server apply, which are incoming `drop` and outgoing `accept` according to UpCloud. Don't rely on `default_outgoing_action = "drop"` during the first minutes.

## Not verified

The module was checked against version 5.53.0 of the provider, but not with a real account. Still open:

- Whether `icmp` with an IPv6 CIDR covers all of ICMPv6, and whether IPv6 works without such a rule. Allow `icmp` from `::/0` when the server uses IPv6.
- Whether answers to incoming TCP connections get through with `default_outgoing_action = "drop"`. UpCloud only describes answers to outgoing ones.
- Whether UpCloud returns IPv6 addresses in the same notation. If not, every plan shows a change.
- What applies between the deletion of the rules and the deletion of the server.
