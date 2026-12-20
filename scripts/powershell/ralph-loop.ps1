<#
.SYNOPSIS
    Ralph loop orchestrator for autonomous implementation.

.DESCRIPTION
    Executes an AI agent CLI in a controlled loop, processing tasks from tasks.md.
    Each iteration spawns a fresh agent context with the speckit.ralph profile.
    
    The loop terminates when:
    - Agent outputs <promise>COMPLETE</promise>
    - Max iterations reached
    - All tasks in tasks.md are complete
    - 3 consecutive failures or iterations without validated progress
    - User interrupts with Ctrl+C

    Configuration precedence (highest to lowest):
    1. Script parameters (always win when explicitly provided)
    2. Environment variables (SPECKIT_RALPH_MODEL, SPECKIT_RALPH_MAX_ITERATIONS, SPECKIT_RALPH_AGENT_CLI)
    3. Local config (.specify/extensions/ralph/ralph-config.local.yml)
    4. Project config (.specify/extensions/ralph/ralph-config.yml)
    5. Extension defaults (hardcoded parameter defaults)

.PARAMETER FeatureName
    Name of the feature being implemented (e.g., "001-ralph-loop-implement")

.PARAMETER TasksPath
    Path to tasks.md file

.PARAMETER SpecDir
    Path to the spec directory containing plan.md, spec.md, etc.

.PARAMETER MaxIterations
    Maximum number of iterations before stopping (default: 10)

.PARAMETER Model
    AI model to use (default: claude-sonnet-4.6)

.PARAMETER AgentCli
    Path or name of the agent CLI binary (default: copilot)

.PARAMETER DetailedOutput
    Show detailed iteration output

.EXAMPLE
    .\ralph-loop.ps1 -FeatureName "001-feature" -TasksPath "specs/001-feature/tasks.md" -SpecDir "specs/001-feature" -MaxIterations 10 -Model "claude-sonnet-4.6"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$FeatureName,
    
    [Parameter(Mandatory = $true)]
    [string]$TasksPath,
    
    [Parameter(Mandatory = $true)]
    [string]$SpecDir,
    
    [Parameter(Mandatory = $false)]
    [int]$MaxIterations = 10,
    
    [Parameter(Mandatory = $false)]
    [string]$Model = "claude-sonnet-4.6",
    
    [Parameter(Mandatory = $false)]
    [string]$AgentCli = "copilot",
    
    [Parameter(Mandatory = $false)]
    [string]$WorkingDirectory = "",
    
    [switch]$DetailedOutput
)

# Resolve working directory - if not provided, use the directory containing tasks.md
if (-not $WorkingDirectory) {
    # Infer from TasksPath - go up to find the repo root (directory with .git or .specify)
    $taskDir = Split-Path -Parent ([System.IO.Path]::GetFullPath($TasksPath))
    $searchDir = $taskDir
    while ($searchDir -and -not (Test-Path (Join-Path $searchDir ".git")) -and -not (Test-Path (Join-Path $searchDir ".specify"))) {
        $parent = Split-Path -Parent $searchDir
        if ($parent -eq $searchDir) { break }
        $searchDir = $parent
    }
    if ($searchDir -and ((Test-Path (Join-Path $searchDir ".git")) -or (Test-Path (Join-Path $searchDir ".specify")))) {
        $WorkingDirectory = $searchDir
    } else {
        $WorkingDirectory = (Get-Location).Path
    }
}

# Resolve paths
$RepoRoot = $WorkingDirectory
$TasksPath = [System.IO.Path]::GetFullPath($TasksPath)
$SpecDir = [System.IO.Path]::GetFullPath($SpecDir)
$ProgressPath = Join-Path $SpecDir "progress.md"
$MemoryPath = Join-Path $SpecDir "ralph-memory.md"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ExtensionRoot = Resolve-Path (Join-Path $ScriptDir "..\..") | Select-Object -ExpandProperty Path
$IterateCommandPath = Join-Path $ExtensionRoot "commands\iterate.md"
$MemoryTemplatePath = Join-Path $ExtensionRoot "templates\ralph-memory.md"

function ConvertFrom-RalphConfigValue {
    param([string]$Value)

    $output = ""
    $inSingle = $false
    $inDouble = $false

    foreach ($char in $Value.ToCharArray()) {
        if ($char -eq '"' -and -not $inSingle) {
            $inDouble = -not $inDouble
        } elseif ($char -eq "'" -and -not $inDouble) {
            $inSingle = -not $inSingle
        } elseif ($char -eq "#" -and -not $inSingle -and -not $inDouble) {
            if ($output.Length -eq 0 -or [char]::IsWhiteSpace($output[$output.Length - 1])) {
                break
            }
        }
        $output += $char
    }

    $output = $output.Trim()
    if ($output.Length -ge 2) {
        $first = $output[0]
        $last = $output[$output.Length - 1]
        if (($first -eq $last) -and ($first -eq '"' -or $first -eq "'")) {
            $output = $output.Substring(1, $output.Length - 2)
        }
    }
    return $output
}

# Load config from extension config file
function Read-RalphConfig {
    param([string]$RepoRoot)
    
    $config = @{}
    $configPaths = @(
        (Join-Path $RepoRoot ".specify/extensions/ralph/ralph-config.yml"),
        (Join-Path $RepoRoot ".specify/extensions/ralph/ralph-config.local.yml")
    )
    
    foreach ($configPath in $configPaths) {
        if (Test-Path $configPath) {
            $inCommitBlock = $false
            Get-Content $configPath | ForEach-Object {
                $rawLine = $_ -replace '\s+$', ''
                if (-not $rawLine -or $rawLine.TrimStart().StartsWith('#')) { return }
                if ($rawLine -match '^[ \t]') {
                    # Indented line — process only when inside the commit: block
                    if ($inCommitBlock) {
                        $trimmed = $rawLine.Trim()
                        if ($trimmed -match '^(\w+)\s*:\s*(.*)$') {
                            $config["commit.$($Matches[1])"] = ConvertFrom-RalphConfigValue $Matches[2]
                        }
                    }
                } else {
                    # Top-level key — exit any active nested block
                    $inCommitBlock = $false
                    $line = $rawLine.Trim()
                    if ($line -match '^commit\.\w+\s*:') {
                        # Flattened commit-policy key — mark as invalid
                        $config['_commit_flattened'] = 'true'
                    } elseif ($line -match '^(style|scope|issue)\s*:') {
                        # Bare commit-policy key outside the commit block — mark as invalid
                        $config['_commit_flattened'] = 'true'
                    } elseif ($line -match '^commit\s*:\s*(.*)$') {
                        if (-not (ConvertFrom-RalphConfigValue $Matches[1])) { $inCommitBlock = $true }
                    } elseif ($line -match '^(\w+)\s*:\s*(.*)$') {
                        $config[$Matches[1]] = ConvertFrom-RalphConfigValue $Matches[2]
                    }
                }
            }
        }
    }
    
    return $config
}

function Resolve-RalphCommitPolicy {
    param([hashtable]$Config)

    $rawStyle = if ($Config.ContainsKey('commit.style')) { $Config['commit.style'] } else { '' }
    $rawScope = if ($Config.ContainsKey('commit.scope')) { $Config['commit.scope'] } else { '' }
    $rawIssue = if ($Config.ContainsKey('commit.issue')) { $Config['commit.issue'] } else { '' }

    if ($Config.ContainsKey('_commit_flattened') -and $Config['_commit_flattened'] -eq 'true') {
        Write-Error "commit-policy-invalid: commit policy keys must be nested under a commit: block, not as top-level keys"
        return $null
    }

    $resolvedStyle = if ($rawStyle -eq '') {
        'legacy'
    } elseif ($rawStyle -eq 'legacy' -or $rawStyle -eq 'conventional') {
        $rawStyle
    } else {
        Write-Error "commit-policy-invalid: unsupported commit.style value: $rawStyle"
        return $null
    }

    return @{
        Style = $resolvedStyle
        Scope = if ($rawScope) { $rawScope } else { 'ralph' }
        Issue = $rawIssue
        Configured = ($rawStyle -ne '' -or $rawScope -ne '' -or $rawIssue -ne '')
    }
}

function Get-RalphInferredIssueNumber {
    param([string]$Branch)

    if ($Branch -match '^([0-9]+)[-_]') {
        return [int]$Matches[1]
    }
    return $null
}

function Build-RalphCommitSubject {
    param(
        [string]$FeatureName,
        [string]$WorkUnitTitle,
        [string]$Branch,
        [hashtable]$Policy,
        [string]$CommitSummary = ''
    )

    $issueSuffix = ''
    if ($Policy.Issue -eq 'auto') {
        $issueNum = Get-RalphInferredIssueNumber -Branch $Branch
        if ($null -ne $issueNum) {
            $issueSuffix = " #$issueNum"
        }
    }

    if ($Policy.Style -eq 'conventional') {
        $scope = if ($Policy.Scope) { $Policy.Scope } else { 'ralph' }
        $payload = if ($CommitSummary) { $CommitSummary } else { $WorkUnitTitle }
        return "feat($scope): $payload$issueSuffix"
    } else {
        return "feat($FeatureName): $WorkUnitTitle$issueSuffix"
    }
}

