using namespace System.IO
$inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json

[string] $power_state = $inputJson.power_state;
[string] $ip_address = $inputJson.ip_address;
[string] $username = $inputJson.username
[string] $keyfile = $inputJson.keyfile

if (![File]::Exists($keyfile)) {
    Write-Error "Key file '$keyFile' could not be found."
    exit 1
}

if ($power_state -ne "on") {
    return @{ content = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes("The VM is currently $power_state")) } | ConvertTo-Json -Compress
}

if ([string]::IsNullOrEmpty($ip_address)) {
    return @{ content = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes("Unknown IP (VM may be turned off or not yet created)")) } | ConvertTo-Json -Compress
}

[int] $timeoutMinutes = 20
[DateTime] $startTime = [datetime]::now

[string] $script = @'
#!/bin/bash
kubeconfigfile="$HOME/.kube/config"

if [[ -f $kubeconfigfile ]]; then
    cat $kubeconfigfile | base64 -w0
    exit 0
fi

exit 1
'@ -replace "`r", ""

while ([datetime]::Now -lt $startTime.AddMinutes($timeoutMinutes)) {
    [string] $content = & ssh -o StrictHostKeyChecking=no -i $keyfile "$username@$ip_address" "$script"    
    if ($LASTEXITCODE -eq 0 -and $content) {
        return @{ content = $content.trim() } | ConvertTo-Json -Compress
    }
    else {
        Start-Sleep -Seconds 3
    }
}

return @{ content = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes("Timed out waiting for join command.")) } | ConvertTo-Json -Compress