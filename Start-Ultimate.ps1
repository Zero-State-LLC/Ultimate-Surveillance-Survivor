# Run from an extracted Ultimate Surveillance Survivor seed. Never touches legacy repos.
[CmdletBinding()]
param([switch]$NoCodex, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$env:PYTHONUTF8 = '1'
$repo = 'Zero-State-LLC/Ultimate-Surveillance-Survivor'
function Require-Command([string]$Name) {
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Missing command: $Name. Install it or repair PATH, then rerun."
    }
}
function Invoke-Checked([string]$Program, [string[]]$Arguments) {
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed with exit code $LASTEXITCODE. See output above." }
}
Push-Location $PSScriptRoot
try {
    Require-Command python
    Invoke-Checked python @('scripts/validate_plan.py')
    if ($DryRun) {
        Invoke-Checked python @('scripts/bootstrap.py', '--dry-run')
        return
    }
    Require-Command git
    Require-Command gh
    if (-not $NoCodex) { Require-Command codex }
    & gh auth status --hostname github.com *> $null
    if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI is not authenticated. Run gh auth login on this PC, then rerun.' }
    & git var GIT_AUTHOR_IDENT *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Git author identity is not configured. Configure Git user.name and user.email, then rerun.' }
    Write-Host "Publishing authorized private repository: $repo"
    Invoke-Checked python @('scripts/bootstrap.py', '--publish')
    Invoke-Checked python @('scripts/verify_publication.py')
    if (-not $NoCodex) {
        $prompt = 'Read CODEX-HANDOFF.md, AGENTS.md and docs/agents/runbook.md. Execute the complete goal autonomously in this repository. Start with source and tracker preflight and the ready Wayfinder frontier. Do not stop at planning.'
        Write-Host 'Opening Codex with the repository handoff.'
        Invoke-Checked codex @($prompt)
    } else {
        Write-Host 'Publication verified. Run codex here and use CODEX-HANDOFF.md.'
    }
} finally {
    Pop-Location
}