function Test-RalphCommitSubject {
    param(
        [string]$Subject,
        [string]$FeatureName,
        [string]$Branch,
        [hashtable]$Policy,
        [string]$CommitId = "unknown"
    )

    $defects = New-Object System.Collections.Generic.List[string]
    if ($null -eq $Policy -or -not $FeatureName -or -not $Policy.Configured) {
        return [pscustomobject]@{
            IsValid = $true
            Defects = @()
        }
    }

    $style = if ($Policy.Style) { $Policy.Style } else { 'legacy' }
    $scope = if ($Policy.Scope) { $Policy.Scope } else { 'ralph' }
    $expectedPrefix = if ($style -eq 'conventional') {
        "feat($scope): "
    } else {
        "feat($FeatureName): "
    }

    if (-not $Subject.StartsWith($expectedPrefix, [System.StringComparison]::Ordinal)) {
        $defects.Add("commit-subject-invalid: commit $CommitId subject must start with `"$expectedPrefix`"")
    }

    $issueSuffix = ''
    if ($Policy.Issue -eq 'auto') {
        $issueNum = Get-RalphInferredIssueNumber -Branch $Branch
        if ($null -ne $issueNum) {
            $issueSuffix = " #$issueNum"
            if (-not $Subject.EndsWith($issueSuffix, [System.StringComparison]::Ordinal)) {
                $defects.Add("commit-subject-invalid: commit $CommitId subject must end with `"$issueSuffix`"")
            }
        } elseif ($Subject -match '\s#\d+$') {
            $defects.Add("commit-subject-invalid: commit $CommitId subject must not include an issue suffix when none can be inferred")
        }
    }

    if ($style -eq 'conventional' -and $Subject.StartsWith($expectedPrefix, [System.StringComparison]::Ordinal)) {
        $payload = $Subject.Substring($expectedPrefix.Length)
        if ($issueSuffix -and $payload.EndsWith($issueSuffix, [System.StringComparison]::Ordinal)) {
            $payload = $payload.Substring(0, $payload.Length - $issueSuffix.Length)
        }
        if ($payload -match '(^|\s)(US-?\d+|Phase\s+\d+|T\d{3,})(?=$|\s|\p{P})') {
            $defects.Add("commit-subject-invalid: commit $CommitId conventional payload must not contain planning labels")
        }
    }

    return [pscustomobject]@{
        IsValid = ($defects.Count -eq 0)
        Defects = @($defects.ToArray())
    }
}

function Test-RecoverableCommitSubjectPostcondition {
    param([string[]]$Defects)

    $meaningfulDefects = @($Defects | Where-Object { $_ })
    if ($meaningfulDefects.Count -eq 0) {
        return $false
    }
    return (@($meaningfulDefects | Where-Object { $_ -notlike 'commit-subject-invalid:*' }).Count -eq 0)
}

# Apply config defaults (only when script parameter was not explicitly provided)
$config = Read-RalphConfig -RepoRoot $RepoRoot

# Check if parameters were explicitly provided via PSBoundParameters
if (-not $PSBoundParameters.ContainsKey('Model') -and $config.ContainsKey('model')) {
    $Model = $config['model']
}
if (-not $PSBoundParameters.ContainsKey('MaxIterations') -and $config.ContainsKey('max_iterations')) {
    $MaxIterations = [int]$config['max_iterations']
}
if (-not $PSBoundParameters.ContainsKey('AgentCli') -and $config.ContainsKey('agent_cli')) {
    $AgentCli = $config['agent_cli']
}

# Environment variable overrides (higher priority than config, lower than explicit params)
if (-not $PSBoundParameters.ContainsKey('Model') -and $env:SPECKIT_RALPH_MODEL) {
    $Model = $env:SPECKIT_RALPH_MODEL
}
if (-not $PSBoundParameters.ContainsKey('MaxIterations') -and $env:SPECKIT_RALPH_MAX_ITERATIONS) {
    $MaxIterations = [int]$env:SPECKIT_RALPH_MAX_ITERATIONS
}
if (-not $PSBoundParameters.ContainsKey('AgentCli') -and $env:SPECKIT_RALPH_AGENT_CLI) {
    $AgentCli = $env:SPECKIT_RALPH_AGENT_CLI
}

#region Helper Functions

function Set-RalphConsoleControlCMode {
    param([bool]$TreatAsInput)

    try {
        [Console]::TreatControlCAsInput = $TreatAsInput
    }
    catch {
        # Some redirected or non-interactive hosts expose no valid console handle.
    }
}

function Test-RalphUtcTimestamp {
    param([string]$Value)

    if ($Value -notmatch '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$') {
        return $false
    }

    $parsed = [DateTime]::MinValue
    return [DateTime]::TryParseExact(
        $Value,
        "yyyy-MM-ddTHH:mm:ssZ",
        [System.Globalization.CultureInfo]::InvariantCulture,
        [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal,
        [ref]$parsed
    )
}

function Write-RalphHeader {
    param([int]$Iteration, [int]$Max)
    
    $border = "=" * 60
    Write-Host ""
    Write-Host $border -ForegroundColor Cyan
    Write-Host "  Ralph Loop - $FeatureName" -ForegroundColor Cyan
    Write-Host "  Iteration $Iteration of $Max" -ForegroundColor White
    Write-Host $border -ForegroundColor Cyan
    Write-Host ""
}

function Write-IterationStatus {
    param(
        [int]$Iteration,
        [string]$Status,
        [string]$Message
    )
    
    $timestamp = Get-Date -Format "HH:mm:ss"
    $statusIcon = switch ($Status) {
        "running"   { "o" }
        "success"   { "*" }
        "failure"   { "x" }
        "skipped"   { "-" }
        default     { "o" }
    }
    $statusColor = switch ($Status) {
        "running"   { "Cyan" }
        "success"   { "Green" }
        "failure"   { "Red" }
        "skipped"   { "Yellow" }
        default     { "White" }
    }
    
    Write-Host "[$timestamp] " -NoNewline -ForegroundColor DarkGray
    Write-Host $statusIcon -NoNewline -ForegroundColor $statusColor
    Write-Host " Iteration $Iteration" -NoNewline -ForegroundColor White
    if ($Message) {
        Write-Host " - $Message" -ForegroundColor DarkGray
    } else {
        Write-Host ""
    }
}

function Get-IncompleteTasks {
    param([string]$Path)
    
    if (-not (Test-Path $Path)) {
        return @()
    }
    
    $content = Get-Content $Path -Raw
    $taskMatches = [regex]::Matches($content, '- \[ \] [*_]*(T\d+.*?)(?=\r?\n|$)')
    
    return $taskMatches | ForEach-Object { $_.Groups[1].Value }
}

function Get-CompletedTasks {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        return @()
    }

    $content = Get-Content $Path -Raw
    $taskMatches = [regex]::Matches($content, '- \[[xX]\] [*_]*(T\d+.*?)(?=\r?\n|$)')

    return $taskMatches | ForEach-Object { $_.Groups[1].Value }
}

function Get-IncompleteTaskCount {
    param([string]$Path)
    
    return (Get-IncompleteTasks -Path $Path).Count
}

function Get-RalphMemoryTemplateContract {
    param([string]$Path)

    $defects = New-Object System.Collections.Generic.List[string]
    $requiredSections = @(
        "Codebase Patterns",
        "Decisions",
        "Gotchas",
        "Reusable Commands",
        "Do Not Repeat",
        "Current Handoff"
    )
    $raw = ""
    $templateRead = $false

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        $defects.Add("template-unavailable: shared memory template is missing: $Path")
    } else {
        try {
            $bytes = [System.IO.File]::ReadAllBytes($Path)
            if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
                $defects.Add("template-unavailable: shared memory template must be UTF-8 without BOM")
            }

            $strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
            $raw = $strictUtf8.GetString($bytes)
            $templateRead = $true
            if ($raw.Contains("`r")) {
                $defects.Add("template-unavailable: shared memory template must use LF line endings")
            }
        }
        catch {
            $defects.Add("template-unavailable: shared memory template is unreadable: $($_.Exception.Message)")
        }
    }

    if ($templateRead) {
        $allTitles = [regex]::Matches($raw, '(?m)^# [^#\r\n].*$')
        if ($allTitles.Count -ne 1 -or [regex]::Matches($raw, '(?m)^# Ralph Memory$').Count -ne 1) {
            $defects.Add("template-unavailable: shared memory template must contain exactly one canonical title")
        }

        if ([regex]::Matches($raw, '(?m)^Feature: \{\{FEATURE_NAME\}\}$').Count -ne 1) {
            $defects.Add("template-unavailable: shared memory template must contain exactly one FEATURE_NAME field")
        }
        if ([regex]::Matches($raw, '(?m)^Started: \{\{STARTED_AT\}\}$').Count -ne 1) {
            $defects.Add("template-unavailable: shared memory template must contain exactly one STARTED_AT field")
        }

        $actualSections = @([regex]::Matches($raw, '(?m)^## ([^\r\n]+)$') | ForEach-Object { $_.Groups[1].Value })
        if ($actualSections.Count -ne $requiredSections.Count -or (($actualSections -join "`n") -ne ($requiredSections -join "`n"))) {
            $defects.Add("template-unavailable: shared memory template has an invalid canonical section sequence")
        }

        $tokens = @([regex]::Matches($raw, '\{\{[^{}\r\n]+\}\}') | ForEach-Object { $_.Value })
        if ($tokens.Count -ne 2 -or ($tokens -contains '{{FEATURE_NAME}}') -eq $false -or ($tokens -contains '{{STARTED_AT}}') -eq $false) {
            $defects.Add("template-unavailable: shared memory template contains undeclared or duplicate tokens")
        }
    }

    return [pscustomobject]@{
        IsValid = ($defects.Count -eq 0)
        Defects = @($defects.ToArray())
        Sections = $requiredSections
        Raw = $raw
    }
}

