# Live AWS load balancer demonstration

**Live endpoint:** http://cloud-network-web-alb-237735759.us-east-1.elb.amazonaws.com/

Click **Run 24 probes**. The browser sends actual requests through the Application Load Balancer; the page draws the WebServer distribution and latency per request, and logs which private AppServer was used. The page handles no user data or credentials and intentionally uses HTTP for the temporary lab.

## Find it in AWS

1. Region **US East (N. Virginia), us-east-1**.
2. **EC2 → Load Balancers → cloud-network-web-alb → Monitoring**. The load balancer's Details tab shows the public DNS name. Its listener listens on HTTP port 80.
3. **EC2 → Target Groups → cloud-network-web-tg → Targets**. Both WebServer A and B should be Healthy. The Attributes tab shows round robin and disabled stickiness.
4. **CloudWatch → Metrics → All metrics → ApplicationELB**. Filter to cloud-network-web-alb or cloud-network-web-tg. Use RequestCount (Sum), TargetResponseTime (p95; seconds), and HealthyHostCount (Minimum). Standard ALB metrics aggregate per minute and can arrive after a delay.

Verified from FazZy at 13:39–13:40 UTC on 12 December 2026: 24/24 HTTP 200; Web A/B 12/12; App A/B 12/12; MariaDB greeting 24/24. Median 127.46 ms and p95 129.38 ms are end-to-end from FazZy, not the AWS target latency or the earlier in-VPC baseline. Two target instances were healthy before the sample. The final Terraform plan with the ALB enabled returned No changes.

## Rebuild or remove the demo

- `guest/load-balancer.html` is static UI served by `guest/configure-http-demo.sh` on the two Web guests. When setting up each Web guest, pass the site file as the third script argument. The App role is unchanged. The `/route` response exposes only synthetic server labels and database protocol health.
- `enable_public_alb=true` controls the five ALB resources. The current FazZy project has a local ignored `demo.auto.tfvars` setting so the ALB is not accidentally removed by a plain plan. The source remains off by default for a fresh lab. Keep scope explicit in either environment.
- Keep the ALB on until the demonstration is finished, then review the plan with `-var=enable_public_alb=false`. The expected change is deletion of the five ALB-related Terraform resources only. Do not use `terraform destroy`. ALB consumes credits while running. The VPN remains a design, not an AWS resource.

Historical pre-ALB results are retained in `DEMO-RESULTS.md`. This file supersedes the older statements that the ALB was not yet deployed.


## Health check repair - 12 December 2026

The original greeting-only probe eventually triggered MariaDB host blocking (error 1129). Both AppServers now authenticate as host-specific, no-schema-privilege lab_health users and run SELECT 1. systemd LoadCredential provides the root-only local config file. The previous captured measurements are historical. The repaired live ALB returned 48/48 HTTP 200 responses; Web A/B 24/24 and App A/B 24/24. MariaDB Aborted_connects did not increment during this verification.
