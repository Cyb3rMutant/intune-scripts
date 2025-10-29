# Requires Microsoft Graph PowerShell SDK
# Install if needed: Install-Module Microsoft.Graph -Scope CurrentUser

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ---------- GUI ----------
$form = New-Object System.Windows.Forms.Form
$form.Text = "User Onboarding"
$form.Size = New-Object System.Drawing.Size(400,300)
$form.StartPosition = "CenterScreen"

$labelFirst = New-Object System.Windows.Forms.Label
$labelFirst.Text = "First Name:"
$labelFirst.Location = New-Object System.Drawing.Point(30,30)
$form.Controls.Add($labelFirst)

$textFirst = New-Object System.Windows.Forms.TextBox
$textFirst.Location = New-Object System.Drawing.Point(150,30)
$textFirst.Width = 200
$form.Controls.Add($textFirst)

$labelLast = New-Object System.Windows.Forms.Label
$labelLast.Text = "Last Name:"
$labelLast.Location = New-Object System.Drawing.Point(30,70)
$form.Controls.Add($labelLast)

$textLast = New-Object System.Windows.Forms.TextBox
$textLast.Location = New-Object System.Drawing.Point(150,70)
$textLast.Width = 200
$form.Controls.Add($textLast)

$buttonCreate = New-Object System.Windows.Forms.Button
$buttonCreate.Text = "Create User"
$buttonCreate.Location = New-Object System.Drawing.Point(150,120)
$form.Controls.Add($buttonCreate)

$outputBox = New-Object System.Windows.Forms.TextBox
$outputBox.Multiline = $true
$outputBox.Location = New-Object System.Drawing.Point(30,170)
$outputBox.Size = New-Object System.Drawing.Size(320,70)
$outputBox.ScrollBars = "Vertical"
$form.Controls.Add($outputBox)

# ---------- Event ----------
$buttonCreate.Add_Click({
    $FirstName = $textFirst.Text.Trim()
    $LastName = $textLast.Text.Trim()
    if (-not $FirstName -or -not $LastName) {
        [System.Windows.Forms.MessageBox]::Show("Please enter both first and last name.")
        return
    }

    $DisplayName = "$FirstName $LastName"
    $MailNickname = $FirstName.ToLower()
    $Domain = "x4hhr.onmicrosoft.com"  # <-- change this
    $UPN = "$MailNickname@$Domain"
    $TempPassword = "TempP@ssw0rd123!"

    $outputBox.AppendText("Connecting to Microsoft Graph...`r`n")
    Connect-MgGraph -Scopes "User.ReadWrite.All", "Directory.ReadWrite.All", "Organization.Read.All" | Out-Null

    $outputBox.AppendText("Creating user: $DisplayName ($UPN)...`r`n")

    try {
        New-MgUser -AccountEnabled `
            -DisplayName $DisplayName `
            -UserPrincipalName $UPN `
            -MailNickname $MailNickname `
            -PasswordProfile @{ forceChangePasswordNextSignIn = $true; password = $TempPassword } `
            -UsageLocation "GB"

        Start-Sleep -Seconds 3  # Give Entra time to replicate

        $User = Get-MgUser -UserId $UPN -ErrorAction Stop

        $Skus = Get-MgSubscribedSku | Select-Object SkuId, SkuPartNumber
        # should be SPB
        $LicenseSku = ($Skus | Where-Object { $_.SkuPartNumber -match "DEVELOPERPACK_E5" }).SkuId

        if ($LicenseSku) {
            Set-MgUserLicense -UserId $User.Id -AddLicenses @{ SkuId = $LicenseSku } -RemoveLicenses @()
            $outputBox.AppendText("License assigned: Microsoft 365 Business Premium`r`n")
        } else {
            $outputBox.AppendText("Could not find Business Premium license SKU.`r`n")
        }

        $outputBox.AppendText("User created successfully.`r`n")
        $outputBox.AppendText("UPN: $UPN`r`nTemporary Password: $TempPassword`r`n")

    } catch {
        $outputBox.AppendText("Error: $($_.Exception.Message)`r`n")
    }
})

# ---------- Show ----------
[void]$form.ShowDialog()