function Get-RalphMemoryFileValidation {
    param(
        [string]$Path,
        [string]$Feature,
        $TemplateContract
    )

    if (-not $TemplateContract.IsValid) {
        return [pscustomobject]@{
            IsValid = $false
            Defects = @($TemplateContract.Defects)
        }
    }

    $defects = New-Object System.Collections.Generic.List[string]
    $raw = ""
    try {
        $raw = [System.IO.File]::ReadAllText($Path)
    }
    catch {
        $defects.Add("title-invalid: memory file is missing or unreadable: $Path")
        return [pscustomobject]@{
            IsValid = $false
            Defects = @($defects.ToArray())
        }
    }

    $allTitles = [regex]::Matches($raw, '(?m)^# [^#\r\n].*\r?$')
    if ($allTitles.Count -ne 1 -or [regex]::Matches($raw, '(?m)^# Ralph Memory\r?$').Count -ne 1) {
        $defects.Add("title-invalid: expected exactly one '# Ralph Memory' title")
    }

    $featureMatches = [regex]::Matches($raw, '(?m)^Feature:([^\r\n]*)')
    if ($featureMatches.Count -ne 1 -or $featureMatches[0].Groups[1].Value.Trim() -ne $Feature) {
        $defects.Add("feature-invalid: expected exactly one non-empty Feature field matching '$Feature'")
    }

    $startedMatches = [regex]::Matches($raw, '(?m)^Started:([^\r\n]*)')
    $startedValid = $false
    if ($startedMatches.Count -eq 1) {
        $startedValue = $startedMatches[0].Groups[1].Value.Trim()
        if ($startedValue) {
            $startedValid = Test-RalphUtcTimestamp -Value $startedValue
        }
    }
    if (-not $startedValid) {
        $defects.Add("started-invalid: expected exactly one UTC Started timestamp")
    }

    $actualSections = @([regex]::Matches($raw, '(?m)^## ([^\r\n]+)\r?$') | ForEach-Object { $_.Groups[1].Value })
    foreach ($section in $TemplateContract.Sections) {
        $count = @($actualSections | Where-Object { $_ -eq $section }).Count
        if ($count -eq 0) {
            $defects.Add("section-missing: ## $section")
        } elseif ($count -gt 1) {
            $defects.Add("section-duplicate: ## $section")
        }
    }
    foreach ($section in $actualSections) {
        if ($TemplateContract.Sections -notcontains $section) {
            $defects.Add("section-unexpected: ## $section")
        }
    }

    $lastPosition = -1
    $sectionsInOrder = $true
    foreach ($section in $TemplateContract.Sections) {
        $position = [Array]::IndexOf([object[]]$actualSections, [object]$section)
        if ($position -ge 0) {
            if ($position -le $lastPosition) {
                $sectionsInOrder = $false
                break
            }
            $lastPosition = $position
        }
    }
    if (-not $sectionsInOrder) {
        $defects.Add("section-order: canonical H2 headings are not in template order")
    }

    if ($raw -match '\{\{[^{}\r\n]+\}\}') {
        $defects.Add("token-unresolved: memory contains an unresolved template token")
    }

    return [pscustomobject]@{
        IsValid = ($defects.Count -eq 0)
        Defects = @($defects.ToArray())
    }
}

function Test-RalphMemoryFile {
    param(
        [string]$Path,
        [string]$Feature,
        [string]$TemplatePath,
        [switch]$RequireCompletedHandoff
    )

    $templateContract = Get-RalphMemoryTemplateContract -Path $TemplatePath
    $validation = Get-RalphMemoryFileValidation -Path $Path -Feature $Feature -TemplateContract $templateContract
    if (-not $RequireCompletedHandoff) {
        return $validation
    }

    $defects = New-Object System.Collections.Generic.List[string]
    foreach ($defect in $validation.Defects) {
        $defects.Add($defect)
    }

    $handoffValid = $false
    try {
        $raw = [System.IO.File]::ReadAllText($Path)
        $handoffMatches = [regex]::Matches($raw, '(?ms)^## Current Handoff\r?\n(.*?)(?=^## |\z)')
        if ($handoffMatches.Count -eq 1) {
            $handoffBody = $handoffMatches[0].Groups[1].Value.Replace("`r`n", "`n").Replace("`r", "`n")
            $handoffLines = @(
                $handoffBody -split "`n" |
                    ForEach-Object { $_.Trim() } |
                    Where-Object { $_ -ne "" }
            )
            $handoffValid = ($handoffLines.Count -eq 1 -and $handoffLines[0] -eq "- Feature complete; no handoff required.")
        }
    }
    catch {
        $handoffValid = $false
    }

    if (-not $handoffValid) {
        $defects.Add("handoff-invalid: Current Handoff must contain only '- Feature complete; no handoff required.'")
    }

    return [pscustomobject]@{
        IsValid = ($defects.Count -eq 0)
        Defects = @($defects.ToArray())
    }
}

function Prepare-RalphMemory {
    param(
        [string]$Path,
        [string]$TemplatePath,
        [string]$Feature
    )

    $templateContract = Get-RalphMemoryTemplateContract -Path $TemplatePath
    if (-not $templateContract.IsValid) {
        foreach ($defect in $templateContract.Defects) {
            Write-Host $defect -ForegroundColor Red
        }
        return $false
    }

    if (-not (Test-Path -LiteralPath $Path)) {
        $parent = Split-Path -Parent $Path
        if ($parent -and -not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }

        $startedAt = [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [System.Globalization.CultureInfo]::InvariantCulture)
        $rendered = $templateContract.Raw.Replace('{{FEATURE_NAME}}', $Feature).Replace('{{STARTED_AT}}', $startedAt)
        $rendered = $rendered.Replace("`r`n", "`n").Replace("`r", "`n")
        $encoding = New-Object System.Text.UTF8Encoding($false)
        $bytes = $encoding.GetBytes($rendered)

        try {
            $stream = New-Object System.IO.FileStream(
                $Path,
                [System.IO.FileMode]::CreateNew,
                [System.IO.FileAccess]::Write,
                [System.IO.FileShare]::None
            )
            try {
                $stream.Write($bytes, 0, $bytes.Length)
            }
            finally {
                $stream.Dispose()
            }
            Write-Host "Created Ralph memory: $Path" -ForegroundColor DarkGray
        }
        catch [System.IO.IOException] {
            if (-not (Test-Path -LiteralPath $Path)) {
                Write-Host "template-unavailable: could not create Ralph memory: $($_.Exception.Message)" -ForegroundColor Red
                return $false
            }
            # A concurrent creator won the create-new race. Validate its file below.
        }
        catch {
            Write-Host "template-unavailable: could not create Ralph memory: $($_.Exception.Message)" -ForegroundColor Red
            return $false
        }
    }

    $validation = Get-RalphMemoryFileValidation -Path $Path -Feature $Feature -TemplateContract $templateContract
    if (-not $validation.IsValid) {
        foreach ($defect in $validation.Defects) {
            Write-Host $defect -ForegroundColor Red
        }
        return $false
    }

    return $true
}

function Get-RalphGitHead {
    param([string]$RepoRoot)

    try {
        $headOutput = & git -C $RepoRoot rev-parse --verify HEAD 2>$null
        if ($LASTEXITCODE -eq 0 -and $headOutput) {
            return ([string]($headOutput | Select-Object -First 1)).Trim()
        }
    }
    catch {
        return ""
    }

    return ""
}

function Test-RalphGitRepository {
    param([string]$RepoRoot)

    try {
        $insideWorkTree = & git -C $RepoRoot rev-parse --is-inside-work-tree 2>$null
        return $LASTEXITCODE -eq 0 -and ([string]($insideWorkTree | Select-Object -First 1)).Trim() -eq "true"
    }
    catch {
        return $false
    }
}

