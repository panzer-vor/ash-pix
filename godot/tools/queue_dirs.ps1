$ErrorActionPreference = "Stop"
$auth = (Get-Content "C:\Users\yorkerxu\.cursor\mcp.json" -Raw | ConvertFrom-Json).mcpServers.pixellab.headers.Authorization
$headers = @{
  Authorization = $auth
  Accept = "application/json, text/event-stream"
  "Content-Type" = "application/json"
}
$script:n = 20
function Invoke-Mcp([string]$method, [string]$paramsJson) {
  $script:n++
  $body = "{`"jsonrpc`":`"2.0`",`"id`":$($script:n),`"method`":`"$method`",`"params`":$paramsJson}"
  $resp = Invoke-WebRequest -Uri "https://api.pixellab.ai/mcp" -Method POST -Headers $headers -Body $body -UseBasicParsing -TimeoutSec 180
  return $resp.Content
}
function Wait-Job {
  $raw = Invoke-Mcp "tools/call" '{"name":"wait_for_jobs","arguments":{"timeout_seconds":150,"min_finished":1}}'
  if ($raw -notmatch "finished") { throw "wait failed: $raw" }
  return $raw
}

Write-Output "WAIT current"
Wait-Job | Out-Null

$plan = @(
  @{ name = "walk"; group = "dff74c31-7828-49dd-9628-42400497074d"; template = "walking-8-frames"; dirs = @("west","south-east","south-west","north-east","north-west") },
  @{ name = "fight"; group = "0a23e774-8543-48f4-bac3-98fe400d4eb4"; template = "fight-stance-idle-8-frames"; dirs = @("north","east","west","south-east","south-west","north-east","north-west") }
)
foreach ($item in $plan) {
  foreach ($dir in $item.dirs) {
    $args = '{"name":"animate_character","arguments":{"character_id":"45404e30-f6bb-4c55-9e12-dccf38750b1d","template_animation_id":"' + $item.template + '","animation_group_id":"' + $item.group + '","animation_name":"' + $item.name + '","directions":["' + $dir + '"],"mode":"template"}}'
    Write-Output ("QUEUE " + $item.name + " " + $dir)
    $queued = Invoke-Mcp "tools/call" $args
    if ($queued -match "isError.:true|error:") { throw $queued }
    Write-Output ("WAIT " + $item.name + " " + $dir)
    Wait-Job | Out-Null
    Write-Output ("DONE " + $item.name + " " + $dir)
  }
}
Write-Output "ALL-DONE"
