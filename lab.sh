#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
export AWS_PAGER=""
region="${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-1}}"
stack="${STACK_NAME:-ecs-gateway-lab}"
run() { aws --region "$region" "$@"; }

case "${1:-}" in
  apply)
    case "${2:-}" in
      base|catalog|both|orders-only|no-ingress) phase="$2" ;;
      *) echo 'Usage: ./lab.sh apply {base|catalog|both|orders-only|no-ingress}' >&2; exit 2 ;;
    esac
    run cloudformation deploy --template-file template.yaml --stack-name "$stack" \
      --capabilities CAPABILITY_IAM --parameter-overrides "Phase=$phase" \
      --no-fail-on-empty-changeset --tags Project=ecs-gateway-shared-alb-lab
    ;;
  status)
    run ecs describe-gateway --gateway "$stack" \
      --query '{Gateway:gateway.status,Access:gateway.accessType,ALBs:gateway.configuration.hostSharedAlb.currentAlbCount}' --output table
    run ecs list-gateway-cluster-associations --gateway "$stack" \
      --query 'gatewayClusterAssociations[].status' --output json
    run ecs describe-gateway-resources --gateway "$stack" \
      --query 'gatewayResources.resources.hostSharedAlb[].{ALB:loadBalancerArn,Routes:gatewayRouteArns}' --output json
    run ecs list-gateway-routes --gateway "$stack" \
      --query 'gatewayRoutes[].{Route:gatewayRouteArn,Service:serviceArn,Status:status}' --output json
    ;;
  url|probe)
    service="${2:-}"
    case "$service" in catalog|orders) ;; *) echo 'Specify catalog or orders.' >&2; exit 2 ;; esac
    route="$(run ecs list-gateway-routes --cluster "$stack" --service "$service" \
      --gateway "$stack" --status ACTIVE --query 'gatewayRoutes[0].gatewayRouteArn' --output text)"
    if [[ "$route" != arn:* ]]; then
      echo "No ACTIVE gateway route for $service" >&2
      exit 1
    fi
    url="$(run ecs describe-gateway-route --gateway-route-arn "$route" \
      --query 'gatewayRoute.serviceUrl' --output text)"
    if [[ "$url" != https://* ]]; then
      echo "Missing HTTPS service URL for $service" >&2
      exit 1
    fi
    if [[ "$1" == url ]]; then
      printf '%s\n' "$url"
    else
      curl --fail --silent --show-error --max-time 15 \
        --write-out '\nHTTP %{http_code}\n' "$url"
    fi
    ;;
  delete)
    run cloudformation delete-stack --stack-name "$stack"
    run cloudformation wait stack-delete-complete --stack-name "$stack"
    echo "Stack deleted in $region: $stack"
    ;;
  *)
    echo 'Usage: ./lab.sh {apply PHASE|status|url SERVICE|probe SERVICE|delete}' >&2
    exit 2
    ;;
esac