function ConvertTo-RalphGitPath {
    param(
        [string]$RepoRoot,
        [string]$Path
    )

    $rootPath = [System.IO.Path]::GetFullPath($RepoRoot).TrimEnd([char[]]@('\', '/')) + [System.IO.Path]::DirectorySeparatorChar
    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $rootUri = New-Object System.Uri($rootPath)
    $pathUri = New-Object System.Uri($fullPath)
    return [System.Uri]::UnescapeDataString($rootUri.MakeRelativeUri($pathUri).ToString()).Replace('\', '/')
}

function New-RalphIterationSnapshot {
    param(
        [string]$RepoRoot,
        [string]$TasksPath
    )

    $taskBytes = ""
    if (Test-Path -LiteralPath $TasksPath -PathType Leaf) {
        $taskBytes = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($TasksPath))
    }

    $incompleteTaskIds = @(
        Get-IncompleteTasks -Path $TasksPath | ForEach-Object {
            if ($_ -match '^(T\d+)') {
                $Matches[1]
            }
        } | Sort-Object -Unique
    )

    $completedTaskIds = @(
        Get-CompletedTasks -Path $TasksPath | ForEach-Object {
            if ($_ -match '^(T\d+)') {
                $Matches[1]
            }
        } | Sort-Object -Unique
    )

    return [pscustomobject]@{
        Head = Get-RalphGitHead -RepoRoot $RepoRoot
        IsGitRepository = Test-RalphGitRepository -RepoRoot $RepoRoot
        TaskBytes = $taskBytes
        IncompleteTaskIds = $incompleteTaskIds
        CompletedTaskIds = $completedTaskIds
    }
}

function Get-RalphCompletedExistingTaskIds {
    param(
        [string[]]$BeforeIncompleteTaskIds,
        [string[]]$BeforeCompletedTaskIds,
        [string[]]$AfterCompletedTaskIds
    )

    $afterCompleted = @{}
    foreach ($taskId in @($AfterCompletedTaskIds)) {
        if ($taskId) {
            $afterCompleted[$taskId] = $true
        }
    }

    $beforeCompleted = @{}
    foreach ($taskId in @($BeforeCompletedTaskIds)) {
        if ($taskId) {
            $beforeCompleted[$taskId] = $true
        }
    }

    $completedExisting = New-Object System.Collections.Generic.List[string]
    $seen = @{}
    foreach ($taskId in @($BeforeIncompleteTaskIds)) {
        if ($taskId -and $afterCompleted.ContainsKey($taskId) -and -not $beforeCompleted.ContainsKey($taskId) -and -not $seen.ContainsKey($taskId)) {
            $seen[$taskId] = $true
            $completedExisting.Add($taskId)
        }
    }

    return @($completedExisting.ToArray())
}

function Get-RalphAddedUncheckedTaskIds {
    param(
        [string[]]$BeforeIncompleteTaskIds,
        [string[]]$AfterIncompleteTaskIds
    )

    $beforeIncomplete = @{}
    foreach ($taskId in @($BeforeIncompleteTaskIds)) {
        if ($taskId) {
            $beforeIncomplete[$taskId] = $true
        }
    }

    $addedUnchecked = New-Object System.Collections.Generic.List[string]
    $seen = @{}
    foreach ($taskId in @($AfterIncompleteTaskIds)) {
        if ($taskId -and -not $beforeIncomplete.ContainsKey($taskId) -and -not $seen.ContainsKey($taskId)) {
            $seen[$taskId] = $true
            $addedUnchecked.Add($taskId)
        }
    }

    return @($addedUnchecked.ToArray())
}

# Classifies the commit history an iteration produced against the pre-iteration
# snapshot. A "work unit" is any validated result the agent may commit in one
# iteration: a single task, a validated task group, or a completed user story
# (matching commands/iterate.md and Constitution Principle II). Read-only: this
# never repairs, amends, resets, or rewrites history.
function Test-RalphIterationPostconditions {
    param(
        $BeforeSnapshot,
        [string]$RepoRoot,
        [string]$TasksPath,
        [string]$SpecDir,
        [int]$AgentExitCode,
        [hashtable]$CommitPolicy = $null,
        [string]$FeatureName = "",
        [string]$Branch = ""
    )

    $defects = New-Object System.Collections.Generic.List[string]
    $afterSnapshot = New-RalphIterationSnapshot -RepoRoot $RepoRoot -TasksPath $TasksPath

    # Existing non-Git harnesses retain their historical behavior. Completion
    # validation separately requires a working Git repository; this helper only
    # classifies history when an iteration actually runs inside one.
    if (-not $BeforeSnapshot.IsGitRepository -or -not $afterSnapshot.IsGitRepository) {
        $completedTaskIds = @(Get-RalphCompletedExistingTaskIds `
            -BeforeIncompleteTaskIds $BeforeSnapshot.IncompleteTaskIds `
            -BeforeCompletedTaskIds $BeforeSnapshot.CompletedTaskIds `
            -AfterCompletedTaskIds $afterSnapshot.CompletedTaskIds)
        $addedUncheckedTaskIds = @(Get-RalphAddedUncheckedTaskIds `
            -BeforeIncompleteTaskIds $BeforeSnapshot.IncompleteTaskIds `
            -AfterIncompleteTaskIds $afterSnapshot.IncompleteTaskIds)
        return [pscustomobject]@{
            IsValid = $true
            Defects = @()
            BeforeHead = $BeforeSnapshot.Head
            AfterHead = $afterSnapshot.Head
            CompletedTaskIds = @($completedTaskIds)
            AddedUncheckedTaskIds = @($addedUncheckedTaskIds)
        }
    }

    $headAdvanced = $BeforeSnapshot.Head -ne $afterSnapshot.Head
    $taskStateChanged = $BeforeSnapshot.TaskBytes -ne $afterSnapshot.TaskBytes
    $completedTaskIds = @(Get-RalphCompletedExistingTaskIds `
        -BeforeIncompleteTaskIds $BeforeSnapshot.IncompleteTaskIds `
        -BeforeCompletedTaskIds $BeforeSnapshot.CompletedTaskIds `
        -AfterCompletedTaskIds $afterSnapshot.CompletedTaskIds)
    $addedUncheckedTaskIds = @(Get-RalphAddedUncheckedTaskIds `
        -BeforeIncompleteTaskIds $BeforeSnapshot.IncompleteTaskIds `
        -AfterIncompleteTaskIds $afterSnapshot.IncompleteTaskIds)

    if ($AgentExitCode -ne 0) {
        if ($headAdvanced) {
            $defects.Add("failed-iteration-advanced-head: failed or no-work iteration advanced HEAD")
        }
        if ($taskStateChanged) {
            $defects.Add("failed-iteration-task-state: failed or no-work iteration changed tasks.md")
        }
    }

    if (-not $headAdvanced) {
        # Option 1: a validated work unit (task, task group, or story) must be
        # committed in the same iteration that marks it complete. An unchanged
        # HEAD with a completed task means completion was stranded uncommitted,
        # which is rejected.
        if ($AgentExitCode -eq 0 -and $taskStateChanged) {
            if ($completedTaskIds.Count -gt 0) {
                $defects.Add("coordinated-commit-invalid: completed task state was not included in a new work-unit commit")
            } else {
                $defects.Add("failed-iteration-task-state: failed or no-work iteration changed tasks.md")
            }
        }

        return [pscustomobject]@{
            IsValid = ($defects.Count -eq 0)
            Defects = @($defects.ToArray())
            BeforeHead = $BeforeSnapshot.Head
            AfterHead = $afterSnapshot.Head
            CompletedTaskIds = @($completedTaskIds)
            AddedUncheckedTaskIds = @($addedUncheckedTaskIds)
        }
    }

    if ($BeforeSnapshot.Head) {
        & git -C $RepoRoot merge-base --is-ancestor $BeforeSnapshot.Head $afterSnapshot.Head 2>$null
        if ($LASTEXITCODE -ne 0) {
            $defects.Add("coordinated-commit-invalid: new history cannot be inspected from the pre-iteration HEAD")
            return [pscustomobject]@{
                IsValid = $false
                Defects = @($defects.ToArray())
                BeforeHead = $BeforeSnapshot.Head
                AfterHead = $afterSnapshot.Head
                CompletedTaskIds = @($completedTaskIds)
                AddedUncheckedTaskIds = @($addedUncheckedTaskIds)
            }
        }
        $commitRange = "$($BeforeSnapshot.Head)..$($afterSnapshot.Head)"
        $newCommits = @(& git -C $RepoRoot rev-list --reverse $commitRange 2>$null)
    } else {
        $newCommits = @(& git -C $RepoRoot rev-list --reverse $afterSnapshot.Head 2>$null)
    }

    if ($LASTEXITCODE -ne 0 -or $newCommits.Count -eq 0) {
        $defects.Add("coordinated-commit-invalid: unable to inspect commits created by the iteration")
        return [pscustomobject]@{
            IsValid = $false
            Defects = @($defects.ToArray())
            BeforeHead = $BeforeSnapshot.Head
            AfterHead = $afterSnapshot.Head
            CompletedTaskIds = @($completedTaskIds)
            AddedUncheckedTaskIds = @($addedUncheckedTaskIds)
        }
    }

    $stateArtifacts = @(
        ConvertTo-RalphGitPath -RepoRoot $RepoRoot -Path $TasksPath
        ConvertTo-RalphGitPath -RepoRoot $RepoRoot -Path (Join-Path $SpecDir "ralph-memory.md")
        ConvertTo-RalphGitPath -RepoRoot $RepoRoot -Path (Join-Path $SpecDir "progress.md")
    )

    if (-not $Branch) {
        $branchOutput = @(& git -C $RepoRoot branch --show-current 2>$null)
        if ($LASTEXITCODE -eq 0 -and $branchOutput.Count -gt 0) {
            $Branch = ([string]($branchOutput | Select-Object -First 1)).Trim()
        }
    }

    $commitBeforeIncompleteIds = @($BeforeSnapshot.IncompleteTaskIds)
    $commitBeforeCompletedIds = @($BeforeSnapshot.CompletedTaskIds)
    foreach ($commit in $newCommits) {
        $commitId = ([string]$commit).Trim()
        if (-not $commitId) {
            continue
        }

        $commitTaskOutput = @(& git -C $RepoRoot show "${commitId}:$($stateArtifacts[0])" 2>$null)
        if ($LASTEXITCODE -ne 0) {
            $defects.Add("coordinated-commit-invalid: unable to inspect task state for commit $commitId")
            $commitAfterIncompleteIds = @($commitBeforeIncompleteIds)
            $commitAfterCompletedIds = @()
        } else {
            $commitTaskContent = $commitTaskOutput -join "`n"
            $commitAfterIncompleteIds = @([regex]::Matches(
                $commitTaskContent,
                '- \[ \] [*_]*(T\d+.*?)(?=\r?\n|$)'
            ) | ForEach-Object {
                if ($_.Groups[1].Value -match '^(T\d+)') {
                    $Matches[1]
                }
            } | Sort-Object -Unique)
            $commitAfterCompletedIds = @([regex]::Matches(
                $commitTaskContent,
                '- \[[xX]\] [*_]*(T\d+.*?)(?=\r?\n|$)'
            ) | ForEach-Object {
                if ($_.Groups[1].Value -match '^(T\d+)') {
                    $Matches[1]
                }
            } | Sort-Object -Unique)
        }
        $commitCompletedExistingIds = @(Get-RalphCompletedExistingTaskIds `
            -BeforeIncompleteTaskIds $commitBeforeIncompleteIds `
            -BeforeCompletedTaskIds $commitBeforeCompletedIds `
            -AfterCompletedTaskIds $commitAfterCompletedIds)

        $changedPaths = @(& git -C $RepoRoot diff-tree --no-commit-id --name-only -r --root $commitId 2>$null | Where-Object { $_ })
        if ($LASTEXITCODE -ne 0) {
            $defects.Add("coordinated-commit-invalid: unable to inspect paths for commit $commitId")
            $commitBeforeIncompleteIds = @($commitAfterIncompleteIds)
            $commitBeforeCompletedIds = @($commitAfterCompletedIds)
            continue
        }

        $substantivePaths = @($changedPaths | Where-Object { $stateArtifacts -notcontains $_ })
        # Review or analysis tasks may intentionally produce only coordinated
        # task, memory, and audit state. That shape is completed work when that
        # commit completes an existing task; otherwise it is stale bookkeeping.
        if ($substantivePaths.Count -eq 0 -and $commitCompletedExistingIds.Count -eq 0) {
            $defects.Add("bookkeeping-only: commit $commitId contains no substantive path and did not complete an existing task")
        }

        foreach ($stateArtifact in $stateArtifacts) {
            if ($changedPaths -notcontains $stateArtifact) {
                $defects.Add("coordinated-commit-invalid: commit $commitId is missing coordinated state artifact $stateArtifact")
            }
        }

        if ($null -ne $CommitPolicy -and $FeatureName) {
            $subjectOutput = @(& git -C $RepoRoot log -1 --format=%s $commitId 2>$null)
            if ($LASTEXITCODE -ne 0 -or $subjectOutput.Count -eq 0) {
                $defects.Add("coordinated-commit-invalid: unable to inspect subject for commit $commitId")
            } else {
                $subject = [string]($subjectOutput | Select-Object -First 1)
                $subjectValidation = Test-RalphCommitSubject `
                    -Subject $subject `
                    -FeatureName $FeatureName `
                    -Branch $Branch `
                    -Policy $CommitPolicy `
                    -CommitId $commitId
                foreach ($subjectDefect in $subjectValidation.Defects) {
                    $defects.Add($subjectDefect)
                }
            }
        }
        $commitBeforeIncompleteIds = @($commitAfterIncompleteIds)
        $commitBeforeCompletedIds = @($commitAfterCompletedIds)
    }

    if ($AgentExitCode -eq 0 -and $completedTaskIds.Count -eq 0) {
        $defects.Add("failed-iteration-advanced-head: failed or no-work iteration advanced HEAD")
    }

    return [pscustomobject]@{
        IsValid = ($defects.Count -eq 0)
        Defects = @($defects.ToArray())
        BeforeHead = $BeforeSnapshot.Head
        AfterHead = $afterSnapshot.Head
        CompletedTaskIds = @($completedTaskIds)
        AddedUncheckedTaskIds = @($addedUncheckedTaskIds)
    }
}

function Test-RalphInitialStatePostconditions {
    param(
        [string]$RepoRoot,
        [string]$TasksPath,
        [string]$SpecDir
    )

    $defects = New-Object System.Collections.Generic.List[string]

    # History before this process may contain legitimate human-authored spec or
    # task refinements. Ralph owns and validates only commits created after an
    # iteration captures its starting HEAD.
    if (-not (Test-Path -LiteralPath $TasksPath -PathType Leaf)) {
        $defects.Add("state-artifact-missing: required tasks file not found: $TasksPath")
    }
    $progressPath = Join-Path $SpecDir "progress.md"
    if (-not (Test-Path -LiteralPath $progressPath -PathType Leaf)) {
        $defects.Add("state-artifact-missing: required progress file not found: $progressPath")
    }
    $memoryPath = Join-Path $SpecDir "ralph-memory.md"
    if (-not (Test-Path -LiteralPath $memoryPath -PathType Leaf)) {
        $defects.Add("state-artifact-missing: required memory file not found: $memoryPath")
    }
    foreach ($statePath in @($TasksPath, $progressPath, $memoryPath)) {
        if (-not (Test-Path -LiteralPath $statePath -PathType Leaf)) {
            continue
        }
        $relativePath = ConvertTo-RalphGitPath -RepoRoot $RepoRoot -Path $statePath
        & git -C $RepoRoot ls-files --error-unmatch -- $relativePath *> $null
        if ($LASTEXITCODE -ne 0) {
            $defects.Add("state-artifact-untracked: required feature state file is not Git-tracked: $relativePath")
        }
    }

    return [pscustomobject]@{
        IsValid = ($defects.Count -eq 0)
        Defects = @($defects.ToArray())
    }
}

function Initialize-ProgressFile {
    param([string]$Path, [string]$Feature)
    
    if (-not (Test-Path $Path)) {
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        $header = @"
# Ralph Progress Log

Feature: $Feature
Started: $timestamp

---

"@
        $normalizedHeader = $header.Replace("`r`n", "`n").Replace("`r", "`n")
        [System.IO.File]::WriteAllText($Path, $normalizedHeader, (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "Created progress log: $Path" -ForegroundColor DarkGray
    }
}

function Get-AgentCliKind {
    param([string]$Cli)

    $normalizedCli = $Cli -replace '\\', '/'
    $cliName = [System.IO.Path]::GetFileName($normalizedCli).ToLowerInvariant()
    # Antigravity CLI passes the full multiline iteration prompt via -p, which exceeds
    # cmd.exe's 8,191-character limit; accept only native agy / agy.exe binaries.
    if ($cliName -eq "agy" -or $cliName -eq "agy.exe") {
        return "agy"
    }
    if ($cliName -eq "agy.cmd" -or $cliName -eq "agy.bat") {
        return "unsupported"
    }
    $cliName = $cliName -replace '\.(exe|cmd|bat)$', ''

    switch ($cliName) {
        "copilot" { return "copilot" }
        "codex" { return "codex" }
        "claude" { return "claude" }
        "opencode" { return "opencode" }
        default { return "unsupported" }
    }
}

function Read-SpecKitIntegrationConfig {
    param([string]$RepoRoot)

    $config = @{
        invoke_separator = "."
    }
    $integrationPath = Join-Path (Join-Path $RepoRoot ".specify") "integration.json"

    if (-not (Test-Path $integrationPath)) {
        return $config
    }

    try {
        $integration = Get-Content -Path $integrationPath -Raw | ConvertFrom-Json
    }
    catch {
        return $config
    }

    if ($integration.integration -and $integration.integration -ne "copilot") {
        return $config
    }

    $copilotSettings = $integration
    if ($integration.integration_settings -and $integration.integration_settings.copilot) {
        $copilotSettings = $integration.integration_settings.copilot
    }

    if ($copilotSettings.invoke_separator) {
        $config.invoke_separator = [string]$copilotSettings.invoke_separator
    }
    if ($copilotSettings.raw_options -and (([string]$copilotSettings.raw_options).Trim() -split '\s+' -contains "--skills")) {
        $config.invoke_separator = "-"
    }
    if ($config.invoke_separator -ne "." -and $config.invoke_separator -ne "-") {
        $config.invoke_separator = "."
    }

    return $config
}

function Join-IntegrationCommandName {
    param(
        [string]$CommandName,
        [string]$Separator = "."
    )

    if (-not $Separator) {
        $Separator = "."
    }

    return (($CommandName -split "\.") -join $Separator)
}

function Test-CopilotSkillsMode {
    param([string]$InvokeSeparator)

    return $InvokeSeparator -eq "-"
}

function New-CopilotIterationPrompt {
    param(
        [string]$AgentName,
        [string]$InvokeSeparator,
        [string]$Prompt
    )

    if (Test-CopilotSkillsMode -InvokeSeparator $InvokeSeparator) {
        return "/$AgentName $Prompt"
    }

    return $Prompt
}

function New-IterationPrompt {
    param(
        [int]$Iteration,
        [hashtable]$CommitPolicy = $null
    )

    if (Test-Path $IterateCommandPath) {
        $commandText = Get-Content -Path $IterateCommandPath -Raw
    } else {
        $commandText = "Select the earliest unfinished, dependency-ready work unit from tasks.md, respecting declared phase and task dependencies and using document order to break ties. Support unlabelled Setup, Foundational, and final Polish/Cross-Cutting tasks. Work within one user story OR one non-story phase; never mix them or cross that boundary. Blocked prerequisites prevent dependent work; later independent work is eligible only when declared dependencies permit it. Do not invent story labels or request additional permission for authorized prerequisites. Commit a validated task subset with tasks.md, progress.md, and ralph-memory.md in one coordinated commit; a whole story is not required. Follow-up task additions require completion of an existing task. If no work is ready or validated, report blockers, leave tasks.md and HEAD unchanged, and retain only memory/audit notes without committing. Output <promise>COMPLETE</promise> alone on a line only when all tasks are done, the coordinated commit is valid, the repository is clean, and Current Handoff is exactly: - Feature complete; no handoff required."
    }

    $prompt = @"
You are running Ralph iteration $Iteration.

Follow the speckit.ralph.iterate command below exactly for this single iteration.

$commandText
"@

    if ($script:LastPostconditionDefects -and $script:LastPostconditionDefects.Count -gt 0) {
        $defectText = $script:LastPostconditionDefects -join "`n"
        $prompt += @"

## Previous Postcondition Defects

Repair these defects before continuing:
$defectText
"@
    }

    if ($null -ne $CommitPolicy -and $CommitPolicy.Count -gt 0) {
        $issueValue = if ($CommitPolicy.Issue) { $CommitPolicy.Issue } else { 'disabled' }
        $prompt += @"

## Resolved Commit Policy

The Ralph orchestrator has pre-validated the commit configuration. Use this format when creating the work-unit commit:
- Style: $($CommitPolicy.Style)
- Scope: $($CommitPolicy.Scope)
- Issue: $issueValue
"@
    }

    return $prompt
}

function Invoke-CopilotIteration {
    param(
        [string]$Model,
        [int]$Iteration,
        [string]$WorkDir,
        [switch]$Verbose
    )
    
    # Simple prompt - the speckit.ralph agent already knows to complete one work unit
    $basePrompt = "Iteration $Iteration - Complete one work unit from tasks.md"
    if ($script:LastPostconditionDefects -and $script:LastPostconditionDefects.Count -gt 0) {
        $basePrompt += ". Repair previous postcondition defects before continuing: $($script:LastPostconditionDefects -join '; ')"
    }
    $integrationConfig = Read-SpecKitIntegrationConfig -RepoRoot $WorkDir
    $agentName = Join-IntegrationCommandName -CommandName "speckit.ralph.iterate" -Separator $integrationConfig.invoke_separator
    $prompt = New-CopilotIterationPrompt -AgentName $agentName -InvokeSeparator $integrationConfig.invoke_separator -Prompt $basePrompt
    
    # Only show debug info when verbose
    if ($Verbose) {
        Write-Host "DEBUG: Prompt = $prompt" -ForegroundColor Magenta
        Write-Host "DEBUG: WorkDir = $WorkDir" -ForegroundColor Magenta
        Write-Host "DEBUG: AgentName = $agentName" -ForegroundColor Magenta
        Write-Host "DEBUG: InvokeSeparator = $($integrationConfig.invoke_separator)" -ForegroundColor Magenta
    }
    
    try {
        # Change to working directory so copilot finds the correct agents
        $originalDir = Get-Location
        if ($WorkDir -and (Test-Path $WorkDir)) {
            Push-Location $WorkDir
            if ($Verbose) {
                Write-Host "DEBUG: Changed to $WorkDir" -ForegroundColor Magenta
            }
        }
        
        # Refresh PATH to ensure pwsh is available (copilot CLI requires PowerShell 7+)
        $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
        
        # Ensure UTF-8 so copilot output (em dashes, etc.) renders correctly
        $prevOutputEncoding = $OutputEncoding
        $prevConsoleEncoding = [Console]::OutputEncoding
        $nativeErrorPreference = Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue
        if ($nativeErrorPreference) {
            $prevNativeCommandUseErrorActionPreference = $PSNativeCommandUseErrorActionPreference
            $PSNativeCommandUseErrorActionPreference = $false
        }
        $OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        
        try {
            # Always stream copilot output in real-time so user can see what the agent is doing
            Write-Host ""
            Write-Host "--- Copilot Agent Output ---" -ForegroundColor DarkCyan
            $outputLines = @()
            $copilotArgs = if (Test-CopilotSkillsMode -InvokeSeparator $integrationConfig.invoke_separator) {
                @("-p", $prompt, "--model", $Model, "--yolo", "-s")
            } else {
                @("--agent", $agentName, "-p", $prompt, "--model", $Model, "--yolo", "-s")
            }
            & $AgentCli @copilotArgs 2>&1 | ForEach-Object {
                # Stderr lines arrive as ErrorRecord objects; extract the message string
                $line = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ }
                Write-Host $line
                $outputLines += $line
            }
            $output = $outputLines -join "`n"
            $exitCode = $LASTEXITCODE
            Write-Host "--- End Agent Output ---" -ForegroundColor DarkCyan
            Write-Host ""
        }
        finally {
            $OutputEncoding = $prevOutputEncoding
            [Console]::OutputEncoding = $prevConsoleEncoding
            if ($nativeErrorPreference) {
                $PSNativeCommandUseErrorActionPreference = $prevNativeCommandUseErrorActionPreference
            }
            if ($WorkDir -and (Test-Path $WorkDir)) {
                Pop-Location
            }
        }
        
        if ($Verbose) {
            Write-Host "DEBUG: copilot exit code = $exitCode" -ForegroundColor Magenta
        }
    }
    catch {
        $output = "Error invoking copilot: $_"
        $exitCode = 1
    }
    
    return @{
        Output = $output
        ExitCode = $exitCode
    }
}

function Test-AgentResolutionFailure {
    param([string]$Output)

    return $Output -match '(?i)(No such agent|No such skill|Unknown agent|Unknown skill|agent .*not found|skill .*not found|error: unknown option)'
}

function Invoke-ClaudeIteration {
    param(
        [string]$Model,
        [int]$Iteration,
        [string]$WorkDir,
        [switch]$Verbose
    )

    # Claude Code has no registered speckit.ralph.iterate agent (that's a Copilot mechanism),
    # so inline the iterate command text into the prompt, the same way the codex path does.
    $prompt = New-IterationPrompt -Iteration $Iteration -CommitPolicy $commitPolicy

    if ($Verbose) {
        Write-Host "DEBUG: Prompt = Ralph iteration $Iteration using $IterateCommandPath" -ForegroundColor Magenta
        Write-Host "DEBUG: WorkDir = $WorkDir" -ForegroundColor Magenta
        Write-Host "DEBUG: AgentCLI = $AgentCli" -ForegroundColor Magenta
    }

    try {
        $originalDir = Get-Location
        if ($WorkDir -and (Test-Path $WorkDir)) {
            Push-Location $WorkDir
            if ($Verbose) {
                Write-Host "DEBUG: Changed to $WorkDir" -ForegroundColor Magenta
            }
        }

        $prevOutputEncoding = $OutputEncoding
        $prevConsoleEncoding = [Console]::OutputEncoding
        $OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

        try {
            Write-Host ""
            Write-Host "--- Claude Agent Output ---" -ForegroundColor DarkCyan
            $outputLines = @()
            # Claude Code uses --dangerously-skip-permissions for unattended execution (vs copilot's --yolo -s)
            & $AgentCli -p $prompt --model $Model --dangerously-skip-permissions 2>&1 | ForEach-Object {
                $line = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ }
                Write-Host $line
                $outputLines += $line
            }
            $output = $outputLines -join "`n"
            $exitCode = $LASTEXITCODE
            Write-Host "--- End Agent Output ---" -ForegroundColor DarkCyan
            Write-Host ""
        }
        finally {
            $OutputEncoding = $prevOutputEncoding
            [Console]::OutputEncoding = $prevConsoleEncoding
            if ($WorkDir -and (Test-Path $WorkDir)) {
                Pop-Location
            }
        }

        if ($Verbose) {
            Write-Host "DEBUG: claude exit code = $exitCode" -ForegroundColor Magenta
        }
    }
    catch {
        $output = "Error invoking claude: $_"
        $exitCode = 1
    }

    return @{
        Output = $output
        ExitCode = $exitCode
    }
}

function Invoke-CodexIteration {
    param(
        [string]$Model,
        [int]$Iteration,
        [string]$WorkDir,
        [switch]$Verbose
    )

    $prompt = New-IterationPrompt -Iteration $Iteration -CommitPolicy $commitPolicy

    if ($Verbose) {
        Write-Host "DEBUG: Prompt = Ralph iteration $Iteration using $IterateCommandPath" -ForegroundColor Magenta
        Write-Host "DEBUG: WorkDir = $WorkDir" -ForegroundColor Magenta
        Write-Host "DEBUG: AgentCLI = $AgentCli" -ForegroundColor Magenta
    }

    try {
        $prevOutputEncoding = $OutputEncoding
        $prevConsoleEncoding = [Console]::OutputEncoding
        $OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

        try {
            Write-Host ""
            Write-Host "--- Codex Agent Output ---" -ForegroundColor DarkCyan
            $outputLines = @()
            $codexArgs = @("exec", "--json", "--model", $Model, "--sandbox", "danger-full-access")

            if ($WorkDir -and (Test-Path $WorkDir)) {
                $codexArgs += @("--cd", $WorkDir)
            }

            $codexArgs += "-"

            $prompt | & $AgentCli @codexArgs 2>&1 | ForEach-Object {
                $line = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ }
                $outputLines += $line
                try {
                    $event = $line | ConvertFrom-Json -ErrorAction Stop
                    switch ($event.type) {
                        "item.completed" {
                            if ($event.item.type -eq "agent_message" -and $event.item.text) {
                                Write-Host $event.item.text
                            } elseif ($event.item.type -eq "command_execution" -and $event.item.command) {
                                Write-Host "exec: $($event.item.command)"
                            }
                        }
                        "turn.failed" {
                            Write-Host $line
                        }
                        "error" {
                            Write-Host $line
                        }
                    }
                }
                catch {
                    Write-Host $line
                }
            }
            $output = $outputLines -join "`n"
            $exitCode = $LASTEXITCODE
            Write-Host "--- End Agent Output ---" -ForegroundColor DarkCyan
            Write-Host ""
        }
        finally {
            $OutputEncoding = $prevOutputEncoding
            [Console]::OutputEncoding = $prevConsoleEncoding
        }

        if ($Verbose) {
            Write-Host "DEBUG: $AgentCli exit code = $exitCode" -ForegroundColor Magenta
        }
    }
    catch {
        $output = "Error invoking codex: $_"
        $exitCode = 1
    }

    return @{
        Output = $output
        ExitCode = $exitCode
    }
}

function Invoke-OpenCodeIteration {
    param(
        [string]$Model,
        [int]$Iteration,
        [string]$WorkDir,
        [switch]$Verbose
    )

    $prompt = New-IterationPrompt -Iteration $Iteration -CommitPolicy $commitPolicy
    # stdin preserves multiline prompts and avoids Windows command-length limits.
    # Never resume a session: every iteration must start with fresh context.
    $openCodeArgs = @("run", "--model", $Model, "--auto")
    if ($WorkDir) {
        $openCodeArgs += @("--dir", $WorkDir)
    }
    if ($Verbose) {
        Write-Host "DEBUG: OpenCode iteration $Iteration, model $Model, directory $WorkDir" -ForegroundColor Magenta
    }

    $prevOutputEncoding = $OutputEncoding
    $prevConsoleEncoding = [Console]::OutputEncoding
    $prevErrorActionPreference = $ErrorActionPreference
    try {
        # Windows PowerShell exposes redirected native stderr as error records.
        # Capture those records and the CLI status even when the caller uses Stop.
        $ErrorActionPreference = 'Continue'
        $PSNativeCommandUseErrorActionPreference = $false
        $OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        Write-Host "`n--- OpenCode Agent Output ---" -ForegroundColor DarkCyan
        $outputLines = @()
        $prompt | & $AgentCli @openCodeArgs 2>&1 | ForEach-Object {
            $line = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ }
            Write-Host $line
            $outputLines += $line
        }
        $output = $outputLines -join "`n"
        $exitCode = $LASTEXITCODE
        Write-Host "--- End Agent Output ---`n" -ForegroundColor DarkCyan
    }
    catch {
        $output = "Error invoking opencode: $_"
        $exitCode = 1
    }
    finally {
        $OutputEncoding = $prevOutputEncoding
        [Console]::OutputEncoding = $prevConsoleEncoding
        $ErrorActionPreference = $prevErrorActionPreference
    }
    return @{
        Output = $output
        ExitCode = $exitCode
    }
}

