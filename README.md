# Two ECS services, one load balancer

A CloudFormation lab for **Amazon ECS Gateway**. Two independent ECS services on Fargate get separate AWS-generated HTTPS hostnames on one internet-facing Application Load Balancer (ALB). The lab creates its own VPC and ECS cluster. No EKS cluster, NAT gateway, custom domain, or manually defined listener is needed.

## Prerequisites

- Authenticated AWS CLI v2 with the ECS Gateway commands available, plus Bash (Git Bash works on Windows) and curl.
- A Region that supports Amazon ECS Gateway. The walkthrough uses `us-east-1`.
- Permission to deploy CloudFormation and manage the lab's VPC, ECS, CloudWatch Logs, and IAM resources, to pass the IAM roles, and to create the ECS service-linked role if it is absent.

This is a disposable lab. It creates public demo endpoints and incurs charges for Fargate, the ALB, public IPv4 addresses, and log usage. Do not put real data in the demos. Deletion protection is explicitly disabled for the lab.

## Run the lab

```bash
export AWS_REGION=us-east-1
export STACK_NAME=ecs-gateway-lab
aws sts get-caller-identity
```

Verify that you are in the intended account. If the stack name is already in use, choose another. Apply one phase at a time and run `./lab.sh status` afterward.

| Phase | Expected steady state |
| --- | --- |
| `./lab.sh apply base` | Active cluster association, zero managed ALBs |
| `./lab.sh apply catalog` | One managed ALB, one route, `catalog` reachable |
| `./lab.sh apply both` | Same ALB, two routes, both services reachable |
| `./lab.sh apply orders-only` | Both services still run, only `orders` has a route |
| `./lab.sh apply no-ingress` | Both services still run, no routes, managed ALB eventually removed |

```bash
./lab.sh status
./lab.sh probe catalog
./lab.sh probe orders
```

Probe each service in a phase where it has a route. A successful stack deployment does not guarantee that a public endpoint is reachable. DNS and target health may take time. To verify the old catalog endpoint after detachment, save `catalog_url="$(./lab.sh url catalog)"` while both routes are active. After detachment it no longer serves the app. DNS caching and route cleanup can affect the exact error and timing.

For further inspection, use `aws ecs describe-gateway-route` and `aws ecs describe-service-revisions`. The latter lists the production target group per deployed service revision. Avoid publishing raw CLI output containing live hostnames and resource identifiers.

## Clean up

```bash
./lab.sh delete
```

If a deployment fails, check CloudFormation Events and ECS service events. In a new account, IAM roles may need a short moment to propagate. Do not manually delete ECS Gateway-managed listener rules or remove their managed tags. If deleting a failed stack, use `./lab.sh delete` directly and inspect its Events if deletion does not complete.

[Create and manage an ECS Gateway](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/gateway-managing.html) · [Connect ECS services](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/gateway-connect-service.html) · [Monitor an ECS Gateway](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/gateway-monitoring.html)
