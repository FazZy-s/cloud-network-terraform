# AWS Academy: Cloud Network Infrastructure

An existing two-AZ lab in us-east-1, managed by Terraform. Start with [the submission report](SUBMISSION.md) and [the measured demo results](DEMO-RESULTS.md). The temporary public ALB is now active on the existing FazZy lab. See [live URL and AWS console instructions](LIVE-DEMO.md). A fresh Terraform deployment still defaults to ALB disabled.

## Network design

```mermaid
flowchart LR
  Admin[Administrator IPv4] -->|SSH 22| Bastion
  Internet((Internet)) --> IGW[Internet Gateway]
  IGW --> ALB[Optional public ALB: HTTP 80]
  subgraph VPC["VPC 10.0.0.0/16"]
    subgraph A["Availability Zone A"]
      WebA["Public A 10.0.1.0/24: Web A"]
      Bastion["Bastion + NAT instance in Public A"]
      AppA["App A 10.0.11.0/24: App A"]
      DBA["Database A 10.0.21.0/24: DB A"]
      MgmtA["Management A 10.0.31.0/24: reserved"]
    end
    subgraph B["Availability Zone B"]
      WebB["Public B 10.0.2.0/24: Web B"]
      AppB["App B 10.0.12.0/24: App B"]
      DBB["Database B 10.0.22.0/24: reserved"]
      MgmtB["Management B 10.0.32.0/24: reserved"]
    end
  end
  ALB -->|HTTP 80| WebA & WebB
  WebA & WebB -->|TCP 8080| AppA & AppB
  AppA & AppB -->|MySQL 3306| DBA
  AppA & AppB & DBA & DBB -.->|Default route: HTTP/HTTPS NAT| Bastion
  Bastion -.-> IGW
```

- Both public subnets share the route table with a default route to the Internet Gateway. Each App and Database subnet has a default route to the Bastion ENI; both reserved Management subnets have local VPC routes only. East-west service traffic uses the VPC local route, not NAT.
- Direct public HTTP to Web A/B stays blocked by the Web security group. The optional ALB uses both public subnets and targets both web servers on HTTP/80. Public HTTPS is not configured; no certificate or HTTPS listener is provisioned.
- Admin SSH to Bastion is limited to the configured administrator IPv4 CIDR. Workload SSH is accepted from Bastion only. App ingress on 8080 is from Web; DB ingress on 3306 is from App. NAT ingress is limited to TCP 80/443 from the four App/Database subnets. No NAT Gateway is needed for this design.
- Bastion/NAT and DB A are single-instance dependencies. The second zones for Database and Management are network capacity, not failover. The shared Bastion also means a cross-AZ path for private egress from Zone B.

## Validate without changing AWS

1. Start AWS Academy Learner Lab and authorize AWS CLI locally with temporary Lab credentials. Keep all credentials, state, saved plans and SSH keys out of Git. The existing project on FazZy uses workspace `default`; verify that the expected VPC and resources are present before running a live plan. Do not select or create another workspace merely to match older notes.
2. Run `terraform fmt -check`, `terraform validate` and `terraform test`. The two Terraform tests are mock-provider plans and do not call AWS. The lab's existing public SSH key file is still required by the local configuration; never replace the AWS Key Pair to fix a local private-key mismatch.
3. Verify the current public IPv4 of the admin PC. In PowerShell, use `curl.exe -4 -fsS https://checkip.amazonaws.com/`. Use that value with `/32`, not an old address.
4. Confirm AWS auth with `aws sts get-caller-identity --region us-east-1`. Check the VPC, both Availability Zones, instance health, the Bastion ENI and source/destination check, subnet associations, route targets and actual Security Groups.
5. Run `terraform plan -input=false "-var=admin_cidr=<IPv4>/32"` and review the full result. The verified deployed configuration returns No changes. Review any drift or proposed action before applying, especially a Bastion, ENI, route, or Key Pair change. Do not apply a mock plan.
6. A fresh project has the ALB off by default. This live lab enables it via local settings. Only enable `enable_public_alb=true` if public HTTP is required and the Academy budget and permissions allow it. Review a new plan for the ALB, target group, listener and two attachments. The ALB is billed while running, even if no user visits. See [AWS ELB pricing](https://aws.amazon.com/elasticloadbalancing/pricing/).
7. After an approved change, rerun the plan with exactly the same inputs and capture `No changes` for the submission. A clean plan is evidence of config/state agreement, not of service availability.

## Demonstration checklist

| Evidence | Expected result | Status |
| --- | --- | --- |
| Workspace, VPC, subnets, associations, routes | Existing topology; four App/Database default routes use the live Bastion ENI | Confirmed in AWS |
| Bastion SSH and forwarding | Sign-in using the existing matching key; source/destination check off; `sysctl net.ipv4.ip_forward` returns `1`; OS firewall/NAT has a working forwarding and source NAT rule | Verified in lab; see DEMO-RESULTS.md for scope |
| Web A and Web B | Each serves HTTP/80 locally over SSH; if ALB enabled, both targets report healthy and the ALB URL responds | Verified in lab; see DEMO-RESULTS.md for scope |
| App A and B | From a web server, the configured application responds on TCP/8080; unrelated sources are blocked | Verified in lab; see DEMO-RESULTS.md for scope |
| Database A | From an application server, MySQL on 3306 is reachable; Web cannot connect directly | Verified in lab; see DEMO-RESULTS.md for scope |
| Private Internet egress | A private server can fetch an approved HTTPS endpoint without a public IP; the observed egress IP matches Bastion | Verified in lab; see DEMO-RESULTS.md for scope |
| Terraform convergence | Post-change plan reports no changes using the same inputs | Verified in lab; see DEMO-RESULTS.md for scope |

With no ALB, verify each web server from an authenticated Bastion session or with a local-only SSH tunnel over the authorized SSH path; do not open public HTTP on the instances just for the demonstration. First verify which web, application and database services are installed. This repository does not claim that listeners or guest NAT rules are configured merely because an EC2 instance is running. If the private key for the existing key pair is not available on FazZy, check approved access alternatives before planning any rekey.

References: [AWS NAT instance setup](https://docs.aws.amazon.com/vpc/latest/userguide/work-with-nat-instances.html) · [Terraform plan](https://developer.hashicorp.com/terraform/cli/commands/plan).