function Invoke-AgyIteration {
    param(
        [string]$Model,
        [int]$Iteration,
        [string]$WorkDir,
        [switch]$Verbose
    )

    # Antigravity CLI has no registered speckit.ralph.iterate agent (that's a Copilot mechanism),
    # so inline the iterate command text into the prompt. Never pass --continue/-c/--conversation
    # so every iteration runs in a fresh, stateless headless session.
    $prompt = New-IterationPrompt -Iteration $Iteration -CommitPolicy $commitPolicy
    $agyArgs = @("-p", $prompt, "--model", $Model, "--dangerously-skip-permissions")
    if ($Verbose) {
        Write-Host "DEBUG: AGY iteration $Iteration, model $Model, directory $WorkDir" -ForegroundColor Magenta
    }

    $prevOutputEncoding = $OutputEncoding
    $prevConsoleEncoding = [Console]::OutputEncoding
    $prevErrorActionPreference = $ErrorActionPreference
    $pushedLocation = $false
    try {
        if ($WorkDir -and (Test-Path $WorkDir)) {
            Push-Location $WorkDir
            $pushedLocation = $true
            if ($Verbose) {
                Write-Host "DEBUG: Changed to $WorkDir" -ForegroundColor Magenta
            }
        }

        # Windows PowerShell exposes redirected native stderr as error records.
        # Capture those records and the CLI status even when the caller uses Stop.
        $ErrorActionPreference = 'Continue'
        $PSNativeCommandUseErrorActionPreference = $false
        $OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        Write-Host "`n--- Antigravity Agent Output ---" -ForegroundColor DarkCyan
        $outputLines = @()
        & $AgentCli @agyArgs 2>&1 | ForEach-Object {
            $line = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ }
            Write-Host $line
            $outputLines += $line
        }
        $output = $outputLines -join "`n"
        $exitCode = $LASTEXITCODE
        Write-Host "--- End Agent Output ---`n" -ForegroundColor DarkCyan
    }
    catch {
        $output = "Error invoking agy: $_"
        $exitCode = 1
    }
    finally {
        $OutputEncoding = $prevOutputEncoding
        [Console]::OutputEncoding = $prevConsoleEncoding
        $ErrorActionPreference = $prevErrorActionPreference
        if ($pushedLocation) {
            Pop-Location
        }
    }

    if ($Verbose) {
        Write-Host "DEBUG: agy exit code = $exitCode" -ForegroundColor Magenta
    }

    return @{
        Output = $output
        ExitCode = $exitCode
    }
}

