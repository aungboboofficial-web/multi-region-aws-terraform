# Multi-Region AWS Module— Terraform

A three-tier, three-region AWS environment built with Terraform, demonstrating
cross-region VPC peering, split-horizon DNS, internal and internet-facing load
balancers, and a bastion-based access pattern.

A single HTTP request travels **Singapore → Tokyo → Ireland** and returns a
nested JSON response showing every hop.

---

## Architecture

```
                            Internet
                                │
                                ▼
            ┌───────────────────────────────────────┐
            │  customer-profile-vpc   10.0.0.0/16   │
            │  ap-southeast-1 (Singapore)           │
            │                                       │
            │  PUBLIC   10.0.1.0/24, 10.0.2.0/24    │
            │    • bastion host (EIP)               │
            │    • customer-profile-alb  :80        │
            │                                       │
            │  PRIVATE  10.0.101.0/24, 10.0.102.0/24│
            │    • customer-profile  :9001          │
            └───────────────────┬───────────────────┘
                                │ VPC peering (cross-region)
                                ▼
            ┌───────────────────────────────────────┐
            │  account-vpc            172.16.0.0/16 │
            │  ap-northeast-1 (Tokyo)               │
            │                                       │
            │  PRIVATE  172.16.1.0/24, 172.16.2.0/24│
            │    • account-alb  :9002  (internal)   │
            │    • account      :9002               │
            └───────────────────┬───────────────────┘
                                │ VPC peering (cross-region)
                                ▼
            ┌───────────────────────────────────────┐
            │  statement-vpc          172.17.0.0/16 │
            │  eu-west-1 (Ireland)                  │
            │                                       │
            │  PRIVATE  172.17.1.0/24, 172.17.2.0/24│
            │    • statement-alb  :9003  (internal) │
            │    • statement      :9003             │
            └───────────────────────────────────────┘
```

**Peering is not transitive.** Singapore ↔ Tokyo and Tokyo ↔ Ireland exist;
Singapore cannot reach Ireland directly. Add a third peering connection if you
need that path.

---

## Request flow

| Hop | From | To | Port |
|-----|------|----|------|
| 1 | Internet | `customer-profile-alb` | 80 |
| 2 | `customer-profile-alb` | `customer-profile` instance | 9001 |
| 3 | `customer-profile` | `account.aincloud.net` → account ALB | 9002 |
| 4 | `account-alb` | `account` instance | 9002 |
| 5 | `account` | `statement.aincloud.net` → statement ALB | 9003 |
| 6 | `statement-alb` | `statement` instance | 9003 |

