using module ./Invoke-RemoteSSH.psm1

$inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json

[string] $power_state = $inputJson.power_state
[string] $ip_address = $inputJson.ip_address
[string] $username = $inputJson.username
[string] $keyfile = $inputJson.keyfile

if ($power_state -ne "on") {
    return (Get-Response "The VM is currently $power_state")
}

[string] $script = @'
#!/bin/bash
joincmdfile="/etc/kubernetes/kube_join"

if [[ -f $joincmdfile ]]; then
    cat $joincmdfile
else
    joincmd=$(kubeadm token create --print-join-command --ttl 0)
    if [[ $joincmd =~ ^kubeadm.join ]]; then
        echo $joincmd > $joincmdfile
        echo $joincmd
    fi
fi
'@

return (Invoke-RemoteSSH -Hostname $ip_address -Username $username -KeyFile $keyFile -Script $script -RegexTest "^kubeadm join")