function Invoke-AgentIteration {
    param(
        [string]$Model,
        [int]$Iteration,
        [string]$WorkDir,
        [switch]$Verbose
    )

    $agentKind = Get-AgentCliKind -Cli $AgentCli
    switch ($agentKind) {
        "copilot" { return Invoke-CopilotIteration -Model $Model -Iteration $Iteration -WorkDir $WorkDir -Verbose:$Verbose }
        "codex" { return Invoke-CodexIteration -Model $Model -Iteration $Iteration -WorkDir $WorkDir -Verbose:$Verbose }
        "claude" { return Invoke-ClaudeIteration -Model $Model -Iteration $Iteration -WorkDir $WorkDir -Verbose:$Verbose }
        "opencode" { return Invoke-OpenCodeIteration -Model $Model -Iteration $Iteration -WorkDir $WorkDir -Verbose:$Verbose }
        "agy" { return Invoke-AgyIteration -Model $Model -Iteration $Iteration -WorkDir $WorkDir -Verbose:$Verbose }
        default {
            Write-Host "Unsupported agent CLI: $AgentCli" -ForegroundColor Red
            Write-Host "Supported agent CLIs: copilot, codex, claude, opencode, agy" -ForegroundColor Red
            return @{
                Output = "Unsupported agent CLI: $AgentCli"
                ExitCode = 2
            }
        }
    }
}

