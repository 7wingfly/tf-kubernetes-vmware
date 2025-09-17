using namespace System.IO

function Get-Response([string] $Message, [switch] $Base64) {    
    $Message = $Base64 `
        ? [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($Message)) `
        : $Message

    return (@{ content = $Message } | ConvertTo-Json -Compress)
}

function Invoke-RemoteSSH([string] $Hostname, [string] $Username, [string] $KeyFile, [string] $Script, [switch] $Base64Content, [switch] $Base64Errors, [switch] $RawOutput, [string] $RegexTest = "", [int] $Timeout = 20) {
    Write-Host $base64 -ForegroundColor Red
    if (![File]::Exists($KeyFile)) {
        Write-Error "Key file '$KeyFile' could not be found."
        return 1
    }
    
    [DateTime] $startTime = [DateTime]::now

    while ([DateTime]::Now -lt $startTime.AddMinutes($Timeout)) {
        [string] $content = & ssh -o StrictHostKeyChecking=no -i $keyfile "$Username@$Hostname" $($Script -Replace "`r", "")
        if ($LASTEXITCODE -eq 0 -and $content -and $content -match $RegexTest) {
            return $RawOutput ? $content : (Get-Response -Message $content.Trim() -Base64:$Base64Content)
        }
        else {
            Start-Sleep -Seconds 3
        }
    }

    return (Get-Response -Message "Timed out waiting for command to complete." -Base64:$Base64Errors)
}

Export-ModuleMember -Function *
