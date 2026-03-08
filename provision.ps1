<#
.SYNOPSIS
    Provisions a new Piranha CMS client on Azure Container Apps.

.DESCRIPTION
    Creates a file share, mounts it to the Container Apps environment,
    and deploys a new container app from the shared piranha:latest image.

.PARAMETER Name
    Client name (lowercase, alphanumeric + hyphens). Used for the container
    app name, file share, and storage mount.

.EXAMPLE
    ./provision.ps1 emmaus
    ./provision.ps1 sweet-rolls
#>
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z][a-z0-9-]{1,30}$')]
    [string]$Name
)

$ErrorActionPreference = 'Stop'

# --- Configuration ---
$ResourceGroup    = 'rg-reallysmall-sites'
$Environment      = 'sites-env'
$Registry         = 'reallysmallsites.azurecr.io'
$Image            = "$Registry/piranha:latest"
$StorageAccount   = 'reallysmallstorage'
$StorageName      = "$Name-storage"

$az = 'C:\Program Files\Microsoft SDKs\Azure\CLI2\wbin\az.cmd'

Write-Host "`n=== Provisioning client: $Name ===" -ForegroundColor Cyan

# 1. Create file share
Write-Host "`n[1/4] Creating file share '$Name'..." -ForegroundColor Yellow
& $az storage share create `
    --name $Name `
    --account-name $StorageAccount `
    --only-show-errors `
    --output none
Write-Host "  Done." -ForegroundColor Green

# 2. Get storage key and mount to environment
Write-Host "`n[2/4] Mounting storage to environment..." -ForegroundColor Yellow
$storageKey = & $az storage account keys list `
    -n $StorageAccount -g $ResourceGroup `
    --query '[0].value' -o tsv

& $az containerapp env storage set `
    -n $Environment -g $ResourceGroup `
    --storage-name $StorageName `
    --azure-file-account-name $StorageAccount `
    --azure-file-share-name $Name `
    --azure-file-account-key $storageKey `
    --access-mode ReadWrite `
    --only-show-errors `
    --output none
Write-Host "  Done." -ForegroundColor Green

# 3. Create container app with volume mount
Write-Host "`n[3/4] Creating container app '$Name'..." -ForegroundColor Yellow

# Write temp YAML for the volume mount config
$yaml = @"
properties:
  template:
    containers:
    - image: $Image
      name: $Name
      resources:
        cpu: 0.5
        memory: 1Gi
      volumeMounts:
      - volumeName: $StorageName
        mountPath: /data
    volumes:
    - name: $StorageName
      storageName: $StorageName
      storageType: AzureFile
"@
$yamlPath = [System.IO.Path]::GetTempFileName() + '.yaml'
$yaml | Out-File -FilePath $yamlPath -Encoding utf8

& $az containerapp create `
    -n $Name -g $ResourceGroup `
    --environment $Environment `
    --image $Image `
    --registry-server $Registry `
    --target-port 8080 `
    --ingress external `
    --min-replicas 0 --max-replicas 1 `
    --cpu 0.5 --memory 1Gi `
    --only-show-errors `
    --output none

# Update with volume mount via YAML
& $az containerapp update `
    -n $Name -g $ResourceGroup `
    --yaml $yamlPath `
    --only-show-errors `
    --output none

Remove-Item $yamlPath -ErrorAction SilentlyContinue
Write-Host "  Done." -ForegroundColor Green

# 4. Get the URL
Write-Host "`n[4/4] Getting URL..." -ForegroundColor Yellow
$fqdn = & $az containerapp show `
    -n $Name -g $ResourceGroup `
    --query 'properties.configuration.ingress.fqdn' -o tsv

Write-Host "`n=== Client '$Name' is ready! ===" -ForegroundColor Cyan
Write-Host "  Site:    https://$fqdn/" -ForegroundColor White
Write-Host "  Manager: https://$fqdn/manager" -ForegroundColor White
Write-Host "  Login:   admin / password  (CHANGE IMMEDIATELY)" -ForegroundColor Red
Write-Host ""
