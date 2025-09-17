using module ./Invoke-RemoteSSH.psm1

$inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json

[string] $power_state = $inputJson.power_state
[string] $ip_address = $inputJson.ip_address
[string] $username = $inputJson.username
[string] $keyfile = $inputJson.keyfile

if ($power_state -ne "on") {
    return (Get-Response "Unknown")
}

[object] $versionData = Invoke-RemoteSSH `
    -Hostname $ip_address `
    -Username $username `
    -KeyFile $keyFile `
    -RawOutput `
    -Script "kubectl version -o json" | ConvertFrom-Json

[string] $kubeVersion = ($versionData.clientVersion.gitVersion -Replace "^v", "")

return (Get-Response $kubeVersion)
