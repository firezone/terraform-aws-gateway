# Firezone Gateway module for AWS

Deploys one or more [Firezone](https://www.firezone.dev) Gateways as EC2
instances in an existing VPC. Each instance installs the `firezone-gateway`
package from the Firezone APT repository on first boot and registers itself
with your Firezone account.

## Prerequisites

- A Firezone account with a Site to deploy Gateways into. Generate deploy
  tokens from the admin portal under **Sites → \<site\> → Deploy Gateway**.
- An existing VPC with a subnet for the instances and egress to the internet
  (Internet Gateway or NAT) so the Gateways can reach the Firezone API.
- A Debian-based AMI (Ubuntu LTS recommended) — the install step uses
  `apt-get`.

## Usage

```hcl
module "gateway" {
  source = "firezone/gateway/aws"

  # One single-owner token per Gateway instance; one instance is deployed
  # per token.
  firezone_tokens = var.firezone_tokens

  base_ami          = data.aws_ami_ids.ubuntu.ids[0]
  availability_zone = "us-east-1a"

  vpc                      = aws_vpc.main.id
  private_subnet           = aws_subnet.private.id
  instance_security_groups = [aws_security_group.instance.id]
}
```

See [examples/internet-gateway](./examples/internet-gateway) for a complete
working example including the VPC, routing, security groups, and Elastic IPs.

### Legacy: multi-owner token

Multi-owner tokens are considered legacy and should only be used for existing
deployments. A single token is shared by every Gateway instance, and the
instance count is set with `replicas`:

```hcl
module "gateway" {
  source = "firezone/gateway/aws"

  # A single multi-owner token shared by all Gateway instances (legacy).
  firezone_token = var.firezone_token
  replicas       = 3

  base_ami          = data.aws_ami_ids.ubuntu.ids[0]
  availability_zone = "us-east-1a"

  vpc                      = aws_vpc.main.id
  private_subnet           = aws_subnet.private.id
  instance_security_groups = [aws_security_group.instance.id]
}
```

## Token modes

The module supports both Firezone token types. Set exactly one of the two
variables:

| Mode | Variable | Behavior |
|------|----------|----------|
| Single-owner (default) | `firezone_tokens` | One token per instance; one Gateway instance is deployed per token in the list. Each token can only be used by one connected Gateway at a time. |
| Multi-owner (legacy) | `firezone_token` | A single token shared by every Gateway instance in the cluster; the instance count is set with `replicas`. |

Single-owner tokens are the default way to deploy Gateways. Multi-owner tokens
are considered legacy and are supported for existing deployments only; new
deployments should use single-owner tokens.

With single-owner tokens, the number of Gateway instances is determined by the
length of the token list — to scale up, append tokens; to scale down, remove
tokens from the end. Do not set `replicas` in this mode. Tokens are assigned
to instances by list position: `firezone_tokens[0]` goes to instance `0`, and
so on. A single-owner token can be reused by a replacement instance once the
previous Gateway using it has disconnected from the portal. When changing the
list, replace tokens in place rather than removing entries from the middle —
removing a middle entry shifts every token after it to a different instance
and forces those instances to be replaced.

## High availability

Deploy at least 3 replicas for high availability. Gateways in the same Site
automatically load-balance and fail over. See the
[Gateway deployment docs](https://www.firezone.dev/kb/deploy/gateways) for
sizing and architecture recommendations.

## Upgrading and instance replacement

Set `firezone_version` to the Gateway version you want, for example `"1.6.5"`.
With the default `"latest"`, each instance installs the newest release at the
time it is created.

To upgrade, change `firezone_version` and run `terraform apply`. The token and
settings are passed via `user_data`, so changing `firezone_version`, tokens, or
logging settings replaces the instances. Each new instance is created before
its old one is destroyed. With a single-owner token, the new Gateway retries
until the old one disconnects. Terraform replaces all instances in the same
apply, so to keep the other Gateways in the Site serving traffic, replace them
one at a time with `-replace`:

```bash
terraform apply -replace='module.gateway.aws_instance.gateway[0]'
```

You can also upgrade a running instance in place with
`sudo apt-get update && sudo apt-get install --only-upgrade firezone-gateway`.

## Host setup

Besides the Gateway, each instance gets:

- APT settings that wait for package locks held by other agents and retry failed downloads.
- The `firezone-archive-keyring` package, which keeps the Firezone APT key current.
- Bounded logs: the journal is capped at 256 MB, and rsyslog files rotate at 100 MB, checked every five minutes.
- An optional swap file, set with `swap_size_gb`.

## Telemetry

The module sets `OTEL_RESOURCE_ATTRIBUTES` to
`cloud.provider=aws,cloud.region=<region>`, so the Gateway's OpenTelemetry
metrics carry the cloud and region. The Gateway sends crash reports unless
`firezone_no_telemetry` is set.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| `base_ami` | The base AMI for the instances. This module assumes a Debian-based AMI. | `string` | n/a | yes |
| `availability_zone` | The availability zone to deploy the instances in. | `string` | n/a | yes |
| `vpc` | The VPC id to use. | `string` | n/a | yes |
| `private_subnet` | The private subnet id. | `string` | n/a | yes |
| `instance_security_groups` | The security group ids to attach to the instances. | `list(string)` | n/a | yes |
| `firezone_tokens` | A list of single-owner Firezone tokens, one per Gateway instance. One instance is deployed per token. Mutually exclusive with `firezone_token`. | `list(string)` | `null` | one of |
| `firezone_token` | A multi-owner Firezone token shared by all Gateway instances (legacy). Mutually exclusive with `firezone_tokens`. | `string` | `null` | one of |
| `replicas` | The number of Gateway instances to deploy when using `firezone_token` (legacy). Must not be set with `firezone_tokens`. | `number` | `3` | no |
| `firezone_version` | The Gateway version to install from the Firezone APT repository, or `"latest"`. Changing it replaces the instances. | `string` | `"latest"` | no |
| `instance_type` | The instance type. Gateways are lightweight; see [sizing recommendations](https://www.firezone.dev/kb/deploy/gateways#sizing-recommendations). | `string` | `"t3.nano"` | no |
| `auto_upgrade_schedule` | When to upgrade the Gateway package from the Firezone APT repository in place, as a systemd `OnCalendar` expression such as `"minutely"` or `"*-*-* 03:00:00"`. Requires `firezone_version = "latest"`. No in-place upgrades when `null`. Changing it replaces the instances. | `string` | `null` | no |
| `firezone_apt_distribution` | The Firezone APT repository distribution: `"stable"` for released versions, or `"preview"` for builds that are not released yet. Changing it replaces the instances. | `string` | `"stable"` | no |
| `firezone_api_url` | The Firezone API URL. | `string` | `"wss://api.firezone.dev"` | no |
| `attach_public_ips` | Whether to attach public IPs to the instances. | `bool` | `true` | no |
| `aws_eip_ids` | Elastic IP ids to attach to the instances. Must be the same length as `replicas` if provided. | `list(string)` | `[]` | no |
| `log_level` | Sets `RUST_LOG` for the Gateway process. | `string` | `"info"` | no |
| `log_format` | Sets `FIREZONE_LOG_FORMAT`. Either `human` or `json`. | `string` | `"human"` | no |
| `enable_flow_logs` | Sets `FIREZONE_FLOW_LOGS=true` for the Gateway. | `bool` | `false` | no |
| `firezone_no_telemetry` | Sets `FIREZONE_NO_TELEMETRY=true`, which turns off the Gateway's crash reporting. | `bool` | `false` | no |
| `rust_backtrace` | Sets `RUST_BACKTRACE` for the Gateway process: `"0"`, `"1"` or `"full"`. | `string` | `null` | no |
| `extra_tags` | Extra tags for the instances. | `map(string)` | `{}` | no |
| `swap_size_gb` | Size of the swap file in GB, or `0` for no swap. Changing it replaces the instances. | `number` | `0` | no |
| `additional_startup_commands` | Additional shell commands to run on each instance after the Gateway starts. Changing it replaces the instances. | `list(string)` | `[]` | no |

## Outputs

This module currently exposes no outputs.

## Examples

- [Internet Gateway](./examples/internet-gateway): Deploy one or more Firezone
  Gateways in a single AWS VPC configured with an Internet Gateway for egress.
  The Gateways are associated with dedicated Elastic IPs to minimize IP churn.
  Read this if you're looking to deploy Firezone Gateways to AWS that need to
  communicate with the internet using static IPs.

## License

See [LICENSE](./LICENSE).
