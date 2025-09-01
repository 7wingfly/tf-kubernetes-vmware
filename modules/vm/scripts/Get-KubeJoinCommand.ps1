$inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json

[string] $ip_address = $inputJson.ip_address;
[string] $username = $inputJson.username
[string] $keyfile = $inputJson.keyfile
[string] $filename = $inputJson.filename

if ([string]::IsNullOrEmpty($ip_address)) {
    return @{ content = "Unknown IP (VM may be turned off or not yet created)" } | ConvertTo-Json -Compress
}

[int] $timeoutMinutes = 20
[DateTime] $startTime = [datetime]::now

while ([datetime]::Now -lt $startTime.AddMinutes($timeoutMinutes)) {
    [string] $content = & ssh -o StrictHostKeyChecking=no -i $keyfile "$username@$ip_address" "cat '$filename'"    
    if ($LASTEXITCODE -eq 0 -and $content.StartsWith("kubeadm join")) {
        return @{ content = $content.trim() } | ConvertTo-Json -Compress
    }
    else {
        Write-Host "Waiting for 5 seconds."
        Start-Sleep -Seconds 5
    }
}

return @{ content = "Timed out waiting for join command file." } | ConvertTo-Json -Compress