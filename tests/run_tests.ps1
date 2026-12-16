# Run every test of tigr_http from a clean checkout.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_tests.ps1 [-Daomai PATH] [-Linux] [-Interop] [-Net PATH] [-Compression PATH] [-Deflate PATH]
#
# Interpreter runs (all strict where the module allows it): core, handler, golden (httparse and Go), fuzz,
# the 0.3 goldens (serve = Go http.ServeContent, multipart = Go mime/multipart, params = Go mime.ParseMediaType)
# and the optional modules (gzip, cookies). gzip builds against the tigr_compression and tigr_deflate
# checkouts (-Compression, -Deflate; default ..\tigr_compression and ..\tigr_deflate): it needs their folder
# layouts, newer than the v0.2.0 releases. tigr_cookie, tigr_url, tigr_bytesutil, tigr_base64 and tigr_checksums
# are sibling checkouts too. Native Windows builds of the same programs plus
# the loopback socket pair. -Linux also cross-builds the Linux-safe programs and runs them in WSL (Debian).
# -Interop runs tests/interop/run_interop.ps1: the tigr_http server and client against the Go net/http client
# and server as oracle, with 100 MB transfers (needs go; -Linux adds the WSL run).
param(
    [string]$Daomai = "",
    [switch]$Linux,
    [switch]$Interop,
    [string]$Net = "",
    [string]$Compression = "",
    [string]$Deflate = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
if ($Daomai -eq "") {
    $cmd = Get-Command daomai -ErrorAction SilentlyContinue
    if ($cmd) { $Daomai = $cmd.Source } else { throw "daomai not found: pass -Daomai PATH" }
}
$work = Join-Path ([IO.Path]::GetTempPath()) ("tigr_http-tests-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $work | Out-Null
$failed = 0
if ($Compression -eq "") { $Compression = Join-Path (Split-Path -Parent $root) "tigr_compression" }
if (-not (Test-Path (Join-Path $Compression "compression\compression_stream.tg"))) { throw "tigr_compression checkout not found at $Compression : pass -Compression PATH" }
if ($Deflate -eq "") { $Deflate = Join-Path (Split-Path -Parent $root) "tigr_deflate" }
if (-not (Test-Path (Join-Path $Deflate "deflate\deflate_encoder.tg"))) { throw "tigr_deflate checkout not found at $Deflate : pass -Deflate PATH" }

function Run-Step([string]$name, [scriptblock]$body) {
    $global:LASTEXITCODE = 0
    $out = & $body 2>&1 | Out-String
    $code = $LASTEXITCODE
    $last = ($out.Trim() -split "`n" | Select-Object -Last 1).Trim()
    if ($code -ne 0 -and $name -notlike "legacy router*") {
        Write-Host "FAIL  $name (exit $code)"; Write-Host $out; $script:failed++
    } elseif ($name -like "legacy router*" -and $code -ne 42) {
        Write-Host "FAIL  $name (exit $code, expected 42)"; Write-Host $out; $script:failed++
    } else {
        Write-Host "ok    $name  $last"
    }
}

# optional dependencies (gzip, cookies): sibling checkouts
$parent = Split-Path -Parent $root
$opt = @("--path", $Compression, "--path", $Deflate)
foreach ($m in "bytesutil", "base64", "checksums", "cookie", "url") {
    $dir = Join-Path $parent "tigr_$m"
    if (-not (Test-Path $dir)) { throw "tigr_$m checkout not found at $dir" }
    $opt += @("--path", $dir)
}
# interpreter
foreach ($t in "core_test", "handler_test", "golden_test", "fuzz_test", "golden_serve", "golden_multipart", "golden_params") {
    Run-Step "run $t" { & $Daomai run --path . "tests/$t.tg" }
}
foreach ($t in "wire_probe", "json_probe") {
    Run-Step "run $t" { & $Daomai run --path . "tests/$t.tg" }
}
Run-Step "legacy router_probe (exit 42 is success)" { & $Daomai run --path . "tests/router_probe.tg" }
Run-Step "run test_optional (gzip, cookies, negotiation)" { & $Daomai run --path . @opt "tests/test_optional.tg" }
# ownership check (daomai --strict) of the modules that must pass it
foreach ($t in "core_test", "golden_serve", "golden_multipart", "golden_params", "router_probe", "transport_probe") {
    Run-Step "strict $t" { & $Daomai build --strict --path . "tests/$t.tg" -o "$work\strict_$t.exe" }
}
# tigr_deflate and tigr_compression do not pass --strict themselves (compiler gap 1): only findings in this module count
Run-Step "strict test_optional (findings in tigr_http/ and tests/ only)" {
    $o = & $Daomai build --strict --path . @opt "tests/test_optional.tg" -o "$work\strict_opt.exe" 2>&1 | Out-String
    $mine = ($o -split "`n" | Where-Object { $_ -match "tigr_http[/\\]|^tests[/\\]|: module .* not found" })
    if ($mine) { Write-Host ($mine -join "`n"); $global:LASTEXITCODE = 1 } else { Write-Host "no findings in tigr_http/"; $global:LASTEXITCODE = 0 }
}

# native Windows
foreach ($t in "core_test", "handler_test", "golden_test", "fuzz_test") {
    Run-Step "native $t" { & $Daomai build "tests/$t.tg" --path . --release -o "$work\$t.exe"; & "$work\$t.exe" }
}
foreach ($t in "head_lifetime", "conn_lifetime", "borrowed_del") {
    Run-Step "native $t" {
        $exe = Join-Path $work "$t.exe"
        & $Daomai build "tests/$t.tg" --path . --debug --no-cache --mem-stats --mem-debug -o $exe
        if ($LASTEXITCODE -ne 0) { return }
        $previousErrorAction = $ErrorActionPreference
        try {
            # `--mem-stats` writes its report to stderr by design. PowerShell 7
            # turns native stderr records into terminating errors while the
            # suite's outer policy is Stop, even when the executable succeeds.
            $ErrorActionPreference = 'Continue'
            $result = & $exe 2>&1 | Out-String
        } finally {
            $ErrorActionPreference = $previousErrorAction
        }
        Write-Host $result.Trim()
        if ($LASTEXITCODE -eq 0 -and $result -notmatch 'mem: alloc=\d+ free=\d+ live=0 peak=') {
            $global:LASTEXITCODE = 1
        }
    }
}
foreach ($t in "transport_probe", "client_probe") {
    Run-Step "native $t" { & $Daomai build "tests/$t.tg" --path . --release -o "$work\$t.exe"; & "$work\$t.exe" }
}
foreach ($n in "net_server", "net_server_pull", "net_client") {
    & $Daomai build "tests/$n.tg" --path . --release -o "$work\$n.exe" | Out-Null
}
foreach ($srv in "net_server", "net_server_pull") {
    $port = 18200 + (Get-Random -Maximum 700)
    $p = Start-Process -FilePath "$work\$srv.exe" -ArgumentList "$port", "3" -PassThru -NoNewWindow -RedirectStandardOutput "$work\$srv.txt"
    Start-Sleep -Milliseconds 800
    Run-Step "native loopback $srv" { & "$work\net_client.exe" "$port" }
    if (-not $p.WaitForExit(15000)) { $p.Kill(); Write-Host "FAIL  $srv did not finish"; $failed++ }
}

# Linux via WSL
if ($Linux) {
    $wsl = Get-Command wsl.exe -ErrorAction SilentlyContinue
    if (-not $wsl) { Write-Host "skip  Linux (wsl.exe not found)" } else {
        $lin = Join-Path $work "linux"
        New-Item -ItemType Directory -Force $lin | Out-Null
        foreach ($t in "core_test", "golden_test", "fuzz_test", "golden_serve", "golden_multipart", "golden_params", "net_server_pull", "net_client") {
            & $Daomai build "tests/$t.tg" --path . --release --target linux-x64 -o "$lin\$t" | Out-Null
        }
        $drive = $lin.Substring(0, 1).ToLower()
        $wlin = "/mnt/$drive" + ($lin.Substring(2) -replace "\\", "/")
        $wroot = "/mnt/" + $root.Substring(0, 1).ToLower() + ($root.Substring(2) -replace "\\", "/")
        foreach ($t in "core_test", "golden_test", "fuzz_test", "golden_serve", "golden_multipart", "golden_params") {
            $c = "chmod +x $wlin/*; cd $wroot && $wlin/$t"
            Run-Step "linux $t" { wsl.exe -- bash -c $c }
        }
        $c2 = "cd $wroot; $wlin/net_server_pull 18899 3 > /tmp/tigr_http_srv.txt 2>&1 & sleep 1; $wlin/net_client 18899; r=`$?; wait; exit `$r"
        Run-Step "linux loopback" { wsl.exe -- bash -c $c2 }
    }
}

if ($Interop) {
    $args2 = @("-Daomai", $Daomai)
    if ($Net -ne "") { $args2 += @("-Net", $Net) }
    if ($Linux) { $args2 += "-Linux" }
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tests\interop\run_interop.ps1" @args2
    if ($LASTEXITCODE -ne 0) { Write-Host "FAIL  interop"; $failed++ }
}

Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
if ($failed -gt 0) { Write-Host "$failed step(s) failed"; exit 1 }
Write-Host "all steps passed"
