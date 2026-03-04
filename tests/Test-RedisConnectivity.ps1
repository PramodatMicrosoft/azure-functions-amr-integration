# ─────────────────────────────────────────────────────────────────
# Test-RedisConnectivity.ps1
# Tests Redis connectivity and operations directly.
# Validates that Pub/Sub, List, and Stream operations work
# against the configured Redis instance.
#
# Prerequisites:
#   - redis-cli installed, OR
#   - Docker with Redis image
#
# Usage:
#   .\tests\Test-RedisConnectivity.ps1
#   .\tests\Test-RedisConnectivity.ps1 -RedisHost "your-amr.redis.cache.windows.net" -RedisPort 10000 -RedisPassword "your-key"
# ─────────────────────────────────────────────────────────────────

param(
    [string]$RedisHost = "localhost",
    [int]$RedisPort = 6379,
    [string]$RedisPassword = "",
    [switch]$UseSsl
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
Write-Host " Redis Connectivity & Operations Tests" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Redis Host: $RedisHost"
Write-Host "Redis Port: $RedisPort"
Write-Host "SSL:        $UseSsl"
Write-Host ""

# Build redis-cli command arguments
$cliArgs = @("-h", $RedisHost, "-p", $RedisPort)
if ($RedisPassword) { $cliArgs += @("-a", $RedisPassword) }
if ($UseSsl) { $cliArgs += "--tls" }

# Check if redis-cli is available
$redisCli = Get-Command redis-cli -ErrorAction SilentlyContinue
if (-not $redisCli) {
    Write-Host "redis-cli not found. Attempting to use Docker..." -ForegroundColor Yellow
    $docker = Get-Command docker -ErrorAction SilentlyContinue
    if (-not $docker) {
        Write-Host "Neither redis-cli nor docker found." -ForegroundColor Red
        Write-Host "Install Redis CLI or Docker to run these tests." -ForegroundColor Red
        Write-Host ""
        Write-Host "Options:" -ForegroundColor Yellow
        Write-Host "  1. winget install Redis.Redis" -ForegroundColor Yellow
        Write-Host "  2. docker run --rm redis redis-cli ..." -ForegroundColor Yellow
        exit 1
    }
    # Use docker redis-cli as fallback
    function Invoke-RedisCli {
        param([string[]]$Arguments)
        $allArgs = @("run", "--rm", "--network", "host", "redis", "redis-cli") + $cliArgs + $Arguments
        docker @allArgs 2>&1
    }
} else {
    function Invoke-RedisCli {
        param([string[]]$Arguments)
        $allArgs = $script:cliArgs + $Arguments
        redis-cli @allArgs 2>&1
    }
}

# ─── Test 1: PING ─────────────────────────────────────────────────
Write-Host "--- Test Suite: Connectivity ---" -ForegroundColor Yellow

$result = Invoke-RedisCli @("PING")
Write-TestResult "Redis PING responds with PONG" ($result -eq "PONG") "Got: $result"

# ─── Test 2: SET/GET ──────────────────────────────────────────────
Write-Host ""
Write-Host "--- Test Suite: Basic Operations ---" -ForegroundColor Yellow

$testKey = "test:amr-integration:$(Get-Random)"
$testValue = "hello-amr-$(Get-Date -Format 'yyyyMMddHHmmss')"

$result = Invoke-RedisCli @("SET", $testKey, $testValue)
Write-TestResult "SET key succeeds" ($result -eq "OK") "Got: $result"

$result = Invoke-RedisCli @("GET", $testKey)
Write-TestResult "GET key returns correct value" ($result -eq $testValue) "Expected: $testValue, Got: $result"

# Clean up
Invoke-RedisCli @("DEL", $testKey) | Out-Null

# ─── Test 3: List Operations (Queue Pattern) ─────────────────────
Write-Host ""
Write-Host "--- Test Suite: List/Queue Operations ---" -ForegroundColor Yellow

$listKey = "test:inventory-queue:$(Get-Random)"

$result = Invoke-RedisCli @("LPUSH", $listKey, '{"AlertId":"ALT-TEST-001","Severity":"Warning"}')
Write-TestResult "LPUSH to list succeeds" ($result -eq "1") "Got: $result"

$result = Invoke-RedisCli @("LPUSH", $listKey, '{"AlertId":"ALT-TEST-002","Severity":"Critical"}')
Write-TestResult "LPUSH second item succeeds" ($result -eq "2") "Got: $result"

$result = Invoke-RedisCli @("LLEN", $listKey)
Write-TestResult "List length is 2" ($result -eq "2") "Got: $result"

$result = Invoke-RedisCli @("RPOP", $listKey)
Write-TestResult "RPOP returns first pushed item (FIFO)" ($result -like '*ALT-TEST-001*') "Got: $result"

# Clean up
Invoke-RedisCli @("DEL", $listKey) | Out-Null

# ─── Test 4: Stream Operations ────────────────────────────────────
Write-Host ""
Write-Host "--- Test Suite: Stream Operations ---" -ForegroundColor Yellow

$streamKey = "test:notification-stream:$(Get-Random)"

$result = Invoke-RedisCli @("XADD", $streamKey, "*", "eventId", "EVT-TEST-001", "eventType", "OrderConfirmed", "message", "Test notification")
$streamIdValid = $result -match "^\d+-\d+$"
Write-TestResult "XADD to stream succeeds" $streamIdValid "Stream ID: $result"

$result = Invoke-RedisCli @("XADD", $streamKey, "*", "eventId", "EVT-TEST-002", "eventType", "PaymentReceived", "message", "Another test")
$streamIdValid = $result -match "^\d+-\d+$"
Write-TestResult "XADD second entry succeeds" $streamIdValid "Stream ID: $result"

$result = Invoke-RedisCli @("XLEN", $streamKey)
Write-TestResult "Stream length is 2" ($result -eq "2") "Got: $result"

# Clean up
Invoke-RedisCli @("DEL", $streamKey) | Out-Null

# ─── Test 5: Pub/Sub (can only test PUBLISH returns subscriber count) ─
Write-Host ""
Write-Host "--- Test Suite: Pub/Sub ---" -ForegroundColor Yellow

$result = Invoke-RedisCli @("PUBLISH", "test:orders:channel", '{"OrderId":"ORD-TEST-001"}')
# Result is the number of subscribers that received the message (0 if no subscribers)
$isInteger = $result -match "^\d+$"
Write-TestResult "PUBLISH returns subscriber count" $isInteger "Subscribers: $result"

# ─── Test 6: TTL/Expiry ──────────────────────────────────────────
Write-Host ""
Write-Host "--- Test Suite: Key Expiry ---" -ForegroundColor Yellow

$ttlKey = "test:session:$(Get-Random)"
$result = Invoke-RedisCli @("SET", $ttlKey, "session-data", "EX", "300")
Write-TestResult "SET with TTL succeeds" ($result -eq "OK") "Got: $result"

$result = Invoke-RedisCli @("TTL", $ttlKey)
$ttlValid = [int]$result -gt 0 -and [int]$result -le 300
Write-TestResult "TTL returns valid expiry" $ttlValid "TTL: ${result}s"

# Clean up
Invoke-RedisCli @("DEL", $ttlKey) | Out-Null

Write-Host ""

# ─── Summary ──────────────────────────────────────────────────────
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Test Results: $passed/$total passed, $failed failed" -ForegroundColor $(if ($failed -eq 0) { "Green" } else { "Red" })
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

if ($failed -gt 0) {
    Write-Host "Some tests failed. Check Redis connectivity." -ForegroundColor Yellow
    exit 1
}

exit 0
