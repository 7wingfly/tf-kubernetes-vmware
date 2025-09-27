using module ./Invoke-RemoteSSH.psm1

$inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json

[string] $power_state = $inputJson.power_state
[string] $ip_address = $inputJson.ip_address
[string] $username = $inputJson.username
[string] $keyfile = $inputJson.keyfile

if ($power_state -ne "on") {
    return (Get-Response "Unknown")
}

[object] $kubeVersion = Invoke-RemoteSSH `
    -Hostname $ip_address `
    -Username $username `
    -KeyFile $keyFile `
    -RawOutput `
    -Script 'kubelet --version'

$kubeVersion = ($kubeVersion -match '[0-9]+\.[0-9]+\.[0-9]+') ? $Matches[0] : "Unknown"

return (Get-Response $kubeVersion)