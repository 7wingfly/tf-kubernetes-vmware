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
    return @{ content = "The VM is currently $power_state" } | ConvertTo-Json -Compress
}

if ([string]::IsNullOrEmpty($ip_address)) {
    return @{ content = "Unknown IP (VM may be turned off or not yet created)" } | ConvertTo-Json -Compress
}

[int] $timeoutMinutes = 20
[DateTime] $startTime = [datetime]::now

[string] $script = @'
#!/bin/bash
joincmdfile="/tmp/kube_join"

if [[ -f $joincmdfile ]]; then
    cat $joincmdfile
else
    joincmd=$(kubeadm token create --print-join-command --ttl 0)
    if [[ $joincmd =~ ^kubeadm.join ]]; then
        echo $joincmd > $joincmdfile
        echo $joincmd
    fi
fi
'@ -replace "`r", ""

while ([datetime]::Now -lt $startTime.AddMinutes($timeoutMinutes)) {
    [string] $content = & ssh -o StrictHostKeyChecking=no -i $keyfile "$username@$ip_address" "$script"    
    if ($LASTEXITCODE -eq 0 -and $content -and $content.StartsWith("kubeadm join")) {
        return @{ content = $content.trim() } | ConvertTo-Json -Compress
    }
    else {
        Start-Sleep -Seconds 3
    }
}

return @{ content = "Timed out waiting for join command." } | ConvertTo-Json -Compress