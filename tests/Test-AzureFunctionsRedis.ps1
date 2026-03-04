# ─────────────────────────────────────────────────────────────────
# Test-AzureFunctionsRedis.ps1
# End-to-end test script for Azure Functions + Azure Managed Redis
# 
# Prerequisites:
#   1. Azure Functions running locally (func start) on port 7071
#   2. Redis running locally (localhost:6379) or configure $RedisConnection
#
# Usage:
#   .\tests\Test-AzureFunctionsRedis.ps1
#   .\tests\Test-AzureFunctionsRedis.ps1 -FunctionsBaseUrl "http://localhost:7071" -RedisConnection "localhost:6379"
# ─────────────────────────────────────────────────────────────────

param(
    [string]$FunctionsBaseUrl = "http://localhost:7071",
    [string]$RedisConnection = "localhost:6379"
)

$ErrorActionPreference = "Continue"
$passed = 0
$failed = 0
$total = 0

function Write-TestResult {
    param([string]$TestName, [bool]$Success, [string]$Details = "")
    $script:total++
    if ($Success) {
        $script:passed++
        Write-Host "  [PASS] $TestName" -ForegroundColor Green
    } else {
        $script:failed++
        Write-Host "  [FAIL] $TestName" -ForegroundColor Red
        if ($Details) { Write-Host "         $Details" -ForegroundColor DarkRed }
    }
}

Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Azure Functions + AMR Integration Tests" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Functions URL: $FunctionsBaseUrl"
Write-Host "Redis:         $RedisConnection"
Write-Host ""

# ─── Test 1: Health Check Endpoint ────────────────────────────────
Write-Host "--- Test Suite: HTTP Endpoints ---" -ForegroundColor Yellow

try {
    $response = Invoke-RestMethod -Uri "$FunctionsBaseUrl/api/health" -Method Get -TimeoutSec 10
    $isHealthy = $response.status -eq "Healthy"
    Write-TestResult "Health check returns status" ($null -ne $response.status) "Status: $($response.status)"
    Write-TestResult "Health check Redis connectivity" $isHealthy "Expected 'Healthy', got '$($response.status)'"
    if ($response.redisPing) {
        Write-TestResult "Health check includes Redis ping" $true "Ping: $($response.redisPing)"
    }
} catch {
    Write-TestResult "Health check endpoint reachable" $false $_.Exception.Message
}

Write-Host ""

# ─── Test 2: Publish Order via HTTP ───────────────────────────────
Write-Host "--- Test Suite: Pub/Sub (Orders) ---" -ForegroundColor Yellow

try {
    $response = Invoke-RestMethod -Uri "$FunctionsBaseUrl/api/publish/order" -Method Post -TimeoutSec 10
    Write-TestResult "Publish order returns success message" ($response.message -eq "Order published")
    Write-TestResult "Publish order returns order data" ($null -ne $response.order)
    Write-TestResult "Order has OrderId" ($response.order.OrderId -like "ORD-*") "OrderId: $($response.order.OrderId)"
    Write-TestResult "Order has valid Quantity" ($response.order.Quantity -gt 0) "Quantity: $($response.order.Quantity)"
    Write-TestResult "Order has valid UnitPrice" ($response.order.UnitPrice -gt 0) "UnitPrice: $($response.order.UnitPrice)"
} catch {
    Write-TestResult "Publish order endpoint reachable" $false $_.Exception.Message
}

# Publish multiple orders for throughput test
Write-Host ""
Write-Host "  Sending 5 rapid-fire orders..." -ForegroundColor DarkGray
$orderSuccessCount = 0
for ($i = 0; $i -lt 5; $i++) {
    try {
        $r = Invoke-RestMethod -Uri "$FunctionsBaseUrl/api/publish/order" -Method Post -TimeoutSec 10
        if ($r.message -eq "Order published") { $orderSuccessCount++ }
    } catch {}
}
Write-TestResult "Batch publish orders ($orderSuccessCount/5 succeeded)" ($orderSuccessCount -eq 5)

Write-Host ""

# ─── Test 3: Push Inventory Alert via HTTP ────────────────────────
Write-Host "--- Test Suite: List/Queue (Inventory Alerts) ---" -ForegroundColor Yellow