Each tier runs [HashiCorp `fake-service`](https://github.com/nicholasjackson/fake-service),
which calls its upstream and nests the response — so one request to the public
ALB returns the whole chain.

---

## Prerequisites

- Terraform `>= 1.5.7`
- AWS provider `>= 6.5`
- AWS CLI configured with a profile named `master-iam-admin`
- A registered domain (this config uses `aincloud.net`)

```bash
aws sts get-caller-identity --profile master-iam-admin
```

---

## File layout

| File | Contents |
|------|----------|
| `providers.tf` | Three **aliased** AWS providers — `singapore`, `tokyo`, `ireland`. No default provider exists, so every resource must name one. |
| `version.tf` | Terraform and provider version constraints (`aws`, `tls`) |
| `variables.tf` | All input variables with defaults |
| `terraform.tfvars` | Environment-specific values |
| `main.tf` | The three VPCs |
| `vpcpeering.tf` | Two cross-region peering connections, accepters, DNS options, routes |
| `securitygroup.tf` | Seven security groups — one per ALB, one per instance tier, one bastion |
| `keypairs.tf` | TLS key generation and regional `aws_key_pair` resources |
| `ec2.tf` | Region-specific AMI lookups and four EC2 instances |
| `alb.tf` | Three ALBs with target groups and listeners |
| `route53.tf` | Split-horizon DNS — one public zone, one private zone |
| `output.tf` | VPC IDs, ALB DNS names, instance IPs, private keys |

---

## Quick start

```bash
# 1. Set your workstation IP so SSH isn't open to the world
curl -s ifconfig.me
# put the result in terraform.tfvars as bastion_ssh_allowed_cidr = "x.x.x.x/32"

# 2. Deploy
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply

# 3. Extract the SSH keys
terraform output -raw bastion_private_key          > bastion.pem
terraform output -raw customer_profile_private_key > customer-profile.pem
terraform output -raw account_private_key          > account.pem
terraform output -raw statement_private_key        > statement.pem
chmod 400 *.pem

# 4. Connect
terraform output -raw ssh_command
```

Apply takes roughly 10 minutes, most of it waiting on the peering connections
and load balancers.

---

## Application setup

The instances have **no NAT gateway**, so they cannot reach the internet. The
`fake-service` binary must be copied in via the bastion.

On each instance, `/etc/systemd/system/fake-service.service`:

```ini
[Unit]
Description=HashiCorp demo fake-service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple

Environment="LISTEN_ADDR=0.0.0.0:9001"
Environment="NAME=customer-profile"
Environment="MESSAGE=Hello Billionaires | Retail Banking | profile"
Environment="UPSTREAM_URIS=http://account.aincloud.net:9002"

ExecStart=/usr/local/bin/fake-service

User=ec2-user
Group=ec2-user

Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
```

Per tier:

| Instance | `LISTEN_ADDR` | `NAME` | `UPSTREAM_URIS` |
|---|---|---|---|
| customer-profile | `0.0.0.0:9001` | `customer-profile` | `http://account.aincloud.net:9002` |
| account | `0.0.0.0:9002` | `account` | `http://statement.aincloud.net:9003` |
| statement | `0.0.0.0:9003` | `statement` | *(none — end of chain)* |

```bash
sudo systemctl daemon-reload
sudo systemctl enable fake-service
sudo systemctl start fake-service
sudo systemctl status fake-service
```

`daemon-reload` is required after any edit to the unit file.

---

## DNS

Two hosted zones share the name `aincloud.net`:

- **Public zone** — holds `customer.aincloud.net` → the internet-facing ALB
- **Private zone** — holds `account.aincloud.net` and `statement.aincloud.net`,
  associated with all three VPCs

Inside the VPCs the private zone answers **every** lookup for the domain and
never falls back to the public one, so `customer.aincloud.net` does not resolve
from inside the VPCs. That is intentional — if an internal service ever needs
it, add a copy of the record to the private zone.

If the domain's nameservers live elsewhere (Cloudflare, for instance), either
delegate to Route 53 using `terraform output public_zone_name_servers`, or keep
public DNS where it is and add a CNAME to the ALB's `*.elb.amazonaws.com` name.

---

## Security groups

References (`referenced_security_group_id`) work only **within a region**.
Anything crossing a region boundary must use a CIDR block.

| Group | Ingress | Egress |
|---|---|---|
| `bastion-sg` | 22 from your IP | all |
| `customer-alb-sg` | 80, 443 from internet | 9001 → CP VPC |
| `customer-profile-sg` | 22 from `bastion-sg`, 9001 from `customer-alb-sg` | all → own VPC, 9002 → account VPC |
| `account-alb-sg` | 9002 from CP VPC + own VPC | 9002 → account VPC |
| `account-sg` | 22 from CP VPC, 9002 from `account-alb-sg` | all → own VPC, 9003 → statement VPC |
| `statement-alb-sg` | 9003 from account VPC + own VPC | 9003 → statement VPC |
| `statement-sg` | 22 from CP + account VPC, 9003 from `statement-alb-sg` | all → own VPC |

**The `all → own VPC` egress rules are not optional.** Each instance needs to
reach the VPC DNS resolver at base + 2 (`10.0.0.2`, `172.16.0.2`, `172.17.0.2`)
on port 53. Without it, upstream hostnames fail to resolve before any traffic
leaves the subnet.

ALB egress rules deliberately use CIDRs rather than SG references: the instance
SG already references the ALB SG for ingress, and referencing back would create
a dependency cycle between the two Terraform modules.

---

## Access

```bash
# To the bastion
ssh -i bastion.pem ec2-user@$(terraform output -raw bastion_public_ip)

# Straight through to a private instance (ProxyJump)
ssh -J ec2-user@<bastion-ip> -i customer-profile.pem ec2-user@10.0.101.x
```

Or use agent forwarding so private keys never land on the bastion:

```bash
eval "$(ssh-agent -s)"
ssh-add customer-profile.pem account.pem statement.pem
ssh -A -i bastion.pem ec2-user@<bastion-ip>
```

Instance IPs:
```bash
terraform output instance_private_ips
```

Statement (Ireland) is reachable only by hopping through the account instance
in Tokyo, since Singapore and Ireland are not peered directly.

---

## Verifying

```bash
# End to end, from a browser or shell
terraform output alb_dns_names
curl -s http://<customer-profile-alb-dns>/ | head -40
```

A healthy response is HTTP 200 with `upstream_calls` nested two levels deep.

Per-tier, from each instance:

```bash
curl -s -m 5 -i localhost:<port>/            # is the app itself happy?
curl -s -m 5 -i http://<name>:<port>/        # does the ALB path work?
dig +short <name>                            # does DNS resolve?
```

Target health:

```bash
aws elbv2 describe-target-health --region ap-southeast-1 --profile master-iam-admin \
  --target-group-arn $(aws elbv2 describe-target-groups --region ap-southeast-1 \
    --profile master-iam-admin --names customer-tg \
    --query 'TargetGroups[0].TargetGroupArn' --output text) \
  --output table
```

---

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `InvalidAMIID.NotFound` | AMI IDs are region-specific — each region needs its own `data "aws_ami"` with the right `provider` |
| `InvalidVpcID.NotFound` on an SG | The SG's provider alias doesn't match the region its VPC lives in |
| `Undefined provider configuration` | `configuration_aliases` left in the root module, or a module block missing its `providers` argument |
| Target `unhealthy`, "Request timed out" | Security group blocking — usually the instance SG missing the app port from the ALB SG |
| Target `unhealthy`, "codes: [500]" | App reached but its upstream call failed — check DNS and the next tier |
| ALB returns 502 | Target connection dropped — often the instance can't resolve DNS (missing egress to own VPC) |
| ALB returns 503 | No healthy targets registered |
| `no such host` for an upstream | Record name mismatch, or the VPC isn't associated with the private zone |
| Connection times out across regions | Peering routes missing on one side, or an SG using an SG reference where a CIDR is required |
| `only alphanumeric characters and hyphens allowed in "name"` | ALB and target group names can't contain underscores |
| Terraform prompts for a variable | A module's variables were pasted into the root `variables.tf` |

Debugging order that works: **DNS → route → security group → application.**
Test `localhost:<port>` on the instance first to separate app problems from
network problems.

---


## Teardown

```bash
terraform destroy
```

If destroy fails on a load balancer, check `enable_deletion_protection` is
`false`. If it hangs on a security group, something outside Terraform is still
referencing it.

---

## Notes and limitations

- **No NAT gateway.** Private instances have no internet access. Add
  `enable_nat_gateway = true` to a VPC module if you need package installs
  (~$35/month per gateway).
- **No HTTPS.** Listeners are HTTP only. Production would need an ACM
  certificate and a 443 listener with a redirect from 80.
- **Private keys live in state.** `terraform.tfstate` holds them in plaintext.
  Keep it out of version control and use an encrypted remote backend for
  anything real.
- **Single instance per tier.** Subnets span two AZs (required by the ALB) but
  only one instance exists per tier. Add an Auto Scaling group for real
  redundancy.
- **`bastion_ssh_allowed_cidr` defaults to `0.0.0.0/0`.** Narrow it to your own
  address.
