using module ./Invoke-RemoteSSH.psm1

$inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json

[string] $power_state = $inputJson.power_state
[string] $ip_address = $inputJson.ip_address
[string] $username = $inputJson.username
[string] $keyfile = $inputJson.keyfile

if ($power_state -ne "on") {
    return (Get-Response "The VM is currently $power_state" -base64)
}

[string] $script = @'
#!/bin/bash
kubeconfigfile="$HOME/.kube/config"

if [[ -f $kubeconfigfile ]]; then
    cat $kubeconfigfile | base64 -w0
    exit 0
fi

exit 1
'@

return (Invoke-RemoteSSH -Hostname $ip_address -Username $username -KeyFile $keyFile -Script $script -Base64Errors)
