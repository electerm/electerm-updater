param([string]$Kind, [string]$Payload, [string]$Target, [int]$AppProcess)
$ErrorActionPreference = 'Stop'
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ready = Join-Path $dir 'ready'
$result = Join-Path $dir 'result'
# The desktop shell owns the installer after Electerm closes. Pass paths as
# quoted -File arguments, so PowerShell never interprets them as source code.
$arguments = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File',
  (Join-Path $dir 'install.ps1'), $Kind, $Payload, $Target, [string]$AppProcess)
$quoted = @($arguments | ForEach-Object { '"' + ($_ -replace '(\\+)$', '$1$1') + '"' }) -join ' '
$shell = New-Object -ComObject Shell.Application
$shell.ShellExecute((Join-Path $PSHOME 'powershell.exe'), $quoted, $dir, 'open', 0)

# Keep a waitable process for CLI callers. The helper may have already
# finished by the time ShellExecute returns.
$deadline = [DateTime]::UtcNow.AddSeconds(60)
while (!(Test-Path -LiteralPath $result)) {
  if (Test-Path -LiteralPath $ready) {
    # Windows releases this exclusive handle even if the helper crashes.
    try {
      $probe = [IO.File]::Open($ready, 'Open', 'Read', 'ReadWrite')
      $probe.Dispose()
      if (!(Test-Path -LiteralPath $result)) { throw 'Electerm installer exited without a result' }
    } catch [IO.IOException] { }
  } elseif ([DateTime]::UtcNow -gt $deadline) {
    throw 'Timed out starting the Electerm installer'
  }
  Start-Sleep -Milliseconds 100
}
exit ([int][IO.File]::ReadAllText($result))