try {
    $response = Invoke-RestMethod -Uri "$FunctionsBaseUrl/api/publish/inventory-alert" -Method Post -TimeoutSec 10
    Write-TestResult "Push inventory alert returns success" ($response.message -eq "Inventory alert queued")
    Write-TestResult "Alert has AlertId" ($response.alert.AlertId -like "ALT-*") "AlertId: $($response.alert.AlertId)"
    Write-TestResult "Alert has ProductName" ($null -ne $response.alert.ProductName -and $response.alert.ProductName.Length -gt 0)
    Write-TestResult "Alert has valid Severity" ($response.alert.Severity -in @("Critical", "Warning", "Info")) "Severity: $($response.alert.Severity)"
} catch {
    Write-TestResult "Push inventory alert endpoint reachable" $false $_.Exception.Message
}

# Batch inventory alerts
Write-Host ""
Write-Host "  Sending 5 rapid-fire inventory alerts..." -ForegroundColor DarkGray
$alertSuccessCount = 0
for ($i = 0; $i -lt 5; $i++) {
    try {
        $r = Invoke-RestMethod -Uri "$FunctionsBaseUrl/api/publish/inventory-alert" -Method Post -TimeoutSec 10
        if ($r.message -eq "Inventory alert queued") { $alertSuccessCount++ }
    } catch {}
}
Write-TestResult "Batch push alerts ($alertSuccessCount/5 succeeded)" ($alertSuccessCount -eq 5)

Write-Host ""

# ─── Test 4: Add Notification to Stream via HTTP ──────────────────
Write-Host "--- Test Suite: Stream (Notifications) ---" -ForegroundColor Yellow

try {
    $response = Invoke-RestMethod -Uri "$FunctionsBaseUrl/api/publish/notification" -Method Post -TimeoutSec 10
    Write-TestResult "Add notification returns success" ($response.message -eq "Notification added to stream")
    Write-TestResult "Notification has EventId" ($response.notification.EventId -like "EVT-*") "EventId: $($response.notification.EventId)"
    Write-TestResult "Notification has EventType" ($null -ne $response.notification.EventType -and $response.notification.EventType.Length -gt 0)
    Write-TestResult "Notification has valid Priority" ($response.notification.Priority -in @("High", "Normal", "Low")) "Priority: $($response.notification.Priority)"
    Write-TestResult "Notification has Channel" ($response.notification.Channel -in @("email", "sms", "push", "in-app")) "Channel: $($response.notification.Channel)"
} catch {
    Write-TestResult "Add notification endpoint reachable" $false $_.Exception.Message
}

# Batch notifications
Write-Host ""
Write-Host "  Sending 5 rapid-fire notifications..." -ForegroundColor DarkGray
$notifSuccessCount = 0
for ($i = 0; $i -lt 5; $i++) {
    try {
        $r = Invoke-RestMethod -Uri "$FunctionsBaseUrl/api/publish/notification" -Method Post -TimeoutSec 10
        if ($r.message -eq "Notification added to stream") { $notifSuccessCount++ }
    } catch {}
}
Write-TestResult "Batch add notifications ($notifSuccessCount/5 succeeded)" ($notifSuccessCount -eq 5)

Write-Host ""

# ─── Test 5: Invalid Endpoint (Negative Test) ────────────────────
Write-Host "--- Test Suite: Negative Tests ---" -ForegroundColor Yellow

try {
    $response = Invoke-WebRequest -Uri "$FunctionsBaseUrl/api/nonexistent" -Method Get -TimeoutSec 10 -ErrorAction SilentlyContinue
    Write-TestResult "Non-existent endpoint returns 404" ($response.StatusCode -eq 404)
} catch {
    $statusCode = $_.Exception.Response.StatusCode.value__
    Write-TestResult "Non-existent endpoint returns 404" ($statusCode -eq 404) "Got status code: $statusCode"
}

Write-Host ""

# ─── Summary ──────────────────────────────────────────────────────
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Test Results: $passed/$total passed, $failed failed" -ForegroundColor $(if ($failed -eq 0) { "Green" } else { "Red" })
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

if ($failed -gt 0) {
    Write-Host "Some tests failed. Ensure:" -ForegroundColor Yellow
    Write-Host "  1. Azure Functions are running: func start" -ForegroundColor Yellow
    Write-Host "  2. Redis is accessible at: $RedisConnection" -ForegroundColor Yellow
    Write-Host "  3. RedisConnectionString is set in local.settings.json" -ForegroundColor Yellow
    exit 1
}

exit 0
