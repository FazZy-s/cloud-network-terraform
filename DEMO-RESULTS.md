# Demonstration results

**Run:** 12 December 2026, AWS Academy Learner Lab, us-east-1. Test clients and targets were the deployed lab instances. No public ALB, paid NAT Gateway or VPN was deployed.

## Infrastructure evidence

| Check | Observed |
| --- | --- |
| AWS topology | VPC 10.0.0.0/16, eight subnet associations, six running EC2 instances and four active private default routes through the Bastion ENI; management tables have no default routes. |
| Infrastructure automation | Management SG apply: 0 added, 1 changed, 0 destroyed. Management ACL apply: 3 added (ACL plus two associations), 0 changed, 0 destroyed. AWS confirmed both associations and VPC-only IPv4 allow/implicit deny in each direction. |
| Terraform convergence | Clean live plan after both applies: `No changes. Your infrastructure matches the configuration.` Exit 0. `terraform fmt -check`, `validate`, and two mock plans passed. |
| Admin path | SSH from the administrator PC to Bastion and, via SSH jump, to both Web, both App and DB A. NAT forwarding was active. |
| Allowed services | Both Web servers reached both App servers over TCP/8080. Both App servers received a MariaDB protocol greeting on TCP/3306. Local MariaDB `SELECT 1` returned 1. This is not a remote authenticated SQL query. |
| Blocked traffic | Direct Web A → DB A TCP/3306 timed out as expected. Web ingress policy allows HTTP from the ALB SG, not directly from the Internet. |
| Internet egress | App A, App B and DB A fetched an HTTPS endpoint without public IPs, all reporting the same egress IPv4 as the Bastion. |

## Performance and failure injection

| Test | Result | Scope |
| --- | --- | --- |
| Baseline round robin | 20/20 HTTP successes; App A 10, App B 10. Median 3.44 ms, p95 5.86 ms. | Client ran on Web A against loopback; Web sent each request to an actual private App, which checked the DB protocol. Sequential requests; not Internet, throughput or long-term availability measurements. |
| App A HTTP service stopped | 4/4 routed through App B and retained the DB protocol path. App A restored. | Real service stop on one deployed instance, not a stopped VM. |
| AZ A compute-tier fault simulated | 4/4 requests to Web B took App B after stopping Web A and App A services. Both services restored. | Does not simulate failure of AWS's AZ fabric; DB A and Bastion intentionally remained online. A complete loss of AZ A would break DB-backed traffic and private Internet egress. |
| Bastion NAT stopped briefly | App B outbound HTTPS timed out; Web B → App → DB still worked. NAT service was restored and private HTTPS egress recovered. | Only demo NAT rules removed briefly; Bastion SSH and VPC local routes were not withdrawn. |
| After restoration | 20/20 HTTP successes; App A 10, App B 10. Median 3.34 ms, p95 5.43 ms. | Same method as baseline. |

Sample `/route` response on Web B while App A was stopped:

```json
{"server":"WebServer-B","upstream":{"database":"mysql_handshake_ok","server":"AppServer-B"}}
```

## Suggested demonstration

1. Open `SUBMISSION.md`: point out the eight subnets, VPC-local routing, the single Bastion NAT, and the two optional enterprise paths.
2. Show the final Terraform plan summary and the live management ACL's two associated subnets.
3. Use Bastion/SSH jump to access both Web instances. From each Web host, `curl -fsS http://127.0.0.1/health` shows both App-to-DB paths. Call `/route` several times to show alternation. On DB A, run `sudo mariadb --protocol=socket -NB -e 'SELECT 1'`.
4. Demonstrate the denied Web-to-DB path and a private HTTPS request that exits via Bastion. Use the measured fault table above rather than leaving any service stopped.
5. Explain what is not claimed: public ALB/DNS/TLS, live on-premises VPN, a real AWS AZ failure, DB replication, and a production availability SLA.
