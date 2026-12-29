$r = "ap-south-1"

function Mask([string]$s) {
  $s = [regex]::Replace($s, '\b\d{12}\b', '************')
  $s = [regex]::Replace($s, '\b(vpc|subnet|nat|vpce|sg)-[0-9a-f]{8,17}\b',
    { param($m) $m.Groups[1].Value + '-' + ('*' * ($m.Length - $m.Groups[1].Length - 1)) })
  $s = [regex]::Replace($s, '\b[a-z0-9]{10,}(?=\.(cloudfront\.net|[a-z0-9-]+\.rds\.amazonaws\.com))',
    { param($m) '*' * $m.Length })
  [regex]::Replace($s, '\bE[A-Z0-9]{11,14}\b', { param($m) '*' * $m.Length })
}

function Show($title, [scriptblock]$cmd) {
  Write-Host "`n=== $title ===" -ForegroundColor Cyan
  Write-Host (Mask ((& $cmd | Out-String).TrimEnd()))
}

$vpc = aws ec2 describe-vpcs --region $r --filters Name=tag:Name,Values=routenet-prod-vpc --query "Vpcs[0].VpcId" --output text

Show "VPC" { aws ec2 describe-vpcs --region $r --vpc-ids $vpc --query "Vpcs[].{Id:VpcId,CIDR:CidrBlock,State:State}" --output table }
Show "SUBNETS" { aws ec2 describe-subnets --region $r --filters Name=vpc-id,Values=$vpc --query "sort_by(Subnets,&CidrBlock)[].{Name:Tags[?Key=='Name']|[0].Value,CIDR:CidrBlock,AZ:AvailabilityZone}" --output table }
Show "NAT GATEWAYS" { aws ec2 describe-nat-gateways --region $r --filter Name=vpc-id,Values=$vpc --query "NatGateways[].{Name:Tags[?Key=='Name']|[0].Value,State:State}" --output table }
Show "VPC ENDPOINTS" { aws ec2 describe-vpc-endpoints --region $r --filters Name=vpc-id,Values=$vpc --query "VpcEndpoints[].{Service:ServiceName,Type:VpcEndpointType,State:State}" --output table }
Show "SECURITY GROUPS" { aws ec2 describe-security-groups --region $r --filters Name=vpc-id,Values=$vpc --query "SecurityGroups[].{Name:GroupName}" --output table }
Show "RDS" { aws rds describe-db-instances --region $r --db-instance-identifier routenet-prod-db --query "DBInstances[].{Engine:Engine,Version:EngineVersion,Status:DBInstanceStatus,MultiAZ:MultiAZ,Public:PubliclyAccessible,Encrypted:StorageEncrypted}" --output table }
Show "INTERNAL ALB" { aws elbv2 describe-load-balancers --region $r --names routenet-prod-alb --query "LoadBalancers[].{Name:LoadBalancerName,Scheme:Scheme,State:State.Code}" --output table }
$tg = aws elbv2 describe-target-groups --region $r --names routenet-prod-tg --query "TargetGroups[0].TargetGroupArn" --output text
Show "TARGET HEALTH" { aws elbv2 describe-target-health --region $r --target-group-arn $tg --query "TargetHealthDescriptions[].{Port:Target.Port,State:TargetHealth.State}" --output table }
Show "ECS FARGATE" { aws ecs describe-services --region $r --cluster routenet-prod --services routenet-prod-backend --query "services[].{Service:serviceName,Status:status,Desired:desiredCount,Running:runningCount,Rollout:deployments[0].rolloutState}" --output table }
Show "CLOUDFRONT" { aws cloudfront list-distributions --query "DistributionList.Items[?Origins.Items[?contains(DomainName,'routenet')]].{Id:Id,Domain:DomainName,Status:Status}" --output table }
Show "WAF" { aws wafv2 list-web-acls --scope CLOUDFRONT --region us-east-1 --query "WebACLs[].{Name:Name}" --output table }

Show "CLOUDWATCH ALARMS" { aws cloudwatch describe-alarms --region $r --alarm-name-prefix routenet-prod- --query "MetricAlarms[].{Alarm:AlarmName,State:StateValue}" --output table }

$topic = aws sns list-topics --region $r --query "Topics[?ends_with(TopicArn,'routenet-prod-alerts')].TopicArn" --output text
Show "SNS EMAIL SUBSCRIPTION" { aws sns list-subscriptions-by-topic --region $r --topic-arn $topic --query "Subscriptions[].{Protocol:Protocol,Confirmed:SubscriptionArn!='PendingConfirmation'}" --output table }

Show "ECS AUTO SCALING" { aws application-autoscaling describe-scalable-targets --region $r --service-namespace ecs --resource-ids service/routenet-prod/routenet-prod-backend --query "ScalableTargets[].{Min:MinCapacity,Max:MaxCapacity}" --output table }
Show "VPC FLOW LOGS" { aws ec2 describe-flow-logs --region $r --filter Name=resource-id,Values=$vpc --query "FlowLogs[].{Status:FlowLogStatus,Traffic:TrafficType,Destination:LogDestinationType}" --output table }
Show "LOG GROUPS" { aws logs describe-log-groups --region $r --query "logGroups[?contains(logGroupName,'routenet')].{Name:logGroupName,RetentionDays:retentionInDays}" --output table }
Show "CLOUDTRAIL" { aws cloudtrail get-trail-status --region $r --name routenet-prod-trail --query "{Logging:IsLogging}" --output table }
Show "EVENTBRIDGE RULES" { aws events list-rules --region $r --name-prefix routenet-prod --query "Rules[].{Rule:Name,State:State}" --output table }

$url = terraform -chdir=infra output -raw app_url
Show "END-TO-END HEALTH CHECK" { curl.exe -s -w "  (HTTP %{http_code})" "$url/api/actuator/health" }