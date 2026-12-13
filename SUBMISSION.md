# Cloud Network Infrastructure Design

**Scenario:** hybrid migration from an enterprise data centre into AWS. **Lab:** AWS Academy Learner Lab, us-east-1, two Availability Zones, VPC 10.0.0.0/16. **Implementation:** Terraform-managed network plus repeatable deployment scripts for existing Amazon Linux 2023 guests.

## 1. Architecture and hybrid connectivity

```mermaid
flowchart LR
  Browser[Internet users] -.-> Edge[Proposed public ALB with TLS and health checks]
  Admin[Approved administrator] -->|SSH TCP 22, source /32| Bastion[Bastion in Public A]
  Edge -.-> WebA[Web A, public subnet A]
  Edge -.-> WebB[Web B, public subnet B]
  WebA -->|TCP 8080| Apps[App A and App B]
  WebB -->|TCP 8080| Apps
  Apps -->|TCP 3306| DB[MariaDB A]
  Apps --> NAT[Bastion NAT, TCP 80/443]
  DB --> NAT
  NAT --> IGW[Internet Gateway]
  Corp[On-premises 172.20.0.0/16] -.-> CPE[Two enterprise gateways and uplinks]
  CPE -.->|Two BGP IPsec connections, two tunnels per connection| VGW[AWS virtual private gateway]
  VGW -.-> Mgmt[Management subnets A and B]
```

Solid paths are deployed in the lab. Dotted paths show design or optional Terraform, not resources claimed as deployed. The two Web services were exercised via the authorized SSH path, with application-tier round robin behind each Web server. The optional ALB configuration is HTTP-only; production TLS on 443 requires a domain, ACM certificate and a TLS listener.

**On-prem design.** Use non-overlapping 172.20.0.0/16 on premises, with example admin VLAN 172.20.10.0/24. Terminate IPsec into a virtual private gateway (VGW), with two enterprise devices on independent uplinks. Each connection has two tunnels and runs BGP. Prefer one path according to the agreed BGP policy and retain the other as fallback; do not assume ECMP. On premises, accept only the agreed cloud prefixes and permit only the admin VLAN to initiate management flows. In AWS, install the return path to the permitted enterprise admin prefix on Management route tables, update the Management subnet ACL for that prefix in both directions, and restrict target security groups to approved ports and sources. Do not propagate enterprise routes into public or database tables. Do not use the VGW as an internet default route. A production private admin endpoint in each Management subnet would provide an entry path without changing the existing lab Bastion.

**Hybrid acceptance test (not deployed):** verify BGP learning in both directions; measure a continuous admin connection while taking one tunnel down, then one enterprise device down; confirm failover and recovery times; verify direct enterprise-to-DB access is denied. No enterprise endpoint, VPN, tunnel failure or connection timings were available in this lab.

## 2. IP plan and routing

| Segment | AZ A | AZ B | Default / purpose |
| --- | --- | --- | --- |
| Public | 10.0.1.0/24 | 10.0.2.0/24 | Shared 0.0.0.0/0 → IGW; Web A/B and Bastion in A |
| Application | 10.0.11.0/24 | 10.0.12.0/24 | Separate 0.0.0.0/0 → Bastion ENI; App A/B, no public IPs |
| Database | 10.0.21.0/24 | 10.0.22.0/24 | Separate 0.0.0.0/0 → Bastion ENI; DB only in A |
| Management | 10.0.31.0/24 | 10.0.32.0/24 | Reserved, VPC local route only |
| Enterprise | 172.20.0.0/16 | proposed | Dynamic VPN; 172.20.10.0/24 example admin source |

All eight subnets are disjoint. AWS reserves five addresses per /24, leaving 251 assignable per subnet. AWS's VPC-local route handles east-west traffic; the public/Internet default does not carry Web-to-App or App-to-DB traffic. App and Database egress uses scoped Linux TCP masquerading and the existing primary Bastion ENI, with source/destination check disabled. Management is empty; it has no default route and is not the Bastion's subnet.

## 3. Security and automation

| Boundary | Allowed ingress | Notes |
| --- | --- | --- |
| Web edge SG | Internet → TCP 80/443 | SG exists; optional HTTP ALB disabled in lab. No Internet listener was deployed. |
| Web SG | ALB SG → TCP 80; Bastion SG → TCP 22 | No direct public HTTP rule on instances. |
| App SG | Web SG → TCP 8080; Bastion SG → TCP 22 | App has no public IP. |
| DB SG | App SG → TCP 3306; Bastion SG → TCP 22 | DB bound to private address. Local SQL check plus remote MySQL protocol handshake. |
| Bastion SG | Admin /32 → TCP 22; the four routed App/DB CIDRs → TCP 80/443 | NAT ingress is not open to the Internet. Lab instances require IMDSv2. |
| Management NACL | VPC IPv4 only in both directions; implicit deny otherwise | Stateless outer boundary on both reserved Management subnets. Workload subnets retain original ACL; use stateful SGs for their role policy. Before tightening them, design bidirectional application and ephemeral return rules. |

Terraform demonstration: in-place SSH and NAT security-group update; separate creation of the management ACL and two associations; optional ALB expressed in code but not deployed. Local mock tests cover NAT constraints, the optional ALB, and Academy-budget-safe defaults. Guest scripts persist forwarding, the demo web/application services and the database through systemd without replacing any EC2 instance.

## 4. Resilience, performance, cost and scale

- **Scalability:** put the public ALB in both AZs, use health checks with Auto Scaling Groups and launch templates, and externalise application configuration. Keep App/DB private. The demo has fixed addresses and deliberately does not claim elastic scaling.
- **Reliability:** two Web and two App processes can tolerate a single application-service failure. MariaDB A and the Bastion remain single points of failure. A full AZ A outage would remove the database and NAT; the lab's simulated AZ fault removes only Web A and App A. Production option: Multi-AZ managed DB and one NAT path per AZ, independent VPN devices and tunnel health monitoring.
- **Security:** default-deny role boundaries, scoped admin access, no private public IPs. Production additions: TLS, session-based admin access, secrets management, tighter egress, VPC Flow Logs with retention, and audit alarms. Demo endpoints contain only synthetic health information, not business data.
- **Cost and operations:** the deployed shape incurs the existing six EC2/EBS and public IPv4 usage plus applicable data transfer. The NAT instance shares the existing Bastion, saving a separate NAT Gateway hourly/data-processing item but increasing maintenance and cross-AZ dependency. An ALB adds hourly and capacity-unit charges; VPN adds connection-hour and transfer charges. Multi-AZ DB and independent egress increase spend but remove the two documented single points of failure. For estimates use current regional rates and assumptions for hours, traffic and storage; lab credit/remaining budget is not asserted here.

## References

- [AWS VPC subnet CIDR and reserved addresses](https://docs.aws.amazon.com/vpc/latest/userguide/subnet-sizing.html)
- [AWS NAT instance design](https://docs.aws.amazon.com/vpc/latest/userguide/work-with-nat-instances.html)
- [Redundant Site-to-Site VPN connections](https://docs.aws.amazon.com/vpn/latest/s2svpn/vpn-redundant-connection.html)
- [Elastic Load Balancing pricing](https://aws.amazon.com/elasticloadbalancing/pricing/)
- [Amazon VPC pricing](https://aws.amazon.com/vpc/pricing/)

See `DEMO-RESULTS.md` for measured data, fault-injection scope and pass/fail evidence.