function Test-CompletionSignal {
    param([string]$Output)

    # Only honor the signal when it stands alone on a line (ignoring surrounding
    # whitespace/backticks). Agents often mention the token in prose — e.g.
    # "stopping here; no <promise>COMPLETE</promise>" — which must NOT complete the loop.
    return $Output -match '(?m)^[\s`]*<promise>COMPLETE</promise>[\s`]*$'
}

function Test-RalphCompletionGate {
    param(
        [string]$RepoRoot,
        [string]$TasksPath,
        [string]$SpecDir,
        [string]$Feature,
        [string]$TemplatePath,
        [switch]$AgentResultPresent,
        [int]$AgentExitCode = 0,
        $CommitPostconditions = $null,
        $StatePostconditions = $null
    )

    $defects = New-Object System.Collections.Generic.List[string]
    $dirtyPaths = New-Object System.Collections.Generic.List[string]

    if ($AgentResultPresent -and $AgentExitCode -ne 0) {
        $defects.Add("agent-result-invalid: completion signal cannot override agent exit code $AgentExitCode")
    }

    $incompleteTasks = Get-IncompleteTaskCount -Path $TasksPath
    if ($incompleteTasks -ne 0) {
        $defects.Add("tasks-incomplete: completion requires zero incomplete tasks; found $incompleteTasks")
    }

    $memoryValidation = Test-RalphMemoryFile `
        -Path (Join-Path $SpecDir "ralph-memory.md") `
        -Feature $Feature `
        -TemplatePath $TemplatePath `
        -RequireCompletedHandoff
    foreach ($defect in $memoryValidation.Defects) {
        $defects.Add($defect)
    }

    if ($null -ne $CommitPostconditions -and -not $CommitPostconditions.IsValid) {
        foreach ($defect in $CommitPostconditions.Defects) {
            $defects.Add($defect)
        }
        $defects.Add("commit-postcondition-invalid: iteration history failed coordinated commit validation")
    }

    if ($null -ne $StatePostconditions -and -not $StatePostconditions.IsValid) {
        foreach ($defect in $StatePostconditions.Defects) {
            $defects.Add($defect)
        }
        $defects.Add("state-postcondition-invalid: current feature state failed validation")
    }

    $gitStatusExit = 1
    $statusOutput = @()
    try {
        $statusOutput = @(& git -C $RepoRoot status --short --untracked-files=all 2>&1)
        $gitStatusExit = $LASTEXITCODE
    }
    catch {
        $statusOutput = @($_.Exception.Message)
        $gitStatusExit = 1
    }

    if ($gitStatusExit -ne 0) {
        $defects.Add("git-status-invalid: git status --short --untracked-files=all exited $gitStatusExit")
    } else {
        foreach ($statusLine in $statusOutput) {
            $pathLine = ([string]$statusLine).TrimEnd()
            if ($pathLine) {
                $dirtyPaths.Add($pathLine)
                $defects.Add("dirty-path: $pathLine")
            }
        }
    }

    return [pscustomobject]@{
        IsValid = ($defects.Count -eq 0)
        Defects = @($defects.ToArray())
        DirtyPaths = @($dirtyPaths.ToArray())
        GitStatusExit = $gitStatusExit
    }
}

#endregion

#region Main Loop

# Prepare durable memory before any task selection, then initialize audit history.
if (-not (Prepare-RalphMemory -Path $MemoryPath -TemplatePath $MemoryTemplatePath -Feature $FeatureName)) {
    exit 1
}

# Validate commit policy before any agent invocation.
$commitPolicy = Resolve-RalphCommitPolicy -Config $config
if ($null -eq $commitPolicy) {
    exit 1
}

