# RouteNetLK Infrastructure

Terraform code for a 3-tier, 2-AZ web application on AWS (`ap-south-1`).

- **Frontend:** Angular on private S3, served by CloudFront
- **Backend:** Spring Boot on ECS Fargate behind an internal ALB
- **Database:** RDS MySQL

## Design vs implementation

### Design architecture (Multi-AZ)

<p align="center">
  <img src="docs/design-architecture.png" alt="Design architecture" width="700">
</p>

### As-built architecture

<p align="center">
  <img src="docs/as-built-architecture.png" alt="As-built architecture" width="700">
</p>

The network, load balancer and ECS service span two Availability Zones, as designed.
The database was designed as Multi-AZ but is deployed **Single-AZ** (`ap-south-1b`)
with 1-day backups, because of AWS Free plan limits. An AZ failure there takes
the database offline.

GuardDuty, AWS Config, Security Hub, Inspector and Budgets appear in the design
but are not provisioned by this code.

## Repository layout

| Path | Contents |
|---|---|
| `bootstrap/` | State bucket and GitHub OIDC roles (applied locally) |
| `infra/` | Root module (applied by the pipeline) |
| `modules/network` | VPC, subnets, NAT, endpoints |
| `modules/security` | Security groups, NACLs, ECS roles |
| `modules/database` | RDS MySQL |
| `modules/compute` | Internal ALB, ECS cluster and service |
| `modules/frontend` | S3, CloudFront, WAF |
| `modules/monitoring` | Alarms, SNS, auto scaling, flow logs, CloudTrail |
| `docs/` | Diagrams, runbooks, screenshots |

## Prerequisites

Terraform >= 1.11, AWS CLI v2, Git, and AWS credentials with admin rights for the bootstrap step.

## Deployment

1. `terraform -chdir=bootstrap init` then `apply`.
2. Set the repository variables `AWS_PLAN_ROLE_ARN` and `AWS_APPLY_ROLE_ARN`.
3. Set the bucket name in `infra/backend.tf`.
4. Create a branch, open a pull request and review the plan. Merging to `main` applies it.

A from-scratch build cannot run in one apply:

- The ECS service needs an image in ECR and values in the `routenet-prod/app` secret.
- The `CloudFront-VPCOrigins-Service-SG` rule only works after the VPC origin exists.

## Monitoring and alerting

- CloudWatch alarms for ECS, RDS, healthy targets and ALB 5xx rate, sent by email through SNS
- ECS auto scaling on CPU (1 to 2 tasks)
- VPC Flow Logs and a multi-region CloudTrail
- EventBridge alerts for security group and network ACL changes

The email subscription is created manually, so no address is stored in the code.

## Application pipelines

The backend and frontend live in separate repositories and deploy with their own GitHub Actions workflows, using OIDC roles defined in `bootstrap/`. No AWS access keys are stored.

## Verification

```powershell
powershell -ExecutionPolicy Bypass -File scripts/infra-status.ps1
```

## Verification

<p align="center">
  <img src="docs/screenshots/status-1.png" alt="Status 1" width="700">
</p>
<p align="center">
  <img src="docs/screenshots/status-2.png" alt="Status 2" width="700">
</p>
<p align="center">
  <img src="docs/screenshots/status-3.png" alt="Status 3" width="700">
</p>
<p align="center">
  <img src="docs/screenshots/status-4.png" alt="Status 4" width="700">
</p>

## Design decisions

| Decision | Reason | Trade-off |
|---|---|---|
| ECS Fargate | No servers to manage | Higher unit price than EC2 |
| Internal ALB with CloudFront VPC origin | No public ALB or domain needed | HTTP inside AWS |
| NAT gateway per AZ | Outbound access survives an AZ failure | Doubles NAT cost |
| VPC endpoints | AWS API traffic stays private | Billed per endpoint per AZ |
| RDS Single-AZ | AWS Free plan limits | No database failover |
| One Fargate task (max 2) | In-memory SSE, low cost | Brief downtime if the task fails |
| GitHub OIDC | No stored access keys | IAM trust setup per repository |
| Remote state in S3 with lockfile | Safe state for the pipeline | Separate bootstrap step |

## Estimated cost

Approximate on-demand cost in `ap-south-1`, 730 hours, light traffic, before tax and credits.

| Component | USD / month |
|---|---|
| NAT gateways (2) | ~82 |
| Interface endpoints (4 services x 2 AZs) | ~76 |
| Application Load Balancer | ~18 |
| Fargate (1 task, 0.5 vCPU, 1 GB) | ~19 |
| RDS MySQL db.t4g.micro, 20 GB | ~18 |
| Public IPv4 (2) | ~7 |
| WAF, Secrets Manager, KMS | ~10 |
| **Total** | **~230** |

Data transfer, logs and CloudTrail storage are extra. NAT gateways and endpoints
are the largest part: a non-production setup could use one NAT gateway and drop
the interface endpoints.

## Known limitations

- Single environment, no separate test stage.
- Auto scaling allows two backend tasks, but notifications (SSE) are held in memory, so some may be missed when scaled out.
- `ddl-auto=update` is used instead of database migrations.
- Default CloudFront domain, and HTTP between CloudFront, ALB and ECS inside AWS.
- Some Spring CVEs are accepted temporarily in the backend `.trivyignore`.
- GuardDuty is designed but not enabled because of an account plan restriction.
- AWS Config, Security Hub, Inspector, `us-east-1` alerts and S3 Object Lock are not implemented.

## Cost and cleanup

NAT gateways, interface endpoints, ALB, RDS and Fargate are billed while they exist. Before destroying:

1. Turn off RDS `deletion_protection` with a separate apply.
2. Empty the ECR repository.
   The CloudTrail bucket is removed with its logs (`force_destroy`).
3. Run `terraform -chdir=infra destroy`.
4. The state bucket in `bootstrap/` is protected with `prevent_destroy` and remains.