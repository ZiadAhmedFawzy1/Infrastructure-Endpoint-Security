# Corporate Infrastructure & Endpoint Security

This is the ticket I received today — November 27, 2026.

[![Ticket](https://img.shields.io/badge/Ticket-November%2027,%202026-blue)](https://ziadfawzy.atlassian.net/browse/KAN-4?atlOrigin=eyJpIjoiYWM0MDVkM2U2NWJkNDRjYzg3NWZmMjllZTJhOWQ4YzMiLCJwIjoiaiJ9)

## STEPS

![step done](https://img.shields.io/badge/Done-success)

**Objective:** Promote a Domain Controller named `DC` with static IP `192.168.1.2`.

---

* Configure the IP address to `192.168.1.2/24` using `ncpa.cpl`.
* Note: We are working on Class C.

![IP Configuration](screenshots/ip-config.png)

* Change the server name to `DC`.

![IP Configuration](screenshots/name-config.png)

![step done](https://img.shields.io/badge/Done-success)

**Objective:** Configure the forest/domain root as `zohdy.local`.

---

* Navigate through the following steps:

```text
Server Manager
└── Dashboard
    └── Add Roles and Features
        └── Active Directory Domain Services (AD DS)
            └── Install
                └── Promote this server to a domain controller
                    └── Add a new forest
                        └── Root domain name: zohdy.local
```

* Tools → Promote this server to a domain controller.

![alt text](screenshots/image.png)

* Choose your forest and domain functional levels. Set a complex password.

![alt text](screenshots/23.png)

* Select Next until `Install`.

## Windows PowerShell Script for AD DS Deployment

```powershell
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
```

### Execute

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
& "C:\main\patches\Import-ADUsers.ps1" # Write your path here
```

**Result:**

```text
Created: ziad fawzy | Username: zfawzy | OU: IT
Created: omar ahmed | Username: oahmed | OU: HR
Created: ali hassan | Username: ahassan | OU: Sales
Created: youssef mohamed | Username: ymohamed | OU: IT
Created: amr khaled | Username: akhaled | OU: HR
Created: karim adel | Username: kadel | OU: Sales
Created: mostafa samir | Username: msamir | OU: IT
Created: ahmed tarek | Username: atarek | OU: HR
Created: mahmoud ibrahim | Username: mibrahim | OU: Sales
Created: hassan fathy | Username: hfathy | OU: IT
Created: khaled nader | Username: knader | OU: HR
Created: seif ashraf | Username: sashraf | OU: Sales
Created: adam mostafa | Username: amostafa | OU: IT
Created: ali wael | Username: awael | OU: HR
Created: hany galal | Username: hgalal | OU: Sales
Created: mina adel | Username: madel | OU: IT
Created: yousra amr | Username: yamr | OU: HR
Created: mariam ahmed | Username: mahmed | OU: Sales
Created: nader samy | Username: nsamy | OU: IT
Created: nada khaled | Username: nkhaled | OU: HR
Created: farida tarek | Username: ftarek | OU: Sales
Created: ramy fawzy | Username: rfawzy | OU: IT
Created: sara hassan | Username: shassan | OU: HR
Created: mohamed adel | Username: madel01 | OU: Sales
Created: malak samir | Username: msamir01 | OU: IT
Created: nour ibrahim | Username: nibrahim | OU: HR
Created: khalil mostafa | Username: kmostafa | OU: Sales
Created: rana ashraf | Username: rashraf | OU: IT
Created: bassel nader | Username: bnader | OU: HR
Created: aya wael | Username: awael01 | OU: Sales
Created: tamer fathy | Username: tfathy | OU: IT
```

![step done](https://img.shields.io/badge/Done-success)

**Objective:** Create corresponding Security Groups (`HR-Group`, `Sales-Group`, `IT-Group`) and map the users accordingly.

---

```text
Server Manager
└── Tools
    └── Active Directory Users and Computers
        └── exam.local
            └── Right-click
                └── New
                    └── Group
                        ├── Group name
                        ├── Group scope
                        │   ├── Domain local
                        │   ├── Global
                        │   └── Universal
                        ├── Group type
                        │   ├── Security
                        │   └── Distribution
                        └── Click OK
```

#### Create Groups:

* HR-Group → HR_OU
* Sales-Group → Sales_OU
* IT-Group → IT_OU

![step done](https://img.shields.io/badge/Done-success)

**Objective:** Password & Account Lockout Policies (Domain-Wide).

---

GPO includes:

* Maximum password age: 90 days.
* Minimum password length: 4 characters (Complexity requirements: Disabled).
* Enforce password history: Remember last 2 passwords.
* Account lockout threshold: 5 invalid logon attempts.
* Account lockout duration: 60 minutes.

### Go to Open Group Policy Management

```text
Group Policy Management Editor
└── Default Domain Policy
    ├── Computer Configuration
    │   ├── Policies
    │   │   └── Windows Settings
    │   └── Administrative Templates
    └── User Configuration
        ├── Policies
        │   └── Windows Settings
        └── Administrative Templates
```

* Steps:

![alt text](screenshots/Group 30.png)

### Account Policy

![alt text](screenshots/image-4.png)

### Account Lockout Policy

![alt text](screenshots/image-5.png)

![step done](https://img.shields.io/badge/Done-success)

**Objective:** Desktop & UI Restrictions (GPO).

---

### All Domain Users: Enforce a Standardized Corporate Desktop Wallpaper

![alt text](screenshots/image-6.png)

* I don't know how to set the desktop wallpaper for all users, but please read this report.

[Deploying Desktop Wallpaper Using Group Policy](https://monitic.com/en/blog/deploying-desktop-wallpaper-using-group-policy/)

### Create the GPOs

![alt text](screenshots/image-7.png)

### It will apply on USERS

### Write the script to push local user automatically

> autoLocalUser.bat

```bat
net user {username} {Password} /add
net localgroup Administrator {username} /add
```

![alt text](screenshots/image-8.png)

![step done](https://img.shields.io/badge/check-blue)

**Objective:** Acceptance Criteria (Definition of Done).

```powershell
gpresult /user ZOHDY\{username} /h C:\{link_name}.html /f
start C:\{link_name}.html
```

```cmd
C:\Windows\system32>gpresult /user ZOHDY\zfawzy /h C:\gp_ziad.html /f
C:\Windows\system32>start C:\gp_ziad.html
C:\Windows\system32>gpresult /user ZOHDY\oahmed /h C:\gp_omar.html /f
C:\Windows\system32>start C:\gp_omar.html
```

![alt text](screenshots/image-9.png)

## Project Conclusion

<badge>COMPLETED</badge> <badge color="success">Active Directory Lab</badge>

### What I Accomplished

Successfully built and configured a Windows Server Active Directory environment, covering essential Domain Administration and Group Policy Management tasks.

Throughout this project, I worked on:

- **Active Directory Domain Services (AD DS):** Configured and promoted a Windows Server to a Domain Controller.
- **DNS Configuration:** Configured network settings and verified domain connectivity.
- **Organizational Units (OUs):** Designed a hierarchical structure to organize users and computers by department.
- **User Management:** Automated bulk user creation using PowerShell and CSV files.
- **Security Groups:** Created and organized groups for centralized access management.
- **Group Policy Management (GPO):** Explored policy configuration, desktop wallpaper deployment, and security filtering.
- **Domain Client Management:** Practiced joining client machines to the domain and managing domain accounts.

### Technical Skills Demonstrated

`Windows Server` `Active Directory` `DNS` `PowerShell` `GPO` `OU Management` `Group Policy` `Domain Administration`

### What I Learned

This lab helped me understand how enterprise environments manage identities, computers, permissions, and centralized policies.

More importantly, I learned that Active Directory administration is not just about creating users and joining computers to a domain; it is about designing a structured, secure, and manageable IT infrastructure.

### Future Improvements

- Implement advanced Group Policy configurations.
- Configure NTFS and Shared Folder permissions.
- Automate additional administrative tasks using PowerShell.
- Explore Active Directory security and delegation.
- Practice managing multiple Domain Controllers and replication.

---

### Final Thoughts

This project represents another step in my journey toward becoming a System Administrator.

**Learn by building. Break things. Troubleshoot. Understand. Improve.**

*Every lab is an opportunity to turn theoretical knowledge into practical experience.*

---

**Author:** Ziad Ahmed  
**Project:** Windows Server & Active Directory Administration Lab
