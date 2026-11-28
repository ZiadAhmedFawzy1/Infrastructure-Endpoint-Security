# Import-ADUsers.ps1
# Creates Active Directory users from a CSV file.
# Required CSV headers:
# id, firstName, lastName, Department, Position, Phone

Import-Module ActiveDirectory -ErrorAction Stop

$CsvPath = "C:\main\batches\b3\batch1.csv"
$DefaultPassword = ConvertTo-SecureString 'P@$$w0rd' -AsPlainText -Force

if (-not (Test-Path -LiteralPath $CsvPath)) {
    Write-Error "CSV file not found: $CsvPath`nPlace users.csv in the same folder as this script."
    exit 1
}

$Domain = Get-ADDomain
$DomainDN = $Domain.DistinguishedName
$DomainDNS = $Domain.DNSRoot

$Users = Import-Csv -LiteralPath $CsvPath

if (-not $Users -or $Users.Count -eq 0) {
    Write-Warning "The CSV file contains no user records."
    exit 0
}

$RequiredHeaders = @("firstName", "lastName", "Department", "Position", "Phone")
$ActualHeaders = (Get-Content -LiteralPath $CsvPath -TotalCount 1).Split(",") |
    ForEach-Object { $_.Trim().Trim('"') }

$MissingHeaders = $RequiredHeaders | Where-Object { $_ -notin $ActualHeaders }
if ($MissingHeaders) {
    Write-Error "Missing CSV column(s): $($MissingHeaders -join ', ')"
    exit 1
}

foreach ($User in $Users) {
    $FirstName = ([string]$User.firstName).Trim()
    $LastName  = ([string]$User.lastName).Trim()
    $Department = ([string]$User.Department).Trim()
    $Position = ([string]$User.Position).Trim()
    $Phone = ([string]$User.Phone).Trim()

    if ([string]::IsNullOrWhiteSpace($FirstName) -or
        [string]::IsNullOrWhiteSpace($LastName) -or
        [string]::IsNullOrWhiteSpace($Department)) {
        Write-Warning "Skipping row: firstName, lastName, and Department are required."
        continue
    }

    # Username = first letter of firstName + full lastName, all lowercase.
    # Remove characters that are not letters or numbers.
    $FirstInitial = $FirstName.Substring(0, 1)
    $CleanLastName = $LastName -replace '[^a-zA-Z0-9]', ''
    $BaseUsername = ($FirstInitial + $CleanLastName).ToLowerInvariant()

    if ([string]::IsNullOrWhiteSpace($BaseUsername)) {
        Write-Warning "Skipping ${FirstName} ${LastName}: could not generate a username."
        continue
    }

    # Find or create the department OU directly under the domain root.
    $EscapedDepartment = $Department.Replace("'", "''")
    $OU = Get-ADOrganizationalUnit -Filter "Name -eq '$EscapedDepartment'" `
        -SearchBase $DomainDN -SearchScope OneLevel -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $OU) {
        try {
            $OU = New-ADOrganizationalUnit -Name $Department -Path $DomainDN `
                -ProtectedFromAccidentalDeletion $true -PassThru -ErrorAction Stop
            Write-Host "Created OU: $Department" -ForegroundColor Cyan
        }
        catch {
            Write-Warning "Could not create/find OU '$Department'. $($_.Exception.Message)"
            continue
        }
    }

    # Use the base username if available; otherwise append 01, 02, 03, ...
    $Username = $BaseUsername
    $Suffix = 1

    while (Get-ADUser -Filter "SamAccountName -eq '$Username'" -ErrorAction SilentlyContinue) {
        $Username = "{0}{1:D2}" -f $BaseUsername, $Suffix
        $Suffix++
    }

    $DisplayName = "$FirstName $LastName"

    try {
        New-ADUser `
            -Name $DisplayName `
            -DisplayName $DisplayName `
            -GivenName $FirstName `
            -Surname $LastName `
            -SamAccountName $Username `
            -UserPrincipalName "$Username@$DomainDNS" `
            -Path $OU.DistinguishedName `
            -Description $Position `
            -OfficePhone $Phone `
            -AccountPassword $DefaultPassword `
            -Enabled $true `
            -ChangePasswordAtLogon $true `
            -ErrorAction Stop

        Write-Host "Created: $DisplayName | Username: $Username | OU: $Department" -ForegroundColor Green
    }
    catch {
        Write-Warning "Failed to create $DisplayName. $($_.Exception.Message)"
    }
}
