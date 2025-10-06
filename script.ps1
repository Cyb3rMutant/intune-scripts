# Helper function: ensure required modules loaded
function Ensure-Module {
    param($Name)
    if (-not (Get-Module -ListAvailable -Name $Name)) {
        Write-Host "Installing module $Name ..."
        Install-Module $Name -Force -Scope CurrentUser -AllowClobber
    }
    Import-Module $Name -ErrorAction Stop
}

# 1) Connect to Graph (interactive, will request scopes)
Write-Host "Connecting to Microsoft Graph..."
Ensure-Module -Name Microsoft.Graph

# Connect to Graph with the right scopes
Connect-MgGraph -Scopes "User.ReadWrite.All", "Directory.AccessAsUser.All"

# Specify the user principal name (email) or objectId
$userPrincipalName = "test1@x4hhr.onmicrosoft.com"


# --- Step 1: Disable the user in Entra ID ---
Update-MgUser -UserId $userPrincipalName -AccountEnabled:$false
Write-Output "User account disabled in Entra ID."

# --- Step 2: Revoke user sessions and MFA tokens ---
Revoke-MgUserSignInSession -UserId $userPrincipalName
Write-Output "User sign-in sessions and MFA refresh tokens revoked."

# --- Step 3: Remove assigned licenses ---
# Get the current licenses assigned to the user
$user = Get-MgUser -UserId $userPrincipalName -Property AssignedLicenses,AssignedPlans

$licenseIds = $user.AssignedLicenses.SkuId

if ($licenseIds.Count -gt 0) {
    Set-MgUserLicense -UserId $userPrincipalName -RemoveLicenses $licenseIds -AddLicenses @()
    Write-Output "Removed all assigned licenses from $userPrincipalName"
} else {
    Write-Output "No licenses found to remove for $userPrincipalName"
}