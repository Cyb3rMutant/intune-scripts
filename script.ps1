# Load Windows Forms
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Connect-MgGraph -Scopes "User.ReadWrite.All", "Directory.AccessAsUser.All" -ErrorAction Stop

# Function: Offboard User
function Invoke-OffboardUser {
    param([string]$UserPrincipalName, [System.Windows.Forms.TextBox]$LogBox)

    try {
        # Step 1: Disable account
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

        $LogBox.AppendText("Offboarding complete for $UserPrincipalName`r`n")
    }
    catch {
        $LogBox.AppendText("Error: $($_.Exception.Message)`r`n")
    }
}

# ---------------- GUI ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = "Intune/Entra Offboarding"
$form.Size = New-Object System.Drawing.Size(500, 400)
$form.StartPosition = "CenterScreen"

# Label
$label = New-Object System.Windows.Forms.Label
$label.Text = "Enter User Email (UPN):"
$label.Location = New-Object System.Drawing.Point(10, 20)
$form.Controls.Add($label)

# Textbox for email
$textBox = New-Object System.Windows.Forms.TextBox
$textBox.Location = New-Object System.Drawing.Point(180, 15)
$textBox.Width = 280
$form.Controls.Add($textBox)

# Button
$button = New-Object System.Windows.Forms.Button
$button.Text = "Offboard User"
$button.Location = New-Object System.Drawing.Point(10, 60)
$button.Add_Click({
        if ([string]::IsNullOrWhiteSpace($textBox.Text)) {
            [System.Windows.Forms.MessageBox]::Show("Please enter a user email (UPN).")
        }
        else {
            Invoke-OffboardUser -UserPrincipalName $textBox.Text -LogBox $logBox
        }
    })
$form.Controls.Add($button)

# Log box
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ScrollBars = "Vertical"
$logBox.Location = New-Object System.Drawing.Point(10, 110)
$logBox.Size = New-Object System.Drawing.Size(450, 220)
$form.Controls.Add($logBox)

# Show form
[void]$form.ShowDialog()