using module ./Invoke-RemoteSSH.psm1

$inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json

[string] $power_state = $inputJson.power_state
[string] $ip_address = $inputJson.ip_address
[string] $username = $inputJson.username
[string] $keyfile = $inputJson.keyfile
[string] $cert_ext = $inputJson.cert_ext

if ($power_state -ne "on") {
    return (Get-Response "Unavailable: The VM is currently $power_state" -Base64)
}

[string] $script = @"

#!/bin/bash

if [[ ! `$(kubectl get namespaces flux-system) ]]; then
    echo "Unavailable: Flux is not installed. Re-run Terraform Apply once Flux & Sealed Secrets have been installed." | base64 -w0
    exit 0
fi

if [[ ! `$(kubectl get deployment sealed-secrets-controller -n flux-system) ]]; then
    echo "Unavailable: Sealed Secrets is not yet installed. Re-run Terraform Apply once Sealed Secrets has been installed." | base64 -w0
    exit 0
fi

export cert_data=`$(kubectl get secret -n flux-system \
    -l sealedsecrets.bitnami.com/sealed-secrets-key=active \
    -o jsonpath='{.items[0].data.tls\.$cert_ext}')

if [[ `$? != 0 ]]; then
    echo "Unavailable: Sealed Secret certificate not found" | base64 -w0
    exit 0
fi

echo `$cert_data

exit 0
"@

return (Invoke-RemoteSSH -Hostname $ip_address -Username $username -KeyFile $keyFile -Script $script -Base64Errors)