# Check initial task count
$initialTasks = Get-IncompleteTaskCount -Path $TasksPath
if ($initialTasks -eq 0) {
    $initialPostconditions = Test-RalphInitialStatePostconditions `
        -RepoRoot $RepoRoot `
        -TasksPath $TasksPath `
        -SpecDir $SpecDir
    $initialCompletion = Test-RalphCompletionGate `
        -RepoRoot $RepoRoot `
        -TasksPath $TasksPath `
        -SpecDir $SpecDir `
        -Feature $FeatureName `
        -TemplatePath $MemoryTemplatePath `
        -StatePostconditions $initialPostconditions
    if ($initialCompletion.IsValid) {
        Write-Host "All tasks are already complete!" -ForegroundColor Green
        Write-Host "<promise>COMPLETE</promise>"
        exit 0
    }

    Write-Host "Completion blocked by inconsistent repository state:" -ForegroundColor Red
    foreach ($defect in $initialCompletion.Defects) {
        Write-Host $defect -ForegroundColor Red
    }
    exit 1
}

# New progress logs are initialized only while work remains. Initial completion
# validation is read-only and must not create a missing audit artifact.
Initialize-ProgressFile -Path $ProgressPath -Feature $FeatureName

Write-Host "Found $initialTasks incomplete task(s)" -ForegroundColor White

# Iteration tracking
$iteration = 1
$lastIterationRun = 0
$consecutiveFailures = 0
$maxConsecutiveFailures = 3
$consecutiveNoProgress = 0
$maxConsecutiveNoProgress = 3
$completed = $false
$circuitBreaker = $false
$fatalFailure = $false
$tasksCompletedDuringRun = 0
$script:LastPostconditionDefects = @()
$repairSnapshot = $null

# Register Ctrl+C handler
$interrupted = $false
Set-RalphConsoleControlCMode -TreatAsInput $false

try {
    while ($iteration -le $MaxIterations -and -not $completed -and -not $interrupted -and -not $circuitBreaker -and -not $fatalFailure -and $consecutiveNoProgress -lt $maxConsecutiveNoProgress) {
        # Repeat preparation before every fresh agent process. A prior failed
        # iteration or user edit may have invalidated memory since preflight.
        if (-not (Prepare-RalphMemory -Path $MemoryPath -TemplatePath $MemoryTemplatePath -Feature $FeatureName)) {
            $fatalFailure = $true
            break
        }

        $iterationSnapshot = New-RalphIterationSnapshot -RepoRoot $RepoRoot -TasksPath $TasksPath

        $lastIterationRun = $iteration
        Write-RalphHeader -Iteration $iteration -Max $MaxIterations
        Write-IterationStatus -Iteration $iteration -Status "running" -Message "Starting iteration"
        
        # Invoke configured agent CLI with speckit.ralph.iterate behavior
        $verboseSwitch = @{}
        if ($DetailedOutput) { $verboseSwitch['Verbose'] = $true }
        $result = Invoke-AgentIteration -Model $Model -Iteration $iteration -WorkDir $WorkingDirectory @verboseSwitch
        
        if ($DetailedOutput -or $result.ExitCode -ne 0) {
            Write-Host $result.Output
        }

        $validationSnapshot = if ($null -ne $repairSnapshot) { $repairSnapshot } else { $iterationSnapshot }
        $currentBranch = ((& git -C $RepoRoot branch --show-current 2>$null) | Select-Object -First 1)
        if ($null -eq $currentBranch) { $currentBranch = "" }

        $postconditions = Test-RalphIterationPostconditions `
            -BeforeSnapshot $validationSnapshot `
            -RepoRoot $RepoRoot `
            -TasksPath $TasksPath `
            -SpecDir $SpecDir `
            -AgentExitCode $result.ExitCode `
            -CommitPolicy $commitPolicy `
            -FeatureName $FeatureName `
            -Branch ([string]$currentBranch).Trim()

        # Account before any repair continue. The loop guard prevents a fourth
        # no-progress iteration without changing completion or fatal-error precedence.
        if ($result.ExitCode -eq 0 -and $postconditions.IsValid -and $postconditions.CompletedTaskIds.Count -gt 0 -and $validationSnapshot.Head -and $postconditions.AfterHead -and $validationSnapshot.Head -ne $postconditions.AfterHead) {
            $consecutiveNoProgress = 0
        } else {
            $consecutiveNoProgress++
        }

        $completionSignal = Test-CompletionSignal -Output $result.Output
        $remainingTasks = Get-IncompleteTaskCount -Path $TasksPath
        if ($completionSignal -or $remainingTasks -eq 0) {
            if (-not $postconditions.IsValid -and (Test-RecoverableCommitSubjectPostcondition -Defects $postconditions.Defects)) {
                Write-IterationStatus -Iteration $iteration -Status "failure" -Message "Commit subject postcondition violation"
                foreach ($defect in $postconditions.Defects) {
                    Write-Host $defect -ForegroundColor Red
                }
                $script:LastPostconditionDefects = @($postconditions.Defects)
                if ($null -eq $repairSnapshot) {
                    $repairSnapshot = $iterationSnapshot
                }
                $iteration++
                continue
            }

            $completion = Test-RalphCompletionGate `
                -RepoRoot $RepoRoot `
                -TasksPath $TasksPath `
                -SpecDir $SpecDir `
                -Feature $FeatureName `
                -TemplatePath $MemoryTemplatePath `
                -AgentResultPresent `
                -AgentExitCode $result.ExitCode `
                -CommitPostconditions $postconditions

            if ($completion.IsValid) {
                $completionMessage = if ($completionSignal) { "COMPLETE signal validated" } else { "All tasks complete and validated" }
                Write-IterationStatus -Iteration $iteration -Status "success" -Message $completionMessage
                if ($result.ExitCode -eq 0 -and $postconditions.CompletedTaskIds.Count -gt 0) {
                    $tasksCompletedDuringRun += $postconditions.CompletedTaskIds.Count
                    if ($postconditions.AddedUncheckedTaskIds.Count -gt 0) {
                        Write-Host "Task expansion accepted: $($postconditions.AddedUncheckedTaskIds.Count) new unchecked task(s) added" -ForegroundColor DarkGray
                    }
                }
                $completed = $true
                break
            }

            Write-IterationStatus -Iteration $iteration -Status "failure" -Message "Completion gate rejected candidate"
            foreach ($defect in $completion.Defects) {
                Write-Host $defect -ForegroundColor Red
            }
            $fatalFailure = $true
            break
        }

        if (-not $postconditions.IsValid) {
            if (Test-RecoverableCommitSubjectPostcondition -Defects $postconditions.Defects) {
                Write-IterationStatus -Iteration $iteration -Status "failure" -Message "Commit subject postcondition violation"
                foreach ($defect in $postconditions.Defects) {
                    Write-Host $defect -ForegroundColor Red
                }
                $script:LastPostconditionDefects = @($postconditions.Defects)
                if ($null -eq $repairSnapshot) {
                    $repairSnapshot = $iterationSnapshot
                }
                $iteration++
                continue
            }
            Write-IterationStatus -Iteration $iteration -Status "failure" -Message "Commit postcondition violation"
            foreach ($defect in $postconditions.Defects) {
                Write-Host $defect -ForegroundColor Red
            }
            $fatalFailure = $true
            break
        }

        if ($result.ExitCode -ne 0 -and (Test-AgentResolutionFailure -Output $result.Output)) {
            Write-IterationStatus -Iteration $iteration -Status "failure" -Message "Agent command unavailable"
            Write-Host "Resolved agent command is unavailable. Stopping loop before consuming more iterations." -ForegroundColor Red
            $fatalFailure = $true
            break
        }
        
        # Check exit code
        if ($result.ExitCode -ne 0) {
            $consecutiveFailures++
            Write-IterationStatus -Iteration $iteration -Status "failure" -Message "Exit code $($result.ExitCode) (failure $consecutiveFailures/$maxConsecutiveFailures)"
            
            if ($consecutiveFailures -ge $maxConsecutiveFailures) {
                Write-Host "Too many consecutive failures. Stopping loop." -ForegroundColor Red
                $circuitBreaker = $true
                break
            }
        } else {
            $consecutiveFailures = 0
            if ($consecutiveNoProgress -eq 0) {
                Write-IterationStatus -Iteration $iteration -Status "success" -Message "Iteration completed"
            } else {
                Write-IterationStatus -Iteration $iteration -Status "skipped" -Message "No validated work unit ($consecutiveNoProgress/$maxConsecutiveNoProgress)"
            }
            if ($postconditions.CompletedTaskIds.Count -gt 0) {
                $tasksCompletedDuringRun += $postconditions.CompletedTaskIds.Count
                if ($postconditions.AddedUncheckedTaskIds.Count -gt 0) {
                    Write-Host "Task expansion accepted: $($postconditions.AddedUncheckedTaskIds.Count) new unchecked task(s) added" -ForegroundColor DarkGray
                }
            }
        }

        $script:LastPostconditionDefects = @()
        $repairSnapshot = $null
        
        Write-Host "$remainingTasks task(s) remaining" -ForegroundColor DarkGray
        
        $iteration++
    }
}
catch {
    if ($_.Exception.GetType().Name -eq "PipelineStoppedException") {
        $interrupted = $true
        Write-Host "`nInterrupted by user" -ForegroundColor Yellow
    } else {
        throw
    }
}
finally {
    Set-RalphConsoleControlCMode -TreatAsInput $false
}

#endregion

#region Summary

# Completion, interruption, and fatal validation errors keep their existing priority.
# Report no progress even when its threshold coincides with MaxIterations.
if ($consecutiveNoProgress -ge $maxConsecutiveNoProgress -and -not $completed -and -not $interrupted -and -not $fatalFailure) {
    Write-Host "no-progress: 3 consecutive iterations without a validated completed work unit. Stopping loop." -ForegroundColor Red
    Get-IncompleteTasks -Path $TasksPath | ForEach-Object { Write-Host "- [ ] $_" }
    Write-Host "Latest agent output (last 20 lines):"
    ($result.Output -split "`r?`n" | Select-Object -Last 20) | ForEach-Object { Write-Host $_ }
    foreach ($contextPath in @($MemoryPath, $ProgressPath)) {
        Write-Host "Recent context (${contextPath}):"
        Get-Content -LiteralPath $contextPath -Tail 20 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host $_ }
    }
    $circuitBreaker = $true
}

Write-Host ""
Write-Host ("=" * 60) -ForegroundColor Cyan
Write-Host "  Ralph Loop Summary" -ForegroundColor Cyan
Write-Host ("=" * 60) -ForegroundColor Cyan

$finalTasks = Get-IncompleteTaskCount -Path $TasksPath

if ($completed) {
    $iterationsRun = $lastIterationRun
} elseif ($interrupted) {
    $iterationsRun = [Math]::Max(0, $lastIterationRun - 1)
} else {
    $iterationsRun = $lastIterationRun
}
Write-Host "  Iterations run: $iterationsRun" -ForegroundColor White
Write-Host "  Tasks completed: $tasksCompletedDuringRun" -ForegroundColor White
Write-Host "  Tasks remaining: $finalTasks" -ForegroundColor White

if ($completed) {
    Write-Host "  Status: " -NoNewline -ForegroundColor White
    Write-Host "COMPLETED" -ForegroundColor Green
    exit 0
} elseif ($interrupted) {
    Write-Host "  Status: " -NoNewline -ForegroundColor White
    Write-Host "INTERRUPTED" -ForegroundColor Yellow
    exit 130
} elseif ($fatalFailure) {
    Write-Host "  Status: " -NoNewline -ForegroundColor White
    Write-Host "FAILED" -ForegroundColor Red
    exit 1
} elseif ($circuitBreaker) {
    Write-Host "  Status: " -NoNewline -ForegroundColor White
    Write-Host "FAILED" -ForegroundColor Red
    exit 1
} else {
    Write-Host "  Status: " -NoNewline -ForegroundColor White
    Write-Host "ITERATION LIMIT REACHED" -ForegroundColor Yellow
    exit 1
}

#endregion
