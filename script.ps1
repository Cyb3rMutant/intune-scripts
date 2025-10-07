# Load Windows Forms
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Helper function: ensure required modules loaded
function Ensure-Module {
    param($Name)
    Write-Host "hello"
    if (-not (Get-Module -ListAvailable -Name $Name)) {
        Write-Host "Installing module $Name ..."
        Install-Module $Name -Force -Scope CurrentUser -AllowClobber
    } else {
        Write-Host "installed"
    }
    Import-Module $Name -ErrorAction Stop
}

# 1) Connect to Graph (interactive, will request scopes)
Write-Host "Connecting to Microsoft Graph..."
Ensure-Module -Name Microsoft.Graph
Ensure-Module -Name Microsoft.Graph.DeviceManagement

# Connect to Graph with the right scopes
Connect-MgGraph -Scopes "User.ReadWrite.All","Directory.AccessAsUser.All","DeviceManagementManagedDevices.ReadWrite.All", "DeviceManagementManagedDevices.PrivilegedOperations.All" -ErrorAction Stop

# Try to get tenant display name
$org = Get-MgOrganization -ErrorAction SilentlyContinue
$tenantName = if ($org.DisplayName) { $org.DisplayName } else { "Unknown Tenant" }

# Function: Offboard User
function Invoke-OffboardUser {
    param([string]$UserPrincipalName, [System.Windows.Forms.TextBox]$LogBox)

    try {
        # # Step 1: Disable account
        Update-MgUser -UserId $UserPrincipalName -AccountEnabled:$false
        $LogBox.AppendText("Disabled account in Entra ID.`r`n")

        # Step 2: Revoke sessions
        Revoke-MgUserSignInSession -UserId $UserPrincipalName
        $LogBox.AppendText("Revoked sign-in sessions and MFA tokens.`r`n")

        # Step 3: Remove licenses
        $user = Get-MgUser -UserId $UserPrincipalName -Property AssignedLicenses
        $licenseIds = $user.AssignedLicenses.SkuId
        if ($licenseIds.Count -gt 0) {
            Set-MgUserLicense -UserId $UserPrincipalName -RemoveLicenses $licenseIds -AddLicenses @()
            $LogBox.AppendText("Removed all licenses.`r`n")
        }
        else {
            $LogBox.AppendText("No licenses assigned to this user.`r`n")
        }

        # Step 4: Wipe assigned devices
        $LogBox.AppendText("Searching for devices assigned to user...`r`n")
        $devices = Get-MgDeviceManagementManagedDevice -Filter "userPrincipalName eq '$UserPrincipalName'" -ErrorAction SilentlyContinue

        if ($devices) {
            foreach ($device in $devices) {
                $deviceName = $device.DeviceName
                $deviceId   = $device.Id
                $LogBox.AppendText("Wiping device: $deviceName.`r`n")

                # Build the request body
                $body = @{
                    keepEnrollmentData = $false
                    keepUserData        = $false
                    useProtectedWipe    = $false
                }

                # Send POST request to Graph API
                Clear-MgDeviceManagementManagedDevice -ManagedDeviceId $deviceId -BodyParameter $body

                $LogBox.AppendText("Wipe action sent to $deviceName.`r`n")
            }
        } else {
            $LogBox.AppendText("No managed devices found for this user.`r`n")
        }

        $LogBox.AppendText("Offboarding complete for $UserPrincipalName`r`n")
    }
    catch {
        $LogBox.AppendText("Error: $($_.Exception.Message)`r`n")
    }
}

# ---------------- GUI ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = "Intune / Entra Offboarding Tool"
$form.Size = New-Object System.Drawing.Size(540,440)
$form.StartPosition = "CenterScreen"

# Tenant label (top)
$tenantLabel = New-Object System.Windows.Forms.Label
$TenantLabel.Text = "Connected Tenant: $tenantName"
$tenantLabel.Font = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
$tenantLabel.Location = New-Object System.Drawing.Point(10,10)
$tenantLabel.AutoSize = $true
$form.Controls.Add($tenantLabel)

# Label for email
$emailLabel = New-Object System.Windows.Forms.Label
$emailLabel.Text = "Enter User Email:"
$emailLabel.Location = New-Object System.Drawing.Point(10,50)
$form.Controls.Add($emailLabel)

# Textbox for UPN
$textBox = New-Object System.Windows.Forms.TextBox
$textBox.Location = New-Object System.Drawing.Point(180,45)
$textBox.Width = 320
$form.Controls.Add($textBox)

# Offboard button
$button = New-Object System.Windows.Forms.Button
$button.Text = "Offboard User"
$button.Location = New-Object System.Drawing.Point(10,85)
$button.Width = 120
$button.Add_Click({
    if ([string]::IsNullOrWhiteSpace($textBox.Text)) {
        [System.Windows.Forms.MessageBox]::Show("Please enter a user email.")
    } else {
        Invoke-OffboardUser -UserPrincipalName $textBox.Text -LogBox $logBox
    }
})
$form.Controls.Add($button)

# Log box
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ScrollBars = "Vertical"
$logBox.Location = New-Object System.Drawing.Point(10,130)
$logBox.Size = New-Object System.Drawing.Size(500,260)
$form.Controls.Add($logBox)

# Show form
[void]$form.ShowDialog()