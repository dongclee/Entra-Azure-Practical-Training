#requires -Version 5.1
<#+
.SYNOPSIS
  Microsoft Entra ID + Azure Practical Training Demo Menu Launcher
.DESCRIPTION
  Customer-training launcher for tenant identity, MFA/Conditional Access, SSPR readiness,
  device registration/Entra join, PIM, application assignment, Key Vault, subscription/RBAC,
  and Cost Management demonstrations.

  Design principles:
  - Windows PowerShell 5.1 and PowerShell 7.x compatible
  - Existing state can be refreshed and reused in a later session
  - Destructive Conditional Access policy is created in report-only mode
  - No password or Key Vault secret is stored in the state file
  - Cleanup is explicit, previewed, and limited to resources created by this launcher

.NOTES
  Version : 2.5.9.2 Final
  Tenant  : 11111111-1111-1111-1111-111111111111
  Domain  : xxxxx.onmicrosoft.com
  Run as  : admin@xxxxx.onmicrosoft.com
#>

[CmdletBinding()]
param(
    [string]$TenantId = '11111111-1111-1111-1111-111111111111',
    [string]$SubscriptionId,
    [string]$Location = 'koreacentral',
    [string]$DemoPrefix = 'kt-entra-demo',
    [string]$UserDomain = 'xxxxx.onmicrosoft.com'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$Script:Version = '2.5.9.2-Final'
$Script:Root = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($Script:Root)) { $Script:Root = (Get-Location).Path }
$Script:StatePath = Join-Path $Script:Root 'KT-Entra-Demo-State.json'
$Script:LogPath = Join-Path $Script:Root ('KT-Entra-Demo-{0}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$Script:State = $null
$Script:AzureConnected = $false
$Script:GraphConnected = $false


<#
===============================================================================
GUI 검증 경로 가이드 (각 메뉴 실행 후 고객과 함께 확인)
===============================================================================
메뉴 1  사전 점검
  - 로컬 PowerShell 콘솔에서 모듈/버전/상태 파일 확인
  - GUI 변경 사항 없음

메뉴 2  Azure + Microsoft Graph 로그인
  - Azure Portal: portal.azure.com -> 우측 상단 계정 -> 디렉터리 전환
  - Azure Portal: 구독 -> 대상 구독 -> 개요
  - Entra Admin Center: entra.microsoft.com -> Entra ID -> 개요

메뉴 3  State Refresh
  - Azure Portal: 리소스 그룹 -> 스크립트가 표시한 Resource Group
  - Entra Admin Center: Entra ID -> 사용자 / 그룹 / 앱 등록 / 엔터프라이즈 앱
  - 이 메뉴는 기존 개체를 재검색하며 새 리소스를 만들지 않음

메뉴 4  테넌트, 계정, 구독, 라이선스
  - Entra Admin Center: Entra ID -> 개요
  - Entra Admin Center: Entra ID -> 라이선스 -> 모든 제품
  - Azure Portal: 구독 -> 대상 구독 -> 개요

메뉴 5  테스트 사용자 및 그룹
  - Entra Admin Center: Entra ID -> 사용자 -> 모든 사용자
  - Entra Admin Center: Entra ID -> 그룹 -> 모든 그룹
  - 검색어: kt-entra-demo 또는 KT Demo

메뉴 6  MFA + Conditional Access
  - Entra Admin Center: Entra ID -> 조건부 액세스 -> 정책
  - 정책명: kt-entra-demo-RequireMFA-ReportOnly-*
  - 정책 상태가 Report-only인지 반드시 확인
  - 검증: 조건부 액세스 -> 정책 -> What If
  - 결과: Entra ID -> 모니터링 및 상태 -> 로그인 로그 -> Conditional Access 탭

메뉴 7  SSPR
  - Entra Admin Center: Entra ID -> 암호 재설정 -> 속성
  - Entra Admin Center: Entra ID -> 암호 재설정 -> 인증 방법
  - 사용자 등록: Entra ID -> 보호 -> 인증 방법 -> 사용자 등록 세부 정보
  - 파일럿 그룹: Entra ID -> 그룹 -> 모든 그룹 -> kt-entra-demo-SSPR-*

메뉴 8  Windows 11 Azure IaaS VM
  - Azure Portal: 리소스 그룹 -> kt-entra-demo-rg-* -> win11entra01
  - VM -> 확장 + 애플리케이션 -> AADLoginForWindows
  - VM -> 액세스 제어(IAM) -> 역할 할당
  - VM -> 네트워킹 -> 네트워크 설정
  - VM 내부 확인: 설정 -> 계정 -> 회사 또는 학교 액세스, dsregcmd /status

메뉴 9  디바이스 등록/조인 상태
  - Entra Admin Center: Entra ID -> 디바이스 -> 모든 디바이스
  - 열에서 Join type, 소유자, MDM, 준수 상태 확인
  - 디바이스 수는 포털에 즉시 반영되지 않을 수 있음

메뉴 10 PIM
  - Entra Admin Center: ID Governance -> Privileged Identity Management
  - Microsoft Entra 역할 -> 할당 -> Eligible assignments
  - 역할: User Administrator, 사용자: KT Demo PIM Operator
  - 사용자 활성화: My roles -> Microsoft Entra roles -> Eligible assignments

메뉴 11 App 등록 및 역할 할당
  - Entra Admin Center: Entra ID -> 앱 등록 -> 모든 애플리케이션
  - 앱 -> 앱 역할에서 Training App User 확인
  - Entra ID -> 엔터프라이즈 앱 -> 모든 애플리케이션
  - 앱 -> 속성 -> Assignment required가 Yes인지 확인
  - 앱 -> 사용자 및 그룹 -> Allowed 사용자만 존재하는지 확인

메뉴 12 App 접근 ALLOW/DENY 비교
  - Entra Admin Center: Entra ID -> 엔터프라이즈 앱 -> 대상 앱 -> 사용자 및 그룹
  - Allowed 사용자는 Training App User 배정, Denied 사용자는 미배정

메뉴 13 Key Vault
  - Azure Portal: 리소스 그룹 -> kt-entra-demo-rg-* -> Key Vault
  - Key Vault -> 개체 -> 비밀 -> training-secret
  - Key Vault -> 액세스 제어(IAM) -> 역할 할당
  - 비밀 값 자체를 화면/로그에 노출하지 말고 이름, 버전, 날짜만 설명

메뉴 14 구독 및 Azure RBAC
  - Azure Portal: 구독 -> 대상 구독 -> 액세스 제어(IAM) -> 역할 할당
  - Azure Portal: 리소스 그룹 -> kt-entra-demo-rg-* -> 액세스 제어(IAM)
  - Entra 역할과 Azure RBAC 역할은 서로 다른 권한 체계임을 비교

메뉴 15 Cost Management
  - Azure Portal: 구독 -> 대상 구독 -> Cost Management -> 비용 분석
  - Azure Portal: 구독 -> 대상 구독 -> Cost Management -> 예산
  - 예산명: kt-entra-demo-budget-*

메뉴 89 Cleanup Preview
  - 삭제 전 Azure Portal과 Entra Admin Center에서 표시된 대상 이름/ID 교차 확인
  - 실제 삭제 없음

메뉴 90 전체 정리
  - Azure Portal: 리소스 그룹에서 kt-entra-demo-rg-* 삭제 확인
  - Entra Admin Center: 사용자, 그룹, 앱 등록, 엔터프라이즈 앱, 조건부 액세스 확인
  - Entra 삭제 사용자/그룹은 Deleted users/Deleted groups에 보존될 수 있음
  - Azure Activity log 및 Entra Audit logs에서 삭제 작업 확인 가능
===============================================================================
#>

function Write-DemoLog {
    param([string]$Message,[ValidateSet('INFO','OK','WARN','ERROR','DEMO')][string]$Level='INFO')
    $line = '[{0}] [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'),$Level,$Message
    $color = switch ($Level) { 'OK' {'Green'} 'WARN' {'Yellow'} 'ERROR' {'Red'} 'DEMO' {'Cyan'} default {'Gray'} }
    Write-Host $line -ForegroundColor $color
    Add-Content -LiteralPath $Script:LogPath -Value $line -Encoding UTF8
}
function Show-Title {
    param([string]$Title,[string]$Narration)
    Clear-Host
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
    Write-Host (' {0}' -f $Title) -ForegroundColor Cyan
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
    if ($Narration) { Write-Host $Narration -ForegroundColor White; Write-Host '' }
}
function Pause-Demo { param([string]$Message='고객 설명이 끝나면 Enter 키를 누르세요.') [void](Read-Host $Message) }
function Confirm-Action { param([string]$Prompt) return ((Read-Host "$Prompt (YES 입력)") -ceq 'YES') }
function Get-PlainPassword {
    param([string]$Prompt)
    $s = Read-Host $Prompt -AsSecureString
    $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}
function Save-State {
    $Script:State.Updated = (Get-Date).ToString('o')
    $Script:State | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $Script:StatePath -Encoding UTF8
    Write-DemoLog "상태 저장: $Script:StatePath" 'OK'
}
function Initialize-State {
    if (Test-Path -LiteralPath $Script:StatePath) {
        $Script:State = Get-Content -LiteralPath $Script:StatePath -Raw | ConvertFrom-Json
        Write-DemoLog '기존 상태 파일을 불러왔습니다.' 'OK'
    } else {
        $stamp = Get-Date -Format 'MMddHHmm'
        $Script:State = [pscustomobject]@{
            Version=$Script:Version; Created=(Get-Date).ToString('o'); Updated=$null
            TenantId=$TenantId; SubscriptionId=$SubscriptionId; Location=$Location
            Prefix=$DemoPrefix; Stamp=$stamp; ResourceGroup="$DemoPrefix-rg-$stamp"
            GroupIds=[pscustomobject]@{}; UserIds=[pscustomobject]@{}
            App=[pscustomobject]@{ ApplicationId=$null; ServicePrincipalId=$null; AppRoleId=$null; AppId=$null; DisplayName=$null; WebAppName=$null; AppServicePlanName=$null; WebAppUrl=$null; AdminConsentUrl=$null }
            ConditionalAccessPolicyId=$null; PIM=[pscustomobject]@{ AssignmentId=$null; RoleDefinitionId=$null; PrincipalId=$null }
            BudgetName="$DemoPrefix-budget-$stamp"; VmName='win11entra01'; KeyVaultName=$null; UserVmNames=[pscustomobject]@{allow='win11allow';deny='win11deny';pim='win11pim'}; SharedNetwork=[pscustomobject]@{VNetName='vnet-entra-demo';SubnetName='snet-win11';AddressPrefix='10.77.0.0/16';SubnetPrefix='10.77.1.0/24';NsgName='nsg-win11-demo'}
        }
        Save-State
    }
}
function Update-StateSchema {
 $changed=$false
 if($null -eq $Script:State.PSObject.Properties['UserVmNames']){Add-Member -InputObject $Script:State -NotePropertyName UserVmNames -NotePropertyValue ([pscustomobject]@{allow='win11allow';deny='win11deny';pim='win11pim'}) -Force;$changed=$true}
 if($null -eq $Script:State.PSObject.Properties['SharedNetwork']){Add-Member -InputObject $Script:State -NotePropertyName SharedNetwork -NotePropertyValue ([pscustomobject]@{VNetName='vnet-entra-demo';SubnetName='snet-win11';AddressPrefix='10.77.0.0/16';SubnetPrefix='10.77.1.0/24';NsgName='nsg-win11-demo'}) -Force;$changed=$true}
 if($null -eq $Script:State.App.PSObject.Properties['AppId']){Add-Member -InputObject $Script:State.App -NotePropertyName AppId -NotePropertyValue $null -Force;$changed=$true}
 if($null -eq $Script:State.App.PSObject.Properties['DisplayName']){Add-Member -InputObject $Script:State.App -NotePropertyName DisplayName -NotePropertyValue $null -Force;$changed=$true}
 foreach($n in 'WebAppName','AppServicePlanName','WebAppUrl','AdminConsentUrl'){if($null -eq $Script:State.App.PSObject.Properties[$n]){Add-Member -InputObject $Script:State.App -NotePropertyName $n -NotePropertyValue $null -Force;$changed=$true}}
 if($changed){Save-State}
}
function Show-EvidenceGuide {
 param([string]$Menu)
 Write-Host "`n[성공/실패 로그 UI 확인 가이드]" -ForegroundColor Cyan
 switch($Menu){
 '5'{Write-Host 'Entra Admin Center -> Entra ID -> Monitoring and health -> Audit logs; Category=UserManagement/GroupManagement; Activity=Add user/Add group/Add member; Status=Success/Failure'}
 '6'{Write-Host 'Entra Admin Center -> Entra ID -> Monitoring and health -> Sign-in logs -> 사용자 선택 -> Conditional Access 탭; Policy=kt-entra-demo-RequireMFA-ReportOnly-*; Result=Success/Failure/Report-only'}
 '7'{Write-Host 'Azure Portal -> Resource groups -> 데모 RG -> vnet-entra-demo -> Subnets -> snet-win11; Connected devices에서 VM NIC 3개 확인';Write-Host 'Azure Portal -> Resource groups -> 데모 RG -> Activity log; Operation=Create or Update Virtual Machine/Virtual Network/Network Interface/VM Extension/Role assignment; Status=Succeeded/Failed';Write-Host '각 VM -> Networking -> Network settings에서 동일 Virtual network/subnet 확인; Extensions + applications -> AADLoginForWindows; IAM -> Virtual Machine User Login'}
 '8'{Write-Host 'Entra Admin Center -> Entra ID -> Monitoring and health -> Audit logs; Service=Self-service Password Management; Category=UserManagement; Activity=Self-service password reset/Reset password; Status=Success/Failure';Write-Host 'Entra ID -> Protection -> Authentication methods -> Registration and reset events; User/Method/Status 필터'}
 '9'{Write-Host 'Entra Admin Center -> Entra ID -> Devices -> All devices; 검색=win11allow, win11deny, win11pim; Join type=Microsoft Entra joined';Write-Host 'Azure Portal -> 각 VM -> Networking -> Network settings; Virtual network=vnet-entra-demo, Subnet=snet-win11 확인';Write-Host 'Azure Portal -> 각 VM -> Extensions + applications -> AADLoginForWindows; VM 내부 dsregcmd /status에서 AzureAdJoined=YES 및 DeviceId 확인'}
 '10'{Write-Host 'Entra Admin Center -> ID Governance -> Privileged Identity Management -> Microsoft Entra roles -> Audit history; Activity/Status/User 필터'}
 '11'{Write-Host 'Entra ID -> Monitoring and health -> Audit logs; Service=Core Directory; Activity=Add application/Add service principal/Add app role assignment; Status 필터'}
 '12'{Write-Host 'Entra ID -> Enterprise applications -> 대상 앱 -> Users and groups; Allowed 사용자 배정 확인; Sign-in logs에서 Application/User/Status 필터'}
 '13'{Write-Host 'Azure Portal -> Key Vault -> Activity log; Operation=Create vault/Set secret/Role assignment; Status 필터. Key Vault -> Monitoring -> Diagnostic settings는 데이터 평면 로그용'}
 '14'{Write-Host 'Azure Portal -> Subscription 또는 Resource group -> Activity log; Operation=Create role assignment; Status 필터. IAM -> Check access'}
 '15'{Write-Host 'Azure Portal -> Subscription -> Cost Management -> Budgets 및 Cost analysis; Subscription -> Activity log에서 Create/Update budget와 Status 필터'}
 '90'{Write-Host 'Azure Portal -> Subscription/Resource group -> Activity log; Operation=Delete Resource Group; Entra ID -> Audit logs에서 Delete user/group/application/CA policy와 Status 필터'}
 }
}
function Test-IsAdministrator {
    # Windows PowerShell 5.1에는 $PSVersionTable.Platform 속성이 없습니다.
    # StrictMode 환경에서 존재하지 않는 속성을 직접 읽으면 메뉴 1이 중단되므로,
    # 속성 존재 여부를 먼저 확인하고 Windows 여부를 안전하게 판정합니다.
    $platformProperty = $PSVersionTable.PSObject.Properties['Platform']
    if ($null -ne $platformProperty -and $platformProperty.Value -eq 'Unix') { return $false }
    if (-not ('Security.Principal.WindowsIdentity' -as [type])) { return $false }
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($id)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    catch {
        Write-DemoLog "로컬 관리자 여부 확인 실패: $($_.Exception.Message)" 'WARN'
        return $false
    }
}
function Ensure-Module {
    param([Parameter(Mandatory)][string]$Name,[string]$MinimumVersion)
    $m = Get-Module -ListAvailable -Name $Name | Sort-Object Version -Descending | Select-Object -First 1
    if ($m -and ((-not $MinimumVersion) -or ($m.Version -ge [version]$MinimumVersion))) {
        Write-DemoLog "$Name $($m.Version) 확인" 'OK'; return
    }
    Write-DemoLog "$Name 모듈 설치가 필요합니다." 'WARN'
    if (-not (Confirm-Action "현재 사용자 범위에 $Name 모듈을 설치하시겠습니까?")) { throw "$Name 모듈이 필요합니다." }
    if ((Get-PSRepository -Name PSGallery).InstallationPolicy -ne 'Trusted') { Write-DemoLog 'PSGallery 신뢰 확인 프롬프트가 나타날 수 있습니다.' 'INFO' }
    Install-Module -Name $Name -Scope CurrentUser -Force -AllowClobber -MinimumVersion $MinimumVersion
}
function Invoke-Graph {
    param([Parameter(Mandatory)][ValidateSet('GET','POST','PATCH','DELETE')][string]$Method,[Parameter(Mandatory)][string]$Uri,$Body)
    $p=@{Method=$Method;Uri=$Uri;ErrorAction='Stop'}
    if ($null -ne $Body) { $p.Body=($Body | ConvertTo-Json -Depth 20 -Compress); $p.ContentType='application/json' }
    Invoke-MgGraphRequest @p
}
function Connect-DemoServices {
    Show-Title '메뉴 2. Azure 및 Microsoft Graph 로그인' '같은 테넌트 컨텍스트인지 검증하고, 이후 모든 메뉴가 이 연결을 재사용합니다.'
    Ensure-Module Az.Accounts 3.0.0
    Ensure-Module Microsoft.Graph.Authentication 2.0.0
    Import-Module Az.Accounts -ErrorAction Stop
    $az = Connect-AzAccount -Tenant $TenantId
    if ($SubscriptionId) { Set-AzContext -Tenant $TenantId -SubscriptionId $SubscriptionId | Out-Null }
    else {
        [array]$subs=@(Get-AzSubscription -TenantId $TenantId|Where-Object {$_.State -eq 'Enabled'})
        if($subs.Count -eq 0){throw '사용 가능한 Enabled Azure 구독이 없습니다.'}
        if($subs.Count -eq 1){Set-AzContext -Tenant $TenantId -SubscriptionId $subs[0].Id|Out-Null;Write-DemoLog ("단일 구독 자동 선택: {0} [{1}]" -f $subs[0].Name,$subs[0].Id) 'OK'}
        else{$subs|Format-Table Name,Id,State;$selected=Read-Host '사용할 Subscription ID';if(-not($subs.Id -contains $selected)){throw 'Enabled 구독 목록에 없는 Subscription ID입니다.'};Set-AzContext -Tenant $TenantId -SubscriptionId $selected|Out-Null}
    }
    $ctx=Get-AzContext
    if ($ctx.Tenant.Id -ne $TenantId) { throw '로그인된 Azure 테넌트가 데모 테넌트와 다릅니다.' }
    $Script:State.SubscriptionId=$ctx.Subscription.Id
    $scopes=@('User.ReadWrite.All','Group.ReadWrite.All','Application.ReadWrite.All','AppRoleAssignment.ReadWrite.All','Directory.Read.All','Policy.ReadWrite.ConditionalAccess','RoleManagement.ReadWrite.Directory','AuditLog.Read.All','Organization.Read.All')
    Connect-MgGraph -TenantId $TenantId -Scopes $scopes -ContextScope Process -NoWelcome
    $mg=Get-MgContext
    if ($mg.TenantId -ne $TenantId) { throw 'Graph 로그인 테넌트가 올바르지 않습니다.' }
    $Script:AzureConnected=$true; $Script:GraphConnected=$true; Save-State
    Write-DemoLog "Azure: $($ctx.Account.Id) / $($ctx.Subscription.Name)" 'OK'
    Write-DemoLog "Graph: $($mg.Account) / Tenant $($mg.TenantId)" 'OK'
    Pause-Demo
}
function Assert-Azure { if (-not (Get-AzContext -ErrorAction SilentlyContinue)) { throw '먼저 메뉴 2를 실행하세요.' } }
function Assert-Graph { if (-not (Get-MgContext -ErrorAction SilentlyContinue)) { throw '먼저 메뉴 2를 실행하세요.' } }

function Show-Prerequisites {
    Show-Title '메뉴 1. 사전 점검' 'PowerShell, 로컬 관리자 여부, 모듈, 테넌트/도메인 및 상태 파일을 확인합니다.'
    Write-DemoLog "PowerShell $($PSVersionTable.PSVersion) / $($PSVersionTable.PSEdition)" 'INFO'
    Write-DemoLog "로컬 관리자: $(Test-IsAdministrator)" 'INFO'
    Write-DemoLog "Tenant ID: $TenantId" 'INFO'
    Write-DemoLog "사용자 도메인: $UserDomain" 'INFO'
    Write-DemoLog "상태 파일: $Script:StatePath" 'INFO'
    foreach($n in 'Az.Accounts','Az.Resources','Az.Compute','Az.Network','Az.KeyVault','Microsoft.Graph.Authentication') {
        $m=Get-Module -ListAvailable $n | Sort-Object Version -Descending | Select-Object -First 1
        if($m){Write-DemoLog "$n $($m.Version)" 'OK'}else{Write-DemoLog "$n 미설치" 'WARN'}
    }
    Write-Host '\n필수 라이선스/권한 유의사항:' -ForegroundColor Yellow
    Write-Host ' - Conditional Access: Entra ID P1 이상, 정책은 report-only로 생성'
    Write-Host ' - PIM: Entra ID P2 또는 Entra ID Governance'
    Write-Host ' - SSPR: 범위/기능에 따라 라이선스 확인, 실제 정책 적용은 포털 단계 포함'
    Write-Host ' - Windows 11 VM 및 Key Vault는 Azure 사용 요금 발생'
    Pause-Demo
}
function Refresh-State {
    Assert-Graph
    Show-Title '메뉴 3. State Refresh' '이전 실행에서 만든 데모 개체를 이름 기반으로 다시 검색하여 상태 파일을 복구합니다.'
    $groups=Invoke-Graph GET "/v1.0/groups?`$filter=startsWith(displayName,'$($Script:State.Prefix)')&`$select=id,displayName" $null
    foreach($g in $groups.value){Add-Member -InputObject $Script:State.GroupIds -NotePropertyName ($g.displayName -replace '[^A-Za-z0-9]','_') -NotePropertyValue $g.id -Force}
    $users=Invoke-Graph GET "/v1.0/users?`$filter=startsWith(displayName,'KT Demo')&`$select=id,displayName,userPrincipalName" $null
    foreach($u in $users.value){if($u.userPrincipalName -like "*$($Script:State.Stamp)*") { Add-Member -InputObject $Script:State.UserIds -NotePropertyName (($u.userPrincipalName.Split('@')[0]) -replace '[^A-Za-z0-9]','_') -NotePropertyValue $u.id -Force }}
    $apps=Invoke-Graph GET "/v1.0/applications?`$filter=startsWith(displayName,'$($Script:State.Prefix)')&`$select=id,appId,displayName,appRoles" $null
    [array]$appResults=@($apps.value);if($appResults.Count -gt 0){$a=$appResults[0];$Script:State.App.ApplicationId=$a.id;if($Script:State.App.PSObject.Properties['AppId']){$Script:State.App.AppId=$a.appId};if($Script:State.App.PSObject.Properties['DisplayName']){$Script:State.App.DisplayName=$a.displayName};$Script:State.App.AppRoleId=($a.appRoles|Select-Object -First 1).id
      $sp=Invoke-Graph GET "/v1.0/servicePrincipals?`$filter=appId eq '$($a.appId)'&`$select=id" $null; if($sp.value){$Script:State.App.ServicePrincipalId=$sp.value[0].id}}
    Save-State; Write-DemoLog 'State refresh 완료' 'OK'; Pause-Demo
}
function Show-TenantOverview {
 Assert-Graph;Assert-Azure
 Show-Title '메뉴 4. Entra ID, 테넌트, 계정, 구독 및 라이선스 관계' '테넌트, 도메인, 라이선스 및 Azure 구독 관계를 실제 값으로 설명합니다.'
 $org=Invoke-Graph GET '/v1.0/organization?$select=id,displayName,verifiedDomains' $null;[array]$orgs=@($org.value);if($orgs.Count -eq 0){throw '테넌트 조직 정보가 없습니다.'};$o=$orgs[0]
 $skus=Invoke-Graph GET '/v1.0/subscribedSkus?$select=skuPartNumber,consumedUnits,prepaidUnits,capabilityStatus' $null;[array]$skuResults=@($skus.value);$ctx=Get-AzContext
 Write-Host '[1] Microsoft Entra Tenant' -ForegroundColor Cyan;Write-Host ('  Tenant Name : {0}' -f [string]$o.displayName);Write-Host ('  Tenant ID   : {0}' -f [string]$o.id)
 Write-Host "`n[2] Verified Domains" -ForegroundColor Cyan
 [array]$domainRows=@(foreach($d in @($o.verifiedDomains)){[pscustomobject]@{Domain=[string]$d.name;IsDefault=[bool]$d.isDefault;IsInitial=[bool]$d.isInitial;Type=[string]$d.type}})
 if($domainRows.Count){$domainRows|Sort-Object @{Expression='IsDefault';Descending=$true},Domain|Format-Table Domain,IsDefault,IsInitial,Type -AutoSize}else{Write-Host '확인된 도메인이 없습니다.' -ForegroundColor Yellow}
 Write-Host "`n[3] Azure Subscription" -ForegroundColor Cyan;Write-Host ('  Subscription Name : {0}' -f $ctx.Subscription.Name);Write-Host ('  Subscription ID   : {0}' -f $ctx.Subscription.Id);Write-Host ('  Azure Tenant ID   : {0}' -f $ctx.Tenant.Id)
 Write-Host "`n[4] Microsoft Entra / Microsoft 365 License Inventory" -ForegroundColor Cyan
 [array]$licenseRows=@(foreach($sku in $skuResults){$p=0;$a=0;if($sku.prepaidUnits -and $null -ne $sku.prepaidUnits.enabled){$p=[int]$sku.prepaidUnits.enabled};if($null -ne $sku.consumedUnits){$a=[int]$sku.consumedUnits};[pscustomobject]@{SkuPartNumber=[string]$sku.skuPartNumber;Status=[string]$sku.capabilityStatus;Purchased=$p;Assigned=$a;Available=[math]::Max(0,$p-$a)}})
 if($licenseRows.Count){$licenseRows|Sort-Object SkuPartNumber|Format-Table SkuPartNumber,Status,Purchased,Assigned,Available -AutoSize}else{Write-Host '구독된 SKU가 반환되지 않았습니다.' -ForegroundColor Yellow}
 Write-Host "`n[5] 고객 설명: Entra Tenant는 Identity 경계, Subscription은 Azure 리소스/비용 경계이며 Entra Role과 Azure RBAC는 별도입니다." -ForegroundColor Yellow
 Write-Host "`n[6] UI: Entra ID -> Overview / Custom domain names / Licenses -> All products; Azure Portal -> Subscriptions -> Overview / IAM" -ForegroundColor Cyan
 if([string]$ctx.Tenant.Id -eq [string]$o.id){Write-DemoLog 'Graph Tenant와 Azure Subscription Tenant가 일치합니다.' 'OK'}else{Write-DemoLog 'Graph Tenant와 Azure Subscription Tenant가 다릅니다.' 'WARN'}
 Pause-Demo
}
function New-DemoIdentities {
    Assert-Graph
    Show-Title '메뉴 5. 테스트 사용자 3명 및 데모 그룹 생성' 'App 접근 허용/거부, CA, SSPR, PIM 실습에 사용할 격리된 개체를 생성합니다.'
    $plain=Get-PlainPassword '세 테스트 사용자에게 설정할 공통 임시 암호 입력 (상태 파일에 저장되지 않음)'
    $groupNames=@("$DemoPrefix-CA-$($Script:State.Stamp)","$DemoPrefix-SSPR-$($Script:State.Stamp)","$DemoPrefix-AppUsers-$($Script:State.Stamp)")
    foreach($name in $groupNames){
        $body=@{displayName=$name;mailEnabled=$false;mailNickname=($name -replace '[^A-Za-z0-9]','');securityEnabled=$true}
        $g=Invoke-Graph POST '/v1.0/groups' $body
        Add-Member -InputObject $Script:State.GroupIds -NotePropertyName ($name -replace '[^A-Za-z0-9]','_') -NotePropertyValue $g.id -Force
        Write-DemoLog "그룹 생성: $name" 'OK'
    }
    $defs=@(@{Key='allow';Name='KT Demo App Allowed'},@{Key='deny';Name='KT Demo App Denied'},@{Key='pim';Name='KT Demo PIM Operator'})
    Write-Host '생성 대상: Allow 1명, Deny 1명, PIM Operator 1명' -ForegroundColor Cyan
    foreach($d in $defs){
        $upn="$DemoPrefix-$($d.Key)-$($Script:State.Stamp)@$UserDomain"
        $body=@{accountEnabled=$true;displayName=$d.Name;mailNickname=($upn.Split('@')[0]);userPrincipalName=$upn;passwordProfile=@{forceChangePasswordNextSignIn=$true;password=$plain};usageLocation='KR'}
        $u=Invoke-Graph POST '/v1.0/users' $body
        Add-Member -InputObject $Script:State.UserIds -NotePropertyName $d.Key -NotePropertyValue $u.id -Force
        Write-DemoLog "사용자 생성: $upn" 'OK'
    }
    $appGroup=$Script:State.GroupIds.PSObject.Properties | Where-Object Name -like '*AppUsers*' | Select-Object -First 1
    $caGroup=$Script:State.GroupIds.PSObject.Properties | Where-Object Name -like '*CA*' | Select-Object -First 1
    $ssprGroup=$Script:State.GroupIds.PSObject.Properties | Where-Object Name -like '*SSPR*' | Select-Object -First 1
    foreach($gid in @($appGroup.Value,$caGroup.Value,$ssprGroup.Value)){Invoke-Graph POST "/v1.0/groups/$gid/members/`$ref" @{'@odata.id'="https://graph.microsoft.com/v1.0/directoryObjects/$($Script:State.UserIds.allow)"}|Out-Null}
    Save-State
    Write-Host '\n중요: 라이선스는 자동 할당하지 않았습니다. 고객 테넌트의 실제 SKU와 가용 수량을 확인한 뒤 그룹 기반 라이선싱 또는 포털로 할당하세요.' -ForegroundColor Yellow
    Show-EvidenceGuide '5';Pause-Demo
}
function New-ConditionalAccessDemo {
    Assert-Graph
    Show-Title '메뉴 6. MFA 및 조건부 액세스' '테스트 그룹만 대상으로 모든 클라우드 앱에 MFA를 요구하는 정책을 report-only로 만듭니다.'
    $ca=$Script:State.GroupIds.PSObject.Properties|Where-Object Name -like '*CA*'|Select-Object -First 1
    if(-not $ca){throw '먼저 메뉴 5를 실행하세요.'}
    $body=@{displayName="$DemoPrefix-RequireMFA-ReportOnly-$($Script:State.Stamp)";state='enabledForReportingButNotEnforced';conditions=@{users=@{includeGroups=@($ca.Value);excludeUsers=@()};applications=@{includeApplications=@('All')};clientAppTypes=@('all')};grantControls=@{operator='OR';builtInControls=@('mfa')}}
    $p=Invoke-Graph POST '/v1.0/identity/conditionalAccess/policies' $body
    $Script:State.ConditionalAccessPolicyId=$p.id;Save-State
    Write-DemoLog "CA 정책 생성: $($p.displayName) / report-only" 'OK'
    Write-Host 'Break-glass 계정 제외, What If 검증, report-only 로그 확인 후에만 운영 전환해야 합니다.' -ForegroundColor Yellow
    Show-EvidenceGuide '6';Pause-Demo
}
function New-ThreeUserWindows11VmDemo {
 Assert-Azure;Assert-Graph
 Show-Title '메뉴 7. 데모 사용자 3명용 Windows 11 VM 생성' 'VM 3대를 동일 VNet/Subnet에 만들고 AADLoginForWindows 확장과 VM User Login 역할을 배정합니다.'
 Ensure-Module Az.Resources 7.0.0;Ensure-Module Az.Compute 7.0.0;Ensure-Module Az.Network 7.0.0
 Import-Module Az.Resources,Az.Compute,Az.Network -ErrorAction Stop
 foreach($k in 'allow','deny','pim'){if(-not $Script:State.UserIds.$k){throw '먼저 메뉴 5를 실행하세요.'}}
 $rg=$Script:State.ResourceGroup
 if(-not(Get-AzResourceGroup -Name $rg -ErrorAction SilentlyContinue)){New-AzResourceGroup -Name $rg -Location $Location|Out-Null}

 $net=$Script:State.SharedNetwork
 Write-DemoLog ("공유 네트워크 준비: {0}/{1} [{2}]" -f $net.VNetName,$net.SubnetName,$net.SubnetPrefix) 'DEMO'
 $nsg=Get-AzNetworkSecurityGroup -ResourceGroupName $rg -Name $net.NsgName -ErrorAction SilentlyContinue
 if(-not $nsg){
   $rdpRule=New-AzNetworkSecurityRuleConfig -Name 'Allow-RDP-Demo' -Description 'Demo only. Restrict source in production.' -Access Allow -Protocol Tcp -Direction Inbound -Priority 1000 -SourceAddressPrefix '*' -SourcePortRange '*' -DestinationAddressPrefix '*' -DestinationPortRange 3389
   $nsg=New-AzNetworkSecurityGroup -ResourceGroupName $rg -Location $Location -Name $net.NsgName -SecurityRules $rdpRule
 }
 $vnet=Get-AzVirtualNetwork -ResourceGroupName $rg -Name $net.VNetName -ErrorAction SilentlyContinue
 if(-not $vnet){
   $subnetConfig=New-AzVirtualNetworkSubnetConfig -Name $net.SubnetName -AddressPrefix $net.SubnetPrefix -NetworkSecurityGroup $nsg
   $vnet=New-AzVirtualNetwork -ResourceGroupName $rg -Location $Location -Name $net.VNetName -AddressPrefix $net.AddressPrefix -Subnet $subnetConfig
 } else {
   $subnet=Get-AzVirtualNetworkSubnetConfig -Name $net.SubnetName -VirtualNetwork $vnet -ErrorAction SilentlyContinue
   if(-not $subnet){Add-AzVirtualNetworkSubnetConfig -Name $net.SubnetName -AddressPrefix $net.SubnetPrefix -VirtualNetwork $vnet -NetworkSecurityGroup $nsg|Out-Null;$vnet|Set-AzVirtualNetwork|Out-Null;$vnet=Get-AzVirtualNetwork -ResourceGroupName $rg -Name $net.VNetName}
 }
 $subnet=Get-AzVirtualNetworkSubnetConfig -Name $net.SubnetName -VirtualNetwork $vnet
 Write-DemoLog ("공유 VNet/Subnet 준비 완료: {0} / {1}" -f $vnet.Name,$subnet.Name) 'OK'

 $admin=Read-Host '세 VM 공통 로컬 관리자 이름';$cred=Get-Credential -UserName $admin -Message '로컬 비상 관리자 암호'
 $img=Get-AzVMImageSku -Location $Location -PublisherName MicrosoftWindowsDesktop -Offer windows-11|Where-Object Skus -match '^win11-.*-pro$'|Sort-Object Skus -Descending|Select-Object -First 1
 if(-not $img){throw 'Windows 11 Pro 이미지를 찾지 못했습니다.'}
 foreach($k in 'allow','deny','pim'){
   $vmName=$Script:State.UserVmNames.$k;$userId=$Script:State.UserIds.$k
   $u=Invoke-Graph GET "/v1.0/users/${userId}?`$select=displayName,userPrincipalName" $null
   Write-DemoLog ("처리: {0} -> {1}" -f $u.userPrincipalName,$vmName) 'DEMO'
   $vm=Get-AzVM -ResourceGroupName $rg -Name $vmName -ErrorAction SilentlyContinue
   if(-not $vm){
     $pipName="$vmName-pip";$nicName="$vmName-nic";$ipConfigName="$vmName-ipconfig"
     $pip=Get-AzPublicIpAddress -ResourceGroupName $rg -Name $pipName -ErrorAction SilentlyContinue
     if(-not $pip){$pip=New-AzPublicIpAddress -ResourceGroupName $rg -Location $Location -Name $pipName -AllocationMethod Static -Sku Standard}
     $nic=Get-AzNetworkInterface -ResourceGroupName $rg -Name $nicName -ErrorAction SilentlyContinue
     if(-not $nic){$nic=New-AzNetworkInterface -ResourceGroupName $rg -Location $Location -Name $nicName -IpConfigurationName $ipConfigName -SubnetId $subnet.Id -PublicIpAddressId $pip.Id}
     $vmConfig=New-AzVMConfig -VMName $vmName -VMSize 'Standard_D2s_v5'
     $vmConfig=Set-AzVMOperatingSystem -VM $vmConfig -Windows -ComputerName $vmName -Credential $cred -ProvisionVMAgent -EnableAutoUpdate
     $vmConfig=Set-AzVMSourceImage -VM $vmConfig -PublisherName MicrosoftWindowsDesktop -Offer windows-11 -Skus $img.Skus -Version latest
     $vmConfig=Add-AzVMNetworkInterface -VM $vmConfig -Id $nic.Id -Primary
     New-AzVM -ResourceGroupName $rg -Location $Location -VM $vmConfig|Out-Null
   }
   $actualVm=Get-AzVM -ResourceGroupName $rg -Name $vmName
   $actualNic=Get-AzNetworkInterface -ResourceGroupName $rg|Where-Object {$_.VirtualMachine.Id -eq $actualVm.Id}|Select-Object -First 1
   if(-not $actualNic){throw "VM $vmName NIC를 찾지 못했습니다."}
   $actualSubnetId=$actualNic.IpConfigurations[0].Subnet.Id
   if($actualSubnetId -ne $subnet.Id){throw "VM $vmName 이 공유 Subnet에 연결되지 않았습니다. 기존 VM을 메뉴 90으로 삭제한 후 다시 실행하세요."}
   Set-AzVMExtension -ResourceGroupName $rg -VMName $vmName -Name AADLoginForWindows -Publisher Microsoft.Azure.ActiveDirectory -ExtensionType AADLoginForWindows -TypeHandlerVersion 2.1 -Location $Location|Out-Null
   New-AzRoleAssignment -ObjectId $userId -RoleDefinitionName 'Virtual Machine User Login' -Scope $actualVm.Id -ErrorAction SilentlyContinue|Out-Null
   Write-DemoLog ("완료: {0} / VNet={1} / Subnet={2}" -f $vmName,$vnet.Name,$subnet.Name) 'OK'
 }
 Save-State
 Write-Host "`n공유 네트워크: $($net.VNetName) / $($net.SubnetName) / $($net.SubnetPrefix)" -ForegroundColor Cyan
 Write-Host '주의: 데모 편의를 위해 공용 IP와 RDP 규칙을 사용합니다. 운영에서는 Bastion/JIT/제한된 Source IP를 사용하세요.' -ForegroundColor Yellow
 Show-EvidenceGuide '7';Pause-Demo
}
function Show-SSPRDemo {
    Assert-Graph
    Show-Title '메뉴 7. SSPR 구성 및 사용자 문의 대응' 'SSPR 파일럿 그룹, 인증 방법 등록 상태, 헬프데스크 확인 절차를 시연합니다.'
    $sspr=$Script:State.GroupIds.PSObject.Properties|Where-Object Name -like '*SSPR*'|Select-Object -First 1
    if(-not $sspr){throw '먼저 메뉴 5를 실행하세요.'}
    Write-Host "SSPR Pilot Group Object ID: $($sspr.Value)" -ForegroundColor Cyan
    try {
      $report=Invoke-Graph GET '/v1.0/reports/authenticationMethods/userRegistrationDetails?$top=20' $null
      $report.value | Select-Object userPrincipalName,isMfaRegistered,isSsprRegistered,isSsprEnabled,isPasswordlessCapable | Format-Table -AutoSize
    } catch { Write-DemoLog "등록 보고서 조회 불가: $($_.Exception.Message)" 'WARN' }
    Write-Host '\n포털 실습: Entra admin center -> Protection -> Password reset -> Properties에서 Selected를 선택하고 위 그룹을 지정합니다.' -ForegroundColor Yellow
    Write-Host '문의 대응: 계정 활성화 → 라이선스 → SSPR 범위 → 인증 방법 등록 → 감사/로그인 로그 순으로 확인합니다.'
    Start-Process 'https://entra.microsoft.com/' -ErrorAction SilentlyContinue
    Show-EvidenceGuide '8'
    Pause-Demo
}
function New-Windows11VmDemo {
    Assert-Azure
    Show-Title '메뉴 8. Windows 11 Azure IaaS VM 및 Entra 로그인 준비' 'Windows 11 VM 생성 후 AADLoginForWindows 확장을 설치합니다. Hybrid Join은 포함하지 않습니다.'
    Ensure-Module Az.Resources 7.0.0; Ensure-Module Az.Compute 7.0.0; Ensure-Module Az.Network 7.0.0
    Import-Module Az.Resources,Az.Compute,Az.Network -ErrorAction Stop
    $rg=$Script:State.ResourceGroup
    if(-not(Get-AzResourceGroup -Name $rg -ErrorAction SilentlyContinue)){New-AzResourceGroup -Name $rg -Location $Location|Out-Null}
    $vm=Get-AzVM -ResourceGroupName $rg -Name $Script:State.VmName -ErrorAction SilentlyContinue
    if($vm){Write-DemoLog '기존 VM을 재사용합니다.' 'OK';Pause-Demo;return}
    $admin=Read-Host 'VM 로컬 관리자 이름 (admin/localadmin 제외)'
    $cred=Get-Credential -UserName $admin -Message 'VM 로컬 관리자 암호 입력'
    $img=Get-AzVMImageSku -Location $Location -PublisherName MicrosoftWindowsDesktop -Offer windows-11 | Where-Object Skus -match '^win11-.*-pro$' | Sort-Object Skus -Descending | Select-Object -First 1
    if(-not $img){throw '이 지역에서 Windows 11 Pro 이미지를 찾지 못했습니다. Location을 변경하세요.'}
    Write-DemoLog "선택 이미지 SKU: $($img.Skus)" 'INFO'
    New-AzVm -ResourceGroupName $rg -Name $Script:State.VmName -Location $Location -Image "MicrosoftWindowsDesktop:windows-11:$($img.Skus):latest" -Size Standard_D2s_v5 -Credential $cred -PublicIpAddressName "$($Script:State.VmName)-pip" -OpenPorts 3389 | Out-Null
    Set-AzVMExtension -ResourceGroupName $rg -VMName $Script:State.VmName -Name AADLoginForWindows -Publisher Microsoft.Azure.ActiveDirectory -ExtensionType AADLoginForWindows -TypeHandlerVersion 2.1 -Location $Location | Out-Null
    $me=(Get-AzContext).Account.Id
    New-AzRoleAssignment -SignInName $me -RoleDefinitionName 'Virtual Machine Administrator Login' -ResourceGroupName $rg -ErrorAction SilentlyContinue | Out-Null
    Save-State
    Write-DemoLog 'Windows 11 VM 및 Entra 로그인 확장 생성 완료' 'OK'
    Write-Host '교육 포인트: Azure VM의 Entra 로그인 확장과 Windows 설정의 Access work or school 등록/조인 상태를 dsregcmd /status로 비교합니다.' -ForegroundColor Yellow
    Write-Host '주의: 공용 RDP는 데모 편의를 위한 구성입니다. 운영에서는 Bastion/JIT/제한된 NSG를 사용하세요.' -ForegroundColor Yellow
    Pause-Demo
}
function Show-DeviceStatus {
 Assert-Graph;Assert-Azure
 Show-Title '메뉴 9. 디바이스 등록/조인 상태 조회' 'Graph 응답을 명시적 객체로 변환하고, 데모 VM 3대를 이름별로 교차 검증합니다.'
 $uri='/v1.0/devices?$top=999&$select=id,deviceId,displayName,operatingSystem,operatingSystemVersion,trustType,accountEnabled,approximateLastSignInDateTime,registrationDateTime'
 $r=Invoke-Graph GET $uri $null;[array]$all=@($r.value)
 $rows=foreach($x in $all){[pscustomobject]@{DisplayName=[string]$x.displayName;OS=[string]$x.operatingSystem;JoinType=[string]$x.trustType;Enabled=[bool]$x.accountEnabled;DeviceId=[string]$x.deviceId;Registered=$x.registrationDateTime;LastSignIn=$x.approximateLastSignInDateTime}}
 Write-Host '[A] Microsoft Entra에 등록된 전체 디바이스' -ForegroundColor Cyan
 if(@($rows).Count){$rows|Sort-Object DisplayName|Format-Table DisplayName,OS,JoinType,Enabled,DeviceId,Registered,LastSignIn -AutoSize}else{Write-DemoLog 'Graph가 디바이스를 반환하지 않았습니다.' 'WARN'}
 Write-Host "`n[B] 이 Launcher가 생성한 VM 3대 교차 검증" -ForegroundColor Cyan
 # Windows PowerShell 5.1 Parser는 foreach 문 바로 뒤의 파이프를 빈 파이프 요소로 해석할 수 있습니다.
 # 따라서 foreach 결과를 먼저 배열 변수에 저장한 후 Format-Table로 전달합니다.
 [array]$vmVerificationRows = @(
   foreach($name in 'win11allow','win11deny','win11pim'){
     $vm=Get-AzVM -ResourceGroupName $Script:State.ResourceGroup -Name $name -Status -ErrorAction SilentlyContinue
     [array]$device=@($rows|Where-Object {$_.DisplayName -ieq $name}|Select-Object -First 1)
     $ext=Get-AzVMExtension -ResourceGroupName $Script:State.ResourceGroup -VMName $name -Name AADLoginForWindows -Status -ErrorAction SilentlyContinue
     $nic=$null;$vnetName='N/A';$subnetName='N/A'
     if($vm){
       # Resource Group 전체 NIC를 훑으면 Private Endpoint NIC에는 VirtualMachine.Id가 없어
       # Windows PowerShell 5.1 + StrictMode에서 속성 오류가 발생할 수 있습니다.
       # 따라서 VM 리소스가 참조하는 NIC Resource ID를 직접 사용합니다.
       $vmResource=Get-AzVM -ResourceGroupName $Script:State.ResourceGroup -Name $name -ErrorAction SilentlyContinue
       if($vmResource -and $null -ne $vmResource.PSObject.Properties['NetworkProfile'] -and $null -ne $vmResource.NetworkProfile){
         [array]$vmNicReferences=@($vmResource.NetworkProfile.NetworkInterfaces)
         if($vmNicReferences.Count -gt 0){
           $primaryNicReference=$vmNicReferences|Where-Object {$null -ne $_.PSObject.Properties['Primary'] -and $_.Primary -eq $true}|Select-Object -First 1
           if($null -eq $primaryNicReference){$primaryNicReference=$vmNicReferences[0]}
           if($null -ne $primaryNicReference -and $null -ne $primaryNicReference.PSObject.Properties['Id'] -and -not [string]::IsNullOrWhiteSpace([string]$primaryNicReference.Id)){
             $nic=Get-AzNetworkInterface -ResourceId ([string]$primaryNicReference.Id) -ErrorAction SilentlyContinue
           }
         }
       }
     }
     if($nic -and $null -ne $nic.PSObject.Properties['IpConfigurations']){
       [array]$ipConfigurations=@($nic.IpConfigurations)
       if($ipConfigurations.Count -gt 0){
         $ipConfiguration=$ipConfigurations[0]
         if($null -ne $ipConfiguration -and $null -ne $ipConfiguration.PSObject.Properties['Subnet'] -and $null -ne $ipConfiguration.Subnet -and $null -ne $ipConfiguration.Subnet.PSObject.Properties['Id']){
           $subnetId=[string]$ipConfiguration.Subnet.Id
           if(-not [string]::IsNullOrWhiteSpace($subnetId)){
             $parts=$subnetId -split '/'
             $vnetIndex=[array]::IndexOf($parts,'virtualNetworks')
             $subnetIndex=[array]::IndexOf($parts,'subnets')
             if($vnetIndex -ge 0 -and ($vnetIndex+1) -lt $parts.Count){$vnetName=$parts[$vnetIndex+1]}
             if($subnetIndex -ge 0 -and ($subnetIndex+1) -lt $parts.Count){$subnetName=$parts[$subnetIndex+1]}
           }
         }
       }
     }
     [pscustomobject]@{
       VM=$name
       AzureVM=if($vm){'Found'}else{'Missing'}
       PowerState=if($vm){($vm.Statuses|Where-Object Code -like 'PowerState/*'|Select-Object -First 1).DisplayStatus}else{'N/A'}
       VNet=$vnetName
       Subnet=$subnetName
       AADLoginExtension=if($ext){$ext.ProvisioningState}else{'Missing'}
       EntraDevice=if($device.Count -gt 0){'Found'}else{'Not yet found'}
       JoinType=if($device.Count -gt 0){$device[0].JoinType}else{'N/A'}
       DeviceId=if($device.Count -gt 0){$device[0].DeviceId}else{'N/A'}
     }
   }
 )
 $vmVerificationRows | Format-Table -AutoSize
 Write-Host '참고: Key Vault Private Endpoint NIC는 VM NIC 검증 대상에서 자동 제외됩니다.' -ForegroundColor DarkGray
 Write-Host "`n주의: Azure VM 리소스 이름과 Windows 컴퓨터 이름은 다를 수 있으며 Windows 이름은 15자로 제한됩니다. 현재 이름은 모두 15자 이하입니다." -ForegroundColor Yellow
 Write-Host '세 행의 VNet은 vnet-entra-demo, Subnet은 snet-win11로 동일해야 합니다.' -ForegroundColor Yellow
 Write-Host 'Graph/Portal 반영 지연이 있으면 VM 내부 dsregcmd /status의 AzureAdJoined=YES, DeviceId를 최종 근거로 사용하세요.' -ForegroundColor Yellow
 Show-EvidenceGuide '9';Pause-Demo
}
function New-PimDemo {
 Assert-Graph
 Show-Title '메뉴 10. PIM 기반 관리자 권한 관리' '기존 Eligible/Pending 상태를 안전하게 조회하고, 없을 때만 User Administrator 8시간 Eligible 요청을 생성합니다.'
 if(-not $Script:State.UserIds.pim){throw 'PIM 사용자 ID가 없습니다. 메뉴 2와 메뉴 3을 먼저 실행하세요.'}
 $principalId=[string]$Script:State.UserIds.pim
 $mg=Get-MgContext
 [array]$scopes=@($mg.Scopes)
 if(($scopes-notcontains'RoleManagement.ReadWrite.Directory')-and($scopes-notcontains'RoleEligibilitySchedule.ReadWrite.Directory')){
   throw 'PIM 쓰기 Graph Scope가 없습니다. 메뉴 2에서 RoleManagement.ReadWrite.Directory 동의를 완료하세요.'
 }
 $defs=Invoke-Graph GET "/v1.0/roleManagement/directory/roleDefinitions?`$filter=displayName eq 'User Administrator'" $null
 [array]$roleDefs=@($defs.value)
 if($roleDefs.Count-eq0){throw 'User Administrator 역할 정의를 찾지 못했습니다.'}
 $rid=[string]$roleDefs[0].id
 $user=Invoke-Graph GET "/v1.0/users/${principalId}?`$select=id,displayName,userPrincipalName" $null
 Write-DemoLog ("PIM 대상: {0} / {1}"-f$user.userPrincipalName,$principalId) 'INFO'
 Write-DemoLog ("역할: User Administrator / {0}"-f$rid) 'INFO'

 # 1. 이미 활성 상태로 직접 할당된 Directory Role Assignment를 먼저 확인합니다.
 # RoleAssignmentExists는 Eligible Schedule이 아니라 active unifiedRoleAssignment가 존재할 때도 반환됩니다.
 try{$activeResponse=Invoke-Graph GET '/v1.0/roleManagement/directory/roleAssignments' $null}
 catch{
   $detail=[string]$_.Exception.Message
   try{if($null-ne$_.ErrorDetails-and-not[string]::IsNullOrWhiteSpace([string]$_.ErrorDetails.Message)){$detail=[string]$_.ErrorDetails.Message}}catch{}
   throw "활성 Directory Role Assignment 목록 조회 실패: $detail"
 }
 $activeAssignment=$null
 foreach($item in @($activeResponse.value)){
   if($null-eq$item){continue}
   $itemPrincipal=if($null-ne$item.PSObject.Properties['principalId']){[string]$item.principalId}else{''}
   $itemRole=if($null-ne$item.PSObject.Properties['roleDefinitionId']){[string]$item.roleDefinitionId}else{''}
   $itemScope=if($null-ne$item.PSObject.Properties['directoryScopeId']){[string]$item.directoryScopeId}else{'/'}
   if($itemPrincipal-eq$principalId-and$itemRole-eq$rid-and([string]::IsNullOrWhiteSpace($itemScope)-or$itemScope-eq'/')){$activeAssignment=$item;break}
 }
 if($null-ne$activeAssignment){
   $activeId=if($null-ne$activeAssignment.PSObject.Properties['id']){[string]$activeAssignment.id}else{'N/A'}
   $Script:State.PIM.AssignmentId=$activeId;$Script:State.PIM.RoleDefinitionId=$rid;$Script:State.PIM.PrincipalId=$principalId;Save-State
   Write-DemoLog 'User Administrator 역할이 이미 Active로 직접 할당되어 있습니다. 기존 역할을 재사용하며 Eligible 요청을 만들지 않습니다.' 'OK'
   Write-Host ("Assignment Type : Active direct assignment`nAssignment ID   : {0}`nRole            : User Administrator`nScope           : /"-f$activeId) -ForegroundColor Cyan
   Write-Host '[고객 설명] 현재 사용자는 Eligible이 아니라 이미 Active 관리자입니다. PIM Eligible 데모가 필요하면 기존 Active 할당을 제거한 후 메뉴 10을 실행해야 합니다.' -ForegroundColor Yellow
   Show-EvidenceGuide '10';Pause-Demo;return
 }

 # 2. Eligible Schedule 목록 조회. 복합 OData 필터를 사용하지 않습니다.
 try{$scheduleResponse=Invoke-Graph GET '/v1.0/roleManagement/directory/roleEligibilitySchedules' $null}
 catch{
   $detail=[string]$_.Exception.Message
   try{if($null-ne$_.ErrorDetails-and-not[string]::IsNullOrWhiteSpace([string]$_.ErrorDetails.Message)){$detail=[string]$_.ErrorDetails.Message}}catch{}
   throw "PIM Eligible Schedule 목록 조회 실패: $detail"
 }
 [array]$matchedSchedules=@()
 foreach($item in @($scheduleResponse.value)){
   if($null-eq$item){continue}
   $itemPrincipal=if($null-ne$item.PSObject.Properties['principalId']){[string]$item.principalId}else{''}
   $itemRole=if($null-ne$item.PSObject.Properties['roleDefinitionId']){[string]$item.roleDefinitionId}else{''}
   $itemScope=if($null-ne$item.PSObject.Properties['directoryScopeId']){[string]$item.directoryScopeId}else{'/'}
   if($itemPrincipal-eq$principalId-and$itemRole-eq$rid-and([string]::IsNullOrWhiteSpace($itemScope)-or$itemScope-eq'/')){$matchedSchedules+=,$item}
 }
 $now=(Get-Date).ToUniversalTime()
 $existingSchedule=$null
 foreach($item in $matchedSchedules){
   $statusValue=if($null-ne$item.PSObject.Properties['status']){[string]$item.status}else{''}
   $endValue=if($null-ne$item.PSObject.Properties['endDateTime']){$item.endDateTime}else{$null}
   $validStatus=([string]::IsNullOrWhiteSpace($statusValue)-or$statusValue-in@('Provisioned','Granted','ScheduleCreated'))
   $validEnd=$true
   if($null-ne$endValue-and-not[string]::IsNullOrWhiteSpace([string]$endValue)){try{$validEnd=([datetime]$endValue).ToUniversalTime()-gt$now}catch{$validEnd=$true}}
   if($validStatus-and$validEnd){$existingSchedule=$item;break}
 }
 if($null-ne$existingSchedule){
   $scheduleId=if($null-ne$existingSchedule.PSObject.Properties['id']){[string]$existingSchedule.id}else{'N/A'}
   $scheduleStatus=if($null-ne$existingSchedule.PSObject.Properties['status']){[string]$existingSchedule.status}else{'Provisioned/Property not returned'}
   $scheduleStart=if($null-ne$existingSchedule.PSObject.Properties['startDateTime']){[string]$existingSchedule.startDateTime}else{'Property not returned'}
   $scheduleEnd=if($null-ne$existingSchedule.PSObject.Properties['endDateTime']){[string]$existingSchedule.endDateTime}else{'NoExpiration or Property not returned'}
   $Script:State.PIM.AssignmentId=$scheduleId;$Script:State.PIM.RoleDefinitionId=$rid;$Script:State.PIM.PrincipalId=$principalId;Save-State
   Write-DemoLog '기존 User Administrator Eligible assignment를 재사용합니다. 중복 요청을 보내지 않았습니다.' 'OK'
   Write-Host ("Schedule ID : {0}`nStatus      : {1}`nStart       : {2}`nEnd         : {3}"-f$scheduleId,$scheduleStatus,$scheduleStart,$scheduleEnd) -ForegroundColor Cyan
   Show-EvidenceGuide '10';Pause-Demo;return
 }

 # 3. 처리 중인 Request 목록 조회. 모든 선택적 속성을 안전하게 읽습니다.
 try{$requestResponse=Invoke-Graph GET '/v1.0/roleManagement/directory/roleEligibilityScheduleRequests' $null}
 catch{
   $detail=[string]$_.Exception.Message
   try{if($null-ne$_.ErrorDetails-and-not[string]::IsNullOrWhiteSpace([string]$_.ErrorDetails.Message)){$detail=[string]$_.ErrorDetails.Message}}catch{}
   throw "PIM Eligible Request 목록 조회 실패: $detail"
 }
 $pendingRequest=$null
 foreach($item in @($requestResponse.value)){
   if($null-eq$item){continue}
   $itemPrincipal=if($null-ne$item.PSObject.Properties['principalId']){[string]$item.principalId}else{''}
   $itemRole=if($null-ne$item.PSObject.Properties['roleDefinitionId']){[string]$item.roleDefinitionId}else{''}
   $itemScope=if($null-ne$item.PSObject.Properties['directoryScopeId']){[string]$item.directoryScopeId}else{'/'}
   $itemAction=if($null-ne$item.PSObject.Properties['action']){[string]$item.action}else{''}
   $itemStatus=if($null-ne$item.PSObject.Properties['status']){[string]$item.status}else{''}
   if($itemPrincipal-eq$principalId-and$itemRole-eq$rid-and([string]::IsNullOrWhiteSpace($itemScope)-or$itemScope-eq'/')-and$itemAction-eq'adminAssign'-and$itemStatus-in@('PendingApproval','PendingAdminDecision','PendingProvisioning','Granted','Provisioned','ScheduleCreated')){$pendingRequest=$item;break}
 }
 if($null-ne$pendingRequest){
   $pendingId=if($null-ne$pendingRequest.PSObject.Properties['id']){[string]$pendingRequest.id}else{'N/A'}
   $pendingStatus=if($null-ne$pendingRequest.PSObject.Properties['status']){[string]$pendingRequest.status}else{'Property not returned'}
   $Script:State.PIM.AssignmentId=$pendingId;$Script:State.PIM.RoleDefinitionId=$rid;$Script:State.PIM.PrincipalId=$principalId;Save-State
   Write-DemoLog ("동일 PIM 요청을 재사용합니다. Request ID={0}, Status={1}"-f$pendingId,$pendingStatus) 'OK'
   Show-EvidenceGuide '10';Pause-Demo;return
 }

 # 4. Active/Schedule/Request가 모두 없을 때만 신규 adminAssign 요청을 생성합니다.
 $start=(Get-Date).ToUniversalTime().AddMinutes(2).ToString('yyyy-MM-ddTHH:mm:ssZ')
 $body=@{action='adminAssign';justification='KT Entra practical training demo';roleDefinitionId=$rid;directoryScopeId='/';principalId=$principalId;scheduleInfo=@{startDateTime=$start;expiration=@{type='afterDuration';duration='PT8H'}}}
 try{$r=Invoke-Graph POST '/v1.0/roleManagement/directory/roleEligibilityScheduleRequests' $body}
 catch{
   $detail=[string]$_.Exception.Message
   try{if($null-ne$_.ErrorDetails-and-not[string]::IsNullOrWhiteSpace([string]$_.ErrorDetails.Message)){$detail=[string]$_.ErrorDetails.Message}}catch{}
   if($detail-match'RoleAssignmentExists|Role assignment already exists'){
     Write-DemoLog 'Microsoft Graph가 RoleAssignmentExists를 반환했습니다. 기존 User Administrator 역할이 존재하므로 성공으로 처리합니다.' 'OK'
     $existingId='Existing active role assignment'
     try{
       $recheck=Invoke-Graph GET '/v1.0/roleManagement/directory/roleAssignments' $null
       foreach($item in @($recheck.value)){
         if($null-eq$item){continue}
         $p=if($null-ne$item.PSObject.Properties['principalId']){[string]$item.principalId}else{''}
         $rdef=if($null-ne$item.PSObject.Properties['roleDefinitionId']){[string]$item.roleDefinitionId}else{''}
         if($p-eq$principalId-and$rdef-eq$rid){$existingId=if($null-ne$item.PSObject.Properties['id']){[string]$item.id}else{'Existing assignment'};break}
       }
     }catch{$existingId='Existing assignment / recheck unavailable'}
     if([string]::IsNullOrWhiteSpace([string]$existingId)){$existingId='Existing assignment'}
     $Script:State.PIM.AssignmentId=$existingId;$Script:State.PIM.RoleDefinitionId=$rid;$Script:State.PIM.PrincipalId=$principalId;Save-State
     Write-Host '기존 Active Role Assignment를 재사용합니다. 신규 Eligible 요청은 생성하지 않았습니다.' -ForegroundColor Yellow
     Show-EvidenceGuide '10';Pause-Demo;return
   }
   Write-DemoLog ("PIM Graph 요청 실패 상세: {0}"-f$detail) 'ERROR'
   Write-Host '로그인 계정의 Privileged Role Administrator 역할, Graph 동의, PIM 라이선스를 확인하세요.' -ForegroundColor Yellow
   throw
 }
 $requestId=if($null-ne$r.PSObject.Properties['id']){[string]$r.id}else{'Request accepted / ID not returned'}
 $Script:State.PIM.AssignmentId=$requestId;$Script:State.PIM.RoleDefinitionId=$rid;$Script:State.PIM.PrincipalId=$principalId;Save-State
 Write-DemoLog ("User Administrator Eligible assignment 요청 완료: {0}"-f$requestId) 'OK'
 Write-Host "`n[고객 설명] PIM은 상시 관리자 권한 대신 필요한 시점에만 역할을 활성화하는 Just-In-Time 모델입니다." -ForegroundColor Yellow
 Write-Host 'KT Demo PIM Operator -> Entra Admin Center -> ID Governance -> PIM -> My roles -> Eligible assignments -> User Administrator -> Activate'
 Show-EvidenceGuide '10';Pause-Demo
}
function New-AppAccessDemo {
 Assert-Graph;Assert-Azure
 Show-Title '메뉴 11. App Service 재사용/생성 + 최소 권한 + 관리자 동의' '기존 Web App이 있으면 재사용하고, 없으면 생성한 뒤 Easy Auth와 Enterprise Application을 구성합니다.'
 # CUSTOMER DEMO COMMENT
 # 최소 Delegated Permission은 Microsoft Graph User.Read 하나만 등록합니다.
 # Tenant의 사용자 동의 정책이 차단되어 있으면 Allowed 사용자도 Need admin approval 오류가 발생합니다.
 # 따라서 관리자 동의 상태를 사전 점검하고, 미동의 시 Admin Consent URL과 정확한 UI 경로를 출력합니다.
 Ensure-Module Az.Websites 3.0.0;Ensure-Module Az.Resources 7.0.0;Import-Module Az.Websites,Az.Resources -ErrorAction Stop
 $rg=$Script:State.ResourceGroup;if(-not(Get-AzResourceGroup -Name $rg -ErrorAction SilentlyContinue)){throw "기존 데모 Resource Group 없음: $rg"}
 if(-not $Script:State.UserIds.allow -or -not $Script:State.UserIds.deny){throw 'Allow/Deny 사용자 상태가 없습니다. 메뉴 3 State Refresh를 실행하세요.'}
 $suffix=(($Script:State.Stamp-replace'[^0-9]','')+'00000000').Substring(0,8)
 $desiredName=("ktentraw"+$suffix).ToLower();$planName="asp-entra-demo-$($Script:State.Stamp)"
 # 기존 State Web App 우선, 그 다음 이름 일치, 그 다음 RG 내 기존 Web App, 없으면 신규 생성
 $web=$null
 if($Script:State.App.WebAppName){$web=Get-AzWebApp -ResourceGroupName $rg -Name $Script:State.App.WebAppName -ErrorAction SilentlyContinue}
 if(-not $web){$web=Get-AzWebApp -ResourceGroupName $rg -Name $desiredName -ErrorAction SilentlyContinue}
 if(-not $web){$web=Get-AzWebApp -ResourceGroupName $rg -ErrorAction SilentlyContinue|Select-Object -First 1}
 if($web){$webAppName=$web.Name;$planName=Split-Path $web.ServerFarmId -Leaf;Write-DemoLog "기존 App Service 재사용: $webAppName" 'OK'}
 else{$plan=Get-AzAppServicePlan -ResourceGroupName $rg -Name $planName -ErrorAction SilentlyContinue;if(-not $plan){$plan=New-AzAppServicePlan -ResourceGroupName $rg -Name $planName -Location $Location -Tier Basic -WorkerSize Small};$web=New-AzWebApp -ResourceGroupName $rg -Name $desiredName -Location $Location -AppServicePlan $planName;$webAppName=$web.Name;Write-DemoLog "신규 App Service 생성: $webAppName" 'OK'}
 $hostName="$webAppName.azurewebsites.net";$homeUrl="https://$hostName/";$callbackUrl="https://$hostName/.auth/login/aad/callback";$displayName="$DemoPrefix-WebApp-$($Script:State.Stamp)"
 # Microsoft Graph의 well-known AppId와 User.Read scope ID
 $graphAppId='00000003-0000-0000-c000-000000000000';$userReadScopeId='e1fe6dd8-ba31-4d61-89e7-88639da4683d'
 $roleId=[guid]::NewGuid().Guid
 $requiredAccess=@(@{resourceAppId=$graphAppId;resourceAccess=@(@{id=$userReadScopeId;type='Scope'})})
 # 기존 State App/Service Principal 재사용 가능 여부 확인, 없으면 생성
 $app=$null;$sp=$null
 if($Script:State.App.ApplicationId){try{$app=Invoke-Graph GET "/v1.0/applications/$($Script:State.App.ApplicationId)" $null}catch{}}
 if($Script:State.App.ServicePrincipalId){try{$sp=Invoke-Graph GET "/v1.0/servicePrincipals/$($Script:State.App.ServicePrincipalId)" $null}catch{}}
 if(-not $app){$app=Invoke-Graph POST '/v1.0/applications' @{displayName=$displayName;signInAudience='AzureADMyOrg';requiredResourceAccess=$requiredAccess;web=@{redirectUris=@($callbackUrl,$homeUrl.TrimEnd('/'));homePageUrl=$homeUrl;implicitGrantSettings=@{enableIdTokenIssuance=$true}};appRoles=@(@{allowedMemberTypes=@('User');description='Allows App Service demo access';displayName='Training App User';id=$roleId;isEnabled=$true;value='Training.Access'})};Write-DemoLog "App Registration 생성: $($app.displayName)" 'OK'}
 else{[array]$roles=@($app.appRoles);if($roles.Count){$roleId=$roles[0].id};Invoke-Graph PATCH "/v1.0/applications/$($app.id)" @{requiredResourceAccess=$requiredAccess;web=@{redirectUris=@($callbackUrl,$homeUrl.TrimEnd('/'));homePageUrl=$homeUrl;implicitGrantSettings=@{enableIdTokenIssuance=$true}}}|Out-Null;Write-DemoLog '기존 App Registration 재사용 및 최소 권한/Redirect URI 갱신' 'OK'}
 if(-not $sp){$sp=Invoke-Graph POST '/v1.0/servicePrincipals' @{appId=$app.appId;displayName=$displayName;accountEnabled=$true;appRoleAssignmentRequired=$true;tags=@('WindowsAzureActiveDirectoryIntegratedApp')}}
 Invoke-Graph PATCH "/v1.0/servicePrincipals/$($sp.id)" @{appRoleAssignmentRequired=$true;accountEnabled=$true;tags=@('WindowsAzureActiveDirectoryIntegratedApp')}|Out-Null
 # Allowed 배정이 없을 때만 생성
 $ar=Invoke-Graph GET "/v1.0/servicePrincipals/$($sp.id)/appRoleAssignedTo" $null;[array]$assignments=@($ar.value)
 if(@($assignments|Where-Object{$_.principalId-eq$Script:State.UserIds.allow}).Count-eq 0){Invoke-Graph POST "/v1.0/servicePrincipals/$($sp.id)/appRoleAssignedTo" @{principalId=$Script:State.UserIds.allow;resourceId=$sp.id;appRoleId=$roleId}|Out-Null}
 # Easy Auth
 $auth=@{properties=@{platform=@{enabled=$true;runtimeVersion='~1'};globalValidation=@{requireAuthentication=$true;unauthenticatedClientAction='RedirectToLoginPage';redirectToProvider='azureActiveDirectory'};identityProviders=@{azureActiveDirectory=@{enabled=$true;registration=@{openIdIssuer="https://sts.windows.net/$TenantId/v2.0";clientId=$app.appId};validation=@{allowedAudiences=@("api://$($app.appId)",$homeUrl.TrimEnd('/'))}}};login=@{tokenStore=@{enabled=$true}};httpSettings=@{requireHttps=$true;routes=@{apiPrefix='/.auth'}}}}
 $authPath="/subscriptions/$((Get-AzContext).Subscription.Id)/resourceGroups/$rg/providers/Microsoft.Web/sites/${webAppName}/config/authsettingsV2?api-version=2023-12-01";Invoke-AzRestMethod -Method PUT -Path $authPath -Payload($auth|ConvertTo-Json -Depth 20)|Out-Null
 # Microsoft Graph Service Principal 조회 및 User.Read delegated grant 점검
 $gq=Invoke-Graph GET "/v1.0/servicePrincipals?`$filter=appId eq '$graphAppId'&`$select=id" $null;[array]$gps=@($gq.value);$consentGranted=$false
 if($gps.Count){$grants=Invoke-Graph GET "/v1.0/oauth2PermissionGrants?`$filter=clientId eq '$($sp.id)' and resourceId eq '$($gps[0].id)'" $null;[array]$grantRows=@($grants.value);$consentGranted=@($grantRows|Where-Object{($_.scope-split' ')-contains'User.Read'}).Count-gt 0}
 $consentUrl="https://login.microsoftonline.com/$TenantId/adminconsent?client_id=$($app.appId)&redirect_uri=$([uri]::EscapeDataString($callbackUrl))"
 $Script:State.App.ApplicationId=$app.id;$Script:State.App.ServicePrincipalId=$sp.id;$Script:State.App.AppRoleId=$roleId;$Script:State.App.AppId=$app.appId;$Script:State.App.DisplayName=$displayName;$Script:State.App.WebAppName=$webAppName;$Script:State.App.AppServicePlanName=$planName;$Script:State.App.WebAppUrl=$homeUrl;$Script:State.App.AdminConsentUrl=$consentUrl;Save-State
 Write-Host "`n[관리자 동의 사전 점검]" -ForegroundColor Cyan
 Write-Host "Minimum Delegated Permission : Microsoft Graph / User.Read"
 Write-Host "Registered Easy Auth Callback : $callbackUrl"
 Write-Host "Admin Consent Redirect URI    : $callbackUrl"
 Write-Host "Admin Consent Granted         : $consentGranted"
 if(-not $consentGranted){Write-Host '미동의 상태입니다. Allowed 사용자는 Need admin approval 오류가 발생합니다.' -ForegroundColor Red;Write-Host "Consent URL: $consentUrl" -ForegroundColor Yellow;Write-Host '전역 관리자 또는 Cloud/Application Administrator로 URL을 열어 요청 권한을 검토한 뒤 Accept 하세요.' -ForegroundColor Yellow}
 else{Write-DemoLog 'Microsoft Graph User.Read 관리자 동의 확인 완료' 'OK'}
 Write-Host "`n[UI 확인] Entra Admin Center -> App registrations -> $displayName -> API permissions -> Microsoft Graph User.Read (Delegated) -> Grant admin consent" -ForegroundColor Cyan
 Write-Host "[Enterprise App] Entra ID -> Enterprise applications -> $displayName -> Permissions / Users and groups / Properties"
 Write-Host "[App Service] Azure Portal -> Resource Group -> $webAppName -> Settings -> Authentication"
 Write-Host '[감사 로그] Entra ID -> Monitoring and health -> Audit logs; Activity=Consent to application/Add delegated permission grant, Status=Success/Failure'
 Write-Host "[Allowed 테스트 URL] $homeUrl"
 Write-Host "[로그아웃] https://$hostName/.auth/logout"
 Pause-Demo
}
function Test-AppAccessDemo {
 Assert-Graph
 Show-Title '메뉴 12. Enterprise Application 접근 ALLOW/DENY 검증' 'Service Principal과 App Role Assignment를 다시 조회하여 사용자별 접근 모델을 검증합니다.'
 $spid=$Script:State.App.ServicePrincipalId
 if(-not $spid){throw 'Service Principal ID가 없습니다. 메뉴 3 State Refresh 후 메뉴 11을 실행하세요.'}
 $sp=Invoke-Graph GET "/v1.0/servicePrincipals/${spid}?`$select=id,appId,displayName,appRoleAssignmentRequired,accountEnabled" $null
 $ar=Invoke-Graph GET "/v1.0/servicePrincipals/${spid}/appRoleAssignedTo?`$select=id,principalId,principalDisplayName,appRoleId" $null
 [array]$assignments=@($ar.value)
 [array]$rows=@()
 foreach($k in 'allow','deny'){
   $uid=$Script:State.UserIds.$k
   $u=Invoke-Graph GET "/v1.0/users/${uid}?`$select=displayName,userPrincipalName" $null
   $hit=@($assignments|Where-Object {$_.principalId -eq $uid}).Count -gt 0
   $expected=if($k -eq 'allow'){'ALLOW'}else{'DENY'}
   $actual=if($hit){'ALLOW'}else{'DENY'}
   $rows+=[pscustomobject]@{User=$u.displayName;UPN=$u.userPrincipalName;AssignedRole=if($hit){'Training App User'}else{'None'};Expected=$expected;Actual=$actual;Result=if($actual -eq $expected){'PASS'}else{'FAIL'}}
 }
 Write-Host ("Enterprise Application : {0}`nService Principal ID  : {1}`nAssignment Required   : {2}" -f $sp.displayName,$sp.id,$sp.appRoleAssignmentRequired) -ForegroundColor Cyan
 $rows|Format-Table -AutoSize
 if(@($rows|Where-Object {$_.Result -eq 'FAIL'}).Count -gt 0){throw 'ALLOW/DENY 배정 검증에 실패했습니다.'}
 Write-DemoLog 'ALLOW/DENY App Role Assignment 검증 PASS' 'OK'
 Write-Host "`n[고객 데모 UI] Entra ID -> Enterprise applications -> 대상 앱 -> Users and groups: Allowed만 Training App User 배정, Denied는 미배정" -ForegroundColor Cyan
 Write-Host '[로그 UI] Entra ID -> Monitoring and health -> Audit logs; Service=Core Directory; Activity=Add app role assignment; Status=Success/Failure'
 Write-Host '중요: 이 데모는 역할 배정 모델을 검증합니다. 실제 로그인 성공/실패를 화면으로 보여주려면 인증을 구현한 웹앱과 Redirect URI가 추가로 필요합니다.' -ForegroundColor Yellow
 Pause-Demo
}
function New-KeyVaultDemo {
    Assert-Azure
    Show-Title '메뉴 13. Key Vault Private Endpoint + Managed Identity 완성 실습' '조직 정책으로 Public Network가 Disabled이면 Private Endpoint와 VM Managed Identity로 Secret을 저장/조회합니다.'

    # CUSTOMER DEMO COMMENT
    # 이 메뉴는 두 가지 모드를 자동 판정합니다.
    # A. PublicNetworkAccess=Enabled: 현재 PowerShell 세션에서 Secret 데이터 평면 테스트
    # B. PublicNetworkAccess=Disabled: 조직 Azure Policy/NSP를 존중하고 Private Endpoint + Private DNS + win11allow Managed Identity 사용
    # Private 모드에서는 Secret 값이 로컬 State/로그/콘솔에 노출되지 않도록 VM 내부에서 임의 값을 생성합니다.

    Ensure-Module Az.KeyVault 6.0.0
    Ensure-Module Az.Resources 7.0.0
    Ensure-Module Az.Network 7.0.0
    Ensure-Module Az.Compute 7.0.0
    Ensure-Module Az.PrivateDns 1.0.0
    Import-Module Az.KeyVault,Az.Resources,Az.Network,Az.Compute,Az.PrivateDns -ErrorAction Stop

    $ctx=Get-AzContext
    if($null -eq $ctx){throw '먼저 메뉴 2를 실행하세요.'}
    $subscriptionId=[string]$ctx.Subscription.Id
    $rg=[string]$Script:State.ResourceGroup
    if([string]::IsNullOrWhiteSpace($subscriptionId)){throw 'Subscription ID가 비어 있습니다.'}
    if([string]::IsNullOrWhiteSpace($rg)){throw 'Resource Group 이름이 비어 있습니다.'}
    if(-not(Get-AzResourceGroup -Name $rg -ErrorAction SilentlyContinue)){throw "기존 데모 Resource Group을 찾지 못했습니다: $rg"}

    if([string]::IsNullOrWhiteSpace([string]$Script:State.KeyVaultName)){$Script:State.KeyVaultName=("ktentra{0}"-f($Script:State.Stamp-replace'[^0-9]','')).ToLower()}
    $vaultName=[string]$Script:State.KeyVaultName
    $vaultPath="/subscriptions/${subscriptionId}/resourceGroups/${rg}/providers/Microsoft.KeyVault/vaults/${vaultName}?api-version=2023-07-01"
    $kv=Get-AzKeyVault -VaultName $vaultName -ResourceGroupName $rg -ErrorAction SilentlyContinue
    if(-not $kv){
      $cmd=Get-Command New-AzKeyVault -ErrorAction Stop
      $create=@{Name=$vaultName;ResourceGroupName=$rg;Location=$Location;Sku='Standard';ErrorAction='Stop'}
      if($cmd.Parameters.ContainsKey('EnableRbacAuthorization')){$create.EnableRbacAuthorization=$true}
      $kv=New-AzKeyVault @create
      Write-DemoLog "Key Vault 생성: $vaultName" 'OK'
    }else{Write-DemoLog "기존 Key Vault 재사용: $vaultName" 'OK'}

    # Azure RBAC 권한 모델만 강제합니다. 조직의 Public Network 정책은 변경하지 않습니다.
    $rbacBody=@{properties=@{enableRbacAuthorization=$true}}|ConvertTo-Json -Depth 5
    Invoke-AzRestMethod -Method PATCH -Path $vaultPath -Payload $rbacBody -ErrorAction Stop|Out-Null
    Start-Sleep 3
    $vaultResource=((Invoke-AzRestMethod -Method GET -Path $vaultPath -ErrorAction Stop).Content|ConvertFrom-Json)
    $properties=$vaultResource.properties
    $pna=if($null-ne$properties.PSObject.Properties['publicNetworkAccess']){[string]$properties.publicNetworkAccess}else{'Unknown'}
    $rbac=if($null-ne$properties.PSObject.Properties['enableRbacAuthorization']){[bool]$properties.enableRbacAuthorization}else{$false}
    if(-not$rbac){throw 'Key Vault Azure RBAC 권한 모델이 반영되지 않았습니다.'}
    Write-DemoLog ("Key Vault 상태: PublicNetworkAccess={0}, AzureRBAC={1}"-f$pna,$rbac) 'OK'

    if($pna -eq 'Enabled'){
      Write-DemoLog 'Public Access 모드: 현재 운영자 계정으로 Secret 데이터 평면을 검증합니다.' 'DEMO'
      $me=[string]$ctx.Account.Id;$scope=[string]$kv.ResourceId
      $role=Get-AzRoleAssignment -SignInName $me -RoleDefinitionName 'Key Vault Secrets Officer' -Scope $scope -ErrorAction SilentlyContinue|Select-Object -First 1
      if(-not$role){New-AzRoleAssignment -SignInName $me -RoleDefinitionName 'Key Vault Secrets Officer' -Scope $scope -ErrorAction Stop|Out-Null;Write-DemoLog '운영자 Key Vault Secrets Officer 역할 배정 완료' 'OK'}
      if(Confirm-Action 'training-secret 비밀을 입력하고 저장하시겠습니까?'){
        $sec=Read-Host '비밀 값 입력 (로그/State에 저장되지 않음)' -AsSecureString;$saved=$false
        for($attempt=1;$attempt-le12;$attempt++){
          try{Set-AzKeyVaultSecret -VaultName $vaultName -Name 'training-secret' -SecretValue $sec -ErrorAction Stop|Out-Null;$saved=$true;break}
          catch{$m=[string]$_.Exception.Message;if($m-match'ForbiddenByRbac|RoleAssignment|AccessDenied'){Write-DemoLog ("RBAC 전파 대기 {0}/12"-f$attempt) 'WARN';Start-Sleep 10;continue};throw}
        }
        if(-not$saved){throw '120초 내 Secret 저장에 실패했습니다.'}
        Get-AzKeyVaultSecret -VaultName $vaultName -Name 'training-secret'|Select-Object Name,Version,Created,Updated,Enabled|Format-List
      }
    }
    else{
      Write-DemoLog 'Private 모드 선택: Public Network Disabled 정책을 유지합니다.' 'DEMO'
      $net=$Script:State.SharedNetwork
      $vnet=Get-AzVirtualNetwork -ResourceGroupName $rg -Name $net.VNetName -ErrorAction Stop
      $peSubnetName='snet-private-endpoints';$peSubnetPrefix='10.77.2.0/24'
      $peSubnet=Get-AzVirtualNetworkSubnetConfig -Name $peSubnetName -VirtualNetwork $vnet -ErrorAction SilentlyContinue
      if(-not$peSubnet){Add-AzVirtualNetworkSubnetConfig -Name $peSubnetName -AddressPrefix $peSubnetPrefix -VirtualNetwork $vnet -PrivateEndpointNetworkPoliciesFlag Disabled|Out-Null;$vnet|Set-AzVirtualNetwork|Out-Null;$vnet=Get-AzVirtualNetwork -ResourceGroupName $rg -Name $net.VNetName;$peSubnet=Get-AzVirtualNetworkSubnetConfig -Name $peSubnetName -VirtualNetwork $vnet;Write-DemoLog "Private Endpoint Subnet 생성: $peSubnetName" 'OK'}
      $zoneName='privatelink.vaultcore.azure.net';$zone=Get-AzPrivateDnsZone -ResourceGroupName $rg -Name $zoneName -ErrorAction SilentlyContinue
      if(-not$zone){$zone=New-AzPrivateDnsZone -ResourceGroupName $rg -Name $zoneName;Write-DemoLog "Private DNS Zone 생성: $zoneName" 'OK'}
      $linkName='link-entra-demo-vnet';$link=Get-AzPrivateDnsVirtualNetworkLink -ResourceGroupName $rg -ZoneName $zoneName -Name $linkName -ErrorAction SilentlyContinue
      if(-not$link){New-AzPrivateDnsVirtualNetworkLink -ResourceGroupName $rg -ZoneName $zoneName -Name $linkName -VirtualNetworkId $vnet.Id -EnableRegistration:$false|Out-Null;Write-DemoLog 'Private DNS VNet Link 생성 완료' 'OK'}
      $peName="pe-$vaultName";$pe=Get-AzPrivateEndpoint -ResourceGroupName $rg -Name $peName -ErrorAction SilentlyContinue
      if(-not$pe){$conn=New-AzPrivateLinkServiceConnection -Name "plsc-$vaultName" -PrivateLinkServiceId $kv.ResourceId -GroupId vault;New-AzPrivateEndpoint -ResourceGroupName $rg -Name $peName -Location $Location -Subnet $peSubnet -PrivateLinkServiceConnection $conn|Out-Null;Write-DemoLog "Key Vault Private Endpoint 생성: $peName" 'OK'}
      $zgName="pdzg-$vaultName";$zg=Get-AzPrivateDnsZoneGroup -ResourceGroupName $rg -PrivateEndpointName $peName -Name $zgName -ErrorAction SilentlyContinue
      if(-not$zg){$zc=New-AzPrivateDnsZoneConfig -Name 'keyvault-zone' -PrivateDnsZoneId $zone.ResourceId;New-AzPrivateDnsZoneGroup -ResourceGroupName $rg -PrivateEndpointName $peName -Name $zgName -PrivateDnsZoneConfig $zc|Out-Null;Write-DemoLog 'Private DNS Zone Group 연결 완료' 'OK'}

      # win11allow System-assigned Managed Identity 활성화 및 Run Command 실행 전 전원/Agent 상태 보장
      $vmName=[string]$Script:State.UserVmNames.allow
      $vm=Get-AzVM -ResourceGroupName $rg -Name $vmName -ErrorAction Stop
      if($null-eq$vm.Identity-or[string]::IsNullOrWhiteSpace([string]$vm.Identity.PrincipalId)){Update-AzVM -ResourceGroupName $rg -VM $vm -IdentityType SystemAssigned|Out-Null;Start-Sleep 10;$vm=Get-AzVM -ResourceGroupName $rg -Name $vmName;Write-DemoLog "$vmName System-assigned Managed Identity 활성화" 'OK'}
      $principalId=[string]$vm.Identity.PrincipalId;if([string]::IsNullOrWhiteSpace($principalId)){throw 'VM Managed Identity Principal ID를 확인하지 못했습니다.'}
      $miRole=Get-AzRoleAssignment -ObjectId $principalId -RoleDefinitionName 'Key Vault Secrets Officer' -Scope $kv.ResourceId -ErrorAction SilentlyContinue|Select-Object -First 1
      if(-not$miRole){New-AzRoleAssignment -ObjectId $principalId -RoleDefinitionName 'Key Vault Secrets Officer' -Scope $kv.ResourceId|Out-Null;Write-DemoLog "$vmName Managed Identity에 Key Vault Secrets Officer 배정" 'OK'}

      # Portal에서 Secret 목록/메타데이터를 확인할 운영자에게 읽기 전용 Data Plane 역할을 배정합니다.
      # Secret 값 조회 권한을 주는 대신 고객 데모에 필요한 목록/메타데이터 확인만 허용합니다.
      $operatorObjectId=$null
      try{$operatorObjectId=(Get-AzADUser -UserPrincipalName ([string]$ctx.Account.Id) -ErrorAction Stop).Id}catch{Write-DemoLog "운영자 Object ID 조회 경고: $($_.Exception.Message)" 'WARN'}
      if($operatorObjectId){
        $readerRole=Get-AzRoleAssignment -ObjectId $operatorObjectId -RoleDefinitionName 'Key Vault Reader' -Scope $kv.ResourceId -ErrorAction SilentlyContinue|Select-Object -First 1
        if(-not$readerRole){New-AzRoleAssignment -ObjectId $operatorObjectId -RoleDefinitionName 'Key Vault Reader' -Scope $kv.ResourceId|Out-Null;Write-DemoLog 'Portal 운영자에게 Key Vault Reader 역할 배정 완료' 'OK'}else{Write-DemoLog '기존 Portal 운영자 Key Vault Reader 역할 재사용' 'OK'}
      }

      $vmStatus=Get-AzVM -ResourceGroupName $rg -Name $vmName -Status -ErrorAction Stop
      $powerState=[string](($vmStatus.Statuses|Where-Object {$_.Code -like 'PowerState/*'}|Select-Object -First 1).Code)
      $startedByMenu13=$false
      if($powerState -ne 'PowerState/running'){
        Write-DemoLog ("$vmName 현재 전원 상태: {0}. Run Command를 위해 VM을 시작합니다." -f $powerState) 'WARN'
        Start-AzVM -ResourceGroupName $rg -Name $vmName -ErrorAction Stop|Out-Null
        $startedByMenu13=$true
      }
      $agentReady=$false
      for($wait=1;$wait -le 30;$wait++){
        $vmStatus=Get-AzVM -ResourceGroupName $rg -Name $vmName -Status -ErrorAction Stop
        $powerState=[string](($vmStatus.Statuses|Where-Object {$_.Code -like 'PowerState/*'}|Select-Object -First 1).Code)
        $agentStatus=[string](($vmStatus.VMAgent.Statuses|Select-Object -Last 1).Code)
        Write-DemoLog ("VM 실행 준비 {0}/30: PowerState={1}, Agent={2}" -f $wait,$powerState,$agentStatus) 'INFO'
        if($powerState -eq 'PowerState/running' -and $agentStatus -eq 'ProvisioningState/succeeded'){$agentReady=$true;break}
        Start-Sleep -Seconds 10
      }
      if(-not$agentReady){throw "$vmName VM이 5분 내 Running + VM Agent Ready 상태가 되지 않았습니다."}
      Write-DemoLog 'Private DNS/Private Endpoint/RBAC 전파 대기 30초' 'INFO';Start-Sleep 30

      # Secret 값은 VM 내부에서 임의 생성하고 외부로 출력하지 않습니다.
      $run=@'
$ErrorActionPreference='Stop'
$vaultName='__VAULT__'
$secretName='training-secret'
$token=(Invoke-RestMethod -Headers @{Metadata='true'} -Method GET -Uri 'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fvault.azure.net').access_token
$headers=@{Authorization="Bearer $token";'Content-Type'='application/json'}
$value=[Convert]::ToBase64String((1..32|ForEach-Object{Get-Random -Maximum 256}))
$body=@{value=$value;attributes=@{enabled=$true}}|ConvertTo-Json -Depth 5
$uri="https://${vaultName}.vault.azure.net/secrets/${secretName}?api-version=7.4"
$putResult=Invoke-RestMethod -Method PUT -Uri $uri -Headers $headers -Body $body
$getResult=Invoke-RestMethod -Method GET -Uri $uri -Headers $headers
$dns=(Resolve-DnsName "${vaultName}.vault.azure.net" -Type A -ErrorAction Stop|Select-Object -First 1).IPAddress
[pscustomobject]@{Status='SUCCESS';Vault=$vaultName;SecretName=$secretName;PutVersion=($putResult.id-split'/')[-1];GetVersion=($getResult.id-split'/')[-1];PrivateDnsAddress=$dns;MetadataRead=$true;ValueExposed=$false}|ConvertTo-Json -Compress
'@.Replace('__VAULT__',$vaultName)
      $rc=Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName $vmName -CommandId 'RunPowerShellScript' -ScriptString $run -ErrorAction Stop
      $message=[string]($rc.Value|ForEach-Object{$_.Message})
      Write-Host "`n[VM Managed Identity Secret 결과]" -ForegroundColor Cyan
      Write-Host $message
      if($message-notmatch'"Status":"SUCCESS"'){throw "VM Managed Identity Secret 저장 실패: $message"}
      Write-DemoLog 'Private Endpoint + Managed Identity로 training-secret 저장 및 메타데이터 재조회 완료' 'OK'
      if($startedByMenu13){Write-DemoLog "$vmName VM은 메뉴 13에서 자동 시작되었습니다. 비용 절감을 위해 데모 후 Stop-AzVM -ResourceGroupName '$rg' -Name '$vmName' -Force를 실행하거나 메뉴 90으로 정리하세요." 'WARN'}
    }

    Save-State
    Write-Host "`n[고객 데모 UI]" -ForegroundColor Cyan
    Write-Host "1. Key Vault -> Networking: Public network access=$pna"
    Write-Host '2. Private endpoint connections -> 연결 상태 Approved'
    Write-Host '3. VNet -> Private endpoint subnet / Private DNS zone 연결 확인'
    Write-Host '4. win11allow -> Identity -> System assigned = On'
    Write-Host '5. Key Vault IAM -> win11allow Managed Identity=Key Vault Secrets Officer, 운영자=Key Vault Reader'
    Write-Host '6. Key Vault -> Objects -> Secrets -> training-secret -> 목록/버전/날짜 확인. 값은 열지 않음'
    Write-Host '[교육 포인트] 조직 Policy를 우회하지 않고 Private Link + Managed Identity로 Secret을 저장하고 다시 조회합니다. Portal 운영자는 Reader로 메타데이터만 확인합니다.' -ForegroundColor Yellow
    Pause-Demo
}
function Show-SubscriptionRbacDemo {
    Assert-Azure
    Show-Title '메뉴 14. Entra 역할과 Azure RBAC Scope 비교 실습' '현재 운영자와 PIM 데모 사용자의 권한을 Entra Control Plane과 Azure Resource Plane으로 나누어 설명합니다.'
    Ensure-Module Az.Resources 7.0.0
    Import-Module Az.Resources -ErrorAction Stop

    $ctx=Get-AzContext
    $subscriptionScope="/subscriptions/$($ctx.Subscription.Id)"
    $resourceGroupScope="$subscriptionScope/resourceGroups/$($Script:State.ResourceGroup)"
    $operatorSignIn=[string]$ctx.Account.Id

    Write-Host '[1] 권한 경계와 Scope 계층' -ForegroundColor Cyan
    Write-Host 'Microsoft Entra Tenant (Identity / Directory Control Plane)'
    Write-Host '  +-- Entra roles: User Administrator, Global Reader, Application Administrator 등'
    Write-Host 'Azure Resource Manager (Azure Resource Plane)'
    Write-Host '  +-- Management Group'
    Write-Host '       +-- Subscription'
    Write-Host '            +-- Resource Group'
    Write-Host '                 +-- VM / VNet / Key Vault / App Service'
    Write-Host "`nTenant ID       : $($ctx.Tenant.Id)"
    Write-Host "Subscription ID : $($ctx.Subscription.Id)"
    Write-Host "Resource Group  : $($Script:State.ResourceGroup)"

    Write-Host "`n[2] 현재 운영자의 Azure RBAC 역할과 Scope" -ForegroundColor Cyan
    [array]$operatorAssignments=@(Get-AzRoleAssignment -SignInName $operatorSignIn -ErrorAction SilentlyContinue)
    [array]$operatorRows=@(
      foreach($a in $operatorAssignments){
        $scopeText=[string]$a.Scope
        $scopeLevel=if($scopeText -like '/providers/Microsoft.Management/managementGroups/*'){'Management Group'}elseif($scopeText -eq $subscriptionScope){'Subscription'}elseif($scopeText -eq $resourceGroupScope){'Resource Group'}elseif($scopeText -like "$resourceGroupScope/providers/*"){'Resource'}else{'Other/Inherited'}
        [pscustomobject]@{Principal=[string]$a.DisplayName;Role=[string]$a.RoleDefinitionName;ScopeLevel=$scopeLevel;Scope=$scopeText}
      }
    )
    if($operatorRows.Count){$operatorRows|Sort-Object ScopeLevel,Role|Format-Table Principal,Role,ScopeLevel,Scope -AutoSize}else{Write-Host '현재 운영자의 Azure RBAC 역할을 조회하지 못했습니다.' -ForegroundColor Yellow}

    Write-Host "`n[3] Subscription IAM과 Resource Group IAM 비교" -ForegroundColor Cyan
    [array]$subscriptionDirect=@($operatorAssignments|Where-Object {$_.Scope -eq $subscriptionScope})
    [array]$resourceGroupDirect=@($operatorAssignments|Where-Object {$_.Scope -eq $resourceGroupScope})
    [array]$inheritedFromManagementGroup=@($operatorAssignments|Where-Object {$_.Scope -like '/providers/Microsoft.Management/managementGroups/*'})
    [pscustomobject]@{Scope='Management Group';DirectAssignments=$inheritedFromManagementGroup.Count;Meaning='하위 Subscription에 상속될 수 있는 상위 Scope'}
    [pscustomobject]@{Scope='Subscription';DirectAssignments=$subscriptionDirect.Count;Meaning='구독 전체 Resource Group과 Resource에 적용'}
    [pscustomobject]@{Scope='Resource Group';DirectAssignments=$resourceGroupDirect.Count;Meaning='해당 Resource Group 내부에만 적용'}|Format-Table -AutoSize
    Write-Host '설명: 상위 Scope의 Azure RBAC 역할은 하위 Scope에 상속됩니다. Resource Group 역할은 다른 Resource Group이나 구독 전체로 확장되지 않습니다.' -ForegroundColor Yellow

    Write-Host "`n[4] Entra User Administrator와 Azure VM Contributor는 서로 다른 권한" -ForegroundColor Cyan
    $pimUser=$null
    if($Script:State.UserIds.pim){try{$pimUser=Invoke-Graph GET "/v1.0/users/$($Script:State.UserIds.pim)?`$select=id,displayName,userPrincipalName" $null}catch{}}
    $pimUpn=if($pimUser){[string]$pimUser.userPrincipalName}else{'KT Demo PIM Operator'}
    [array]$pimAzureAssignments=@()
    if($pimUser){$pimAzureAssignments=@(Get-AzRoleAssignment -ObjectId ([string]$pimUser.id) -ErrorAction SilentlyContinue)}
    [pscustomobject]@{Identity=$pimUpn;Plane='Microsoft Entra ID';Role='User Administrator (Eligible)';CanDo='사용자/그룹 같은 Directory 작업';CannotAssume='Azure VM 시작/중지 또는 Azure Resource 변경 권한'}
    [pscustomobject]@{Identity=$pimUpn;Plane='Azure Resource Manager';Role=if($pimAzureAssignments.Count){($pimAzureAssignments.RoleDefinitionName -join ', ')}else{'No Azure RBAC assignment found'};CanDo=if($pimAzureAssignments.Count){'할당된 Azure RBAC 범위 내 작업'}else{'Azure Resource 관리 작업 없음'};CannotAssume='Entra 관리자 역할만으로 Azure Resource 권한이 자동 부여되지 않음'}|Format-Table -Wrap -AutoSize
    if($pimAzureAssignments.Count -eq 0){Write-DemoLog 'PIM 데모 사용자는 Entra User Administrator Eligible이지만 Azure RBAC 역할이 없습니다. 권한 분리 시나리오가 확인되었습니다.' 'OK'}else{Write-DemoLog 'PIM 데모 사용자에게 Azure RBAC 역할이 있어 실제 Scope를 표에서 확인해야 합니다.' 'WARN'}
    Write-Host '정확한 해석: KT Demo PIM Operator는 Entra User Administrator Eligible과 Azure Virtual Machine User Login을 보유하지만, VM 생성/삭제/시작/중지 또는 VNet/Key Vault 변경 권한은 없습니다.' -ForegroundColor Yellow

    Write-Host "`n[5] 고객에게 보여줄 실전 비교" -ForegroundColor Cyan
    Write-Host '시나리오 A: Entra User Administrator'
    Write-Host '  - Entra Admin Center에서 사용자 생성, 암호 재설정, 그룹 관리 같은 Directory 권한'
    Write-Host '  - Azure Portal에서 VM 시작/중지, VNet 변경, Key Vault 생성 권한을 의미하지 않음'
    Write-Host '시나리오 B: Azure Virtual Machine Contributor'
    Write-Host '  - 할당된 Azure Scope에서 VM 생성/변경/시작/중지 가능'
    Write-Host '  - Entra 사용자 생성이나 PIM 역할 관리 권한을 의미하지 않음'
    Write-Host '핵심: 같은 사용자라도 Entra Role과 Azure RBAC Role을 각각 별도로 부여하고 감사해야 합니다.' -ForegroundColor Yellow

    Write-Host "`n[6] Azure Portal UI 데모 경로" -ForegroundColor Cyan
    Write-Host 'A. Subscription Scope'
    Write-Host '   Azure Portal -> Subscriptions -> 대상 구독 -> Access control (IAM) -> Role assignments'
    Write-Host '   Check access -> 현재 운영자 검색 -> Management Group/Subscription 상속 역할 확인'
    Write-Host 'B. Resource Group Scope'
    Write-Host "   Azure Portal -> Resource groups -> $($Script:State.ResourceGroup) -> Access control (IAM) -> Role assignments"
    Write-Host '   Check access -> 동일 사용자 검색 -> Subscription 상속 역할과 Resource Group 직접 역할 구분'
    Write-Host 'C. Entra Role'
    Write-Host '   Entra Admin Center -> ID Governance -> Privileged Identity Management -> Microsoft Entra roles -> Assignments'
    Write-Host '   User Administrator -> Eligible assignments -> KT Demo PIM Operator 확인'
    Write-Host 'D. Azure RBAC 로그'
    Write-Host '   Subscription 또는 Resource Group -> Activity log -> Operation=Create/Delete role assignment -> Status=Succeeded/Failed'
    Write-Host 'E. Entra Role 로그'
    Write-Host '   Entra Admin Center -> ID Governance -> PIM -> Microsoft Entra roles -> Resource audit 또는 My audit'

    Pause-Demo
}
function Show-CostManagementDemo {
    Assert-Azure
    Show-Title '메뉴 15. 비용 관리, Cost Query, Budget 생성/삭제 실습' '월 누적 비용과 Budget 사용률을 계산하고 교육용 Budget을 생성, 확인, 삭제할 수 있습니다.'
    $ctx=Get-AzContext;$sid=[string]$ctx.Subscription.Id;$scope="/subscriptions/${sid}"
    $queryPath="${scope}/providers/Microsoft.CostManagement/query?api-version=2023-11-01"
    $actualCost=$null;$currency='Not returned';$budgetAmount=[decimal]10

    Write-Host '[1] 월 누적 Actual Cost 조회' -ForegroundColor Cyan
    $queryBody=@{type='ActualCost';timeframe='MonthToDate';dataset=@{granularity='None';aggregation=@{totalCost=@{name='Cost';function='Sum'}}}}
    try{
      $response=$null;$statusCode=0;$content='';$querySucceeded=$false
      for($attempt=1;$attempt -le 4;$attempt++){
        $response=Invoke-AzRestMethod -Method POST -Path $queryPath -Payload($queryBody|ConvertTo-Json -Depth 10) -ErrorAction Stop
        $statusCode=[int]$response.StatusCode;$content=[string]$response.Content
        Write-DemoLog ("Cost query 시도 {0}/4, HTTP Status: {1}" -f $attempt,$statusCode) 'INFO'
        if($statusCode -ne 429){$querySucceeded=$true;break}
        $retrySeconds=20*$attempt
        $retryHeaderCandidates=@('x-ms-ratelimit-microsoft.costmanagement-clienttype-retry-after','x-ms-ratelimit-microsoft.costmanagement-entity-retry-after','x-ms-ratelimit-microsoft.consumption-retry-after','Retry-After')
        foreach($headerName in $retryHeaderCandidates){
          try{$headerValue=[string]$response.Headers[$headerName];if(-not [string]::IsNullOrWhiteSpace($headerValue)){$parsed=0;if([int]::TryParse($headerValue,[ref]$parsed)-and$parsed-gt0){$retrySeconds=$parsed;break}}}catch{}
        }
        if($attempt -lt 4){Write-DemoLog ("Cost Management API 429 throttling. {0}초 대기 후 재시도합니다." -f $retrySeconds) 'WARN';Start-Sleep -Seconds $retrySeconds}
      }
      if(-not$querySucceeded -and $statusCode -eq 429){
        Write-DemoLog 'Cost Management API 429가 지속되어 Cost Query를 건너뜁니다. Budget 생성/삭제 실습은 계속할 수 있습니다.' 'WARN'
        Write-Host '잠시 후 메뉴 15를 다시 실행하거나 Azure Portal Cost Analysis에서 비용을 확인하세요.' -ForegroundColor Yellow
      }
      elseif($statusCode -eq 204 -or [string]::IsNullOrWhiteSpace($content)){Write-Host '이번 달 Cost 데이터가 아직 없거나 API가 204 No Content를 반환했습니다.' -ForegroundColor Yellow}
      else{
        $json=$content|ConvertFrom-Json;$pp=$json.PSObject.Properties['properties']
        if($null -eq $pp -or $null -eq $pp.Value){
          $msg='Cost query 응답에 properties가 없습니다.'
          if($null-ne$json.PSObject.Properties['error'] -and $null-ne$json.error){$msg=("{0} Code={1}; Message={2}"-f$msg,[string]$json.error.code,[string]$json.error.message)}
          Write-DemoLog $msg 'WARN';Write-Host ('원본 응답(최대 800자): {0}'-f$content.Substring(0,[math]::Min(800,$content.Length))) -ForegroundColor DarkGray
        }else{
          $props=$pp.Value;[array]$columns=@($props.columns);[array]$rows=@($props.rows)
          if($rows.Count-eq0){Write-Host '이번 달 집계 가능한 비용 행이 없습니다. Cost Analysis에서 집계 지연 여부를 확인하세요.' -ForegroundColor Yellow}
          else{$costIndex=-1;$currencyIndex=-1;for($i=0;$i-lt$columns.Count;$i++){$n=[string]$columns[$i].name;if($n-match'^(Cost|PreTaxCost)$'){$costIndex=$i};if($n-match'^Currency$'){$currencyIndex=$i}};if($costIndex-lt0){$costIndex=0};$actualCost=[decimal]$rows[0][$costIndex];$currency=if($currencyIndex-ge0){[string]$rows[0][$currencyIndex]}else{'Not returned'};[pscustomobject]@{Scope=$scope;Timeframe='MonthToDate';ActualCost=[math]::Round($actualCost,4);Currency=$currency;Rows=$rows.Count}|Format-List;Write-DemoLog '월 누적 Actual Cost 조회 완료' 'OK'}
        }
      }
    }catch{Write-DemoLog ("Cost query 호출 실패: {0}"-f$_.Exception.Message) 'WARN';Write-Host 'Azure Portal -> Subscription -> Cost Management -> Cost analysis에서 동일 기간을 확인하세요.' -ForegroundColor Yellow}

    Write-Host "`n[2] 교육용 월 Budget 생성 또는 갱신" -ForegroundColor Cyan
    $budgetPath="${scope}/providers/Microsoft.Consumption/budgets/$($Script:State.BudgetName)?api-version=2023-05-01";$existingBudget=$null
    try{$g=Invoke-AzRestMethod -Method GET -Path $budgetPath -ErrorAction Stop;if([int]$g.StatusCode-eq200 -and -not[string]::IsNullOrWhiteSpace([string]$g.Content)){$existingBudget=([string]$g.Content|ConvertFrom-Json)}}catch{Write-DemoLog '기존 교육용 Budget이 없거나 조회 권한이 없어 생성 단계로 진행합니다.' 'INFO'}
    if($existingBudget){$budgetAmount=[decimal]$existingBudget.properties.amount;Write-Host ("기존 교육용 Budget 발견: {0}, Amount={1}, TimeGrain={2}"-f[string]$existingBudget.name,$budgetAmount,[string]$existingBudget.properties.timeGrain) -ForegroundColor Cyan}
    if(Confirm-Action '월 10 USD 교육용 Budget을 생성 또는 갱신하시겠습니까?'){
      $start=(Get-Date -Day 1).ToString('yyyy-MM-01T00:00:00Z');$end=(Get-Date).AddYears(2).ToString('yyyy-MM-01T00:00:00Z');$email=[string]$ctx.Account.Id
      $bb=@{properties=@{category='Cost';amount=10;timeGrain='Monthly';timePeriod=@{startDate=$start;endDate=$end};notifications=@{Actual80=@{enabled=$true;operator='GreaterThan';threshold=80;thresholdType='Actual';contactEmails=@($email);contactGroups=@();contactRoles=@()}}}}
      $br=Invoke-AzRestMethod -Method PUT -Path $budgetPath -Payload($bb|ConvertTo-Json -Depth 12) -ErrorAction Stop
      if([int]$br.StatusCode-notin@(200,201)){throw "Budget PUT HTTP Status: $($br.StatusCode)"}
      $budgetAmount=[decimal]10
      Write-DemoLog ("Budget 생성/갱신 완료: {0}, Amount=10 USD, Alert=Actual 80%"-f$Script:State.BudgetName) 'OK';Save-State
    }else{Write-DemoLog 'Budget 생성/갱신을 건너뛰었습니다.' 'INFO'}

    Write-Host "`n[3] 현재 비용 대비 교육용 Budget 사용률" -ForegroundColor Cyan
    if($null-ne$actualCost -and $budgetAmount-gt0){
      $usagePercent=[math]::Round(([decimal]$actualCost/$budgetAmount)*100,2)
      $remaining=[math]::Round($budgetAmount-[decimal]$actualCost,4)
      $state=if($usagePercent-ge100){'OVER BUDGET'}elseif($usagePercent-ge80){'ALERT THRESHOLD REACHED'}else{'WITHIN BUDGET'}
      [pscustomobject]@{ActualCost=[math]::Round($actualCost,4);Currency=$currency;EducationalBudget=$budgetAmount;UsagePercent=$usagePercent;Remaining=$remaining;State=$state}|Format-List
      if($usagePercent-ge100){Write-Host ("현재 비용은 교육용 Budget의 {0}%입니다. 80% 알림과 100% 초과 조건에 해당할 수 있습니다."-f$usagePercent) -ForegroundColor Red}
      elseif($usagePercent-ge80){Write-Host ("현재 비용은 교육용 Budget의 {0}%입니다. 80% 알림 임계값에 도달했습니다."-f$usagePercent) -ForegroundColor Yellow}
      else{Write-Host ("현재 비용은 교육용 Budget의 {0}%입니다."-f$usagePercent) -ForegroundColor Green}
    }else{Write-Host 'Actual Cost 또는 Budget 금액을 확보하지 못해 사용률 계산을 생략합니다.' -ForegroundColor Yellow}
    Write-Host '이 Budget은 교육용 비교/알림 개체이며 기존 구독 Budget과 독립적입니다. Budget은 리소스를 자동 중지하거나 비용을 차단하지 않습니다.' -ForegroundColor Yellow

    Write-Host "`n[4] 고객 데모 설명 및 Azure Portal UI 경로" -ForegroundColor Cyan
    Write-Host 'A. Cost Analysis: Subscriptions -> 대상 구독 -> Cost Management -> Cost analysis; Date=This month; Group by=Resource group/Service name'
    Write-Host "B. Budgets: Subscriptions -> 대상 구독 -> Cost Management -> Budgets; Name=$($Script:State.BudgetName); Amount=$budgetAmount; Alert=Actual 80%"
    Write-Host 'C. 기존 Budget과 교육용 Budget은 각각 독립된 알림 기준입니다. 작은 교육용 Budget은 즉시 초과/알림 상태를 설명하기 위한 개체입니다.'
    Write-Host 'D. Activity log: Subscription -> Activity log -> Operation=Create/Update/Delete budget -> Status=Succeeded/Failed'
    Write-Host 'E. HTTP 429는 권한 오류가 아니라 Cost Management 공유 API의 일시적 throttling입니다. 재시도 후에도 지속되면 Portal Cost Analysis를 사용합니다.'
    Write-Host 'F. 자동 중지가 필요하면 Budget Alert를 Action Group, Logic App 또는 Automation Runbook과 별도로 연결해야 합니다.'

    Write-Host "`n[5] 메뉴 15 교육용 Budget 정리" -ForegroundColor Cyan
    Write-Host "삭제 대상은 이 Launcher가 만든 Budget 하나뿐입니다: $($Script:State.BudgetName)" -ForegroundColor Yellow
    $cleanupChoice=Read-Host '교육용 Budget 처리 선택 [1=유지, 2=지금 삭제, Enter=유지]'
    if($cleanupChoice -eq '2'){
      try{
        $deleteResponse=Invoke-AzRestMethod -Method DELETE -Path $budgetPath -ErrorAction Stop
        $deleteStatus=[int]$deleteResponse.StatusCode
        if($deleteStatus -notin @(200,202,204)){throw "Budget DELETE HTTP Status: $deleteStatus"}
        Write-DemoLog ("교육용 Budget 삭제 완료: {0}"-f$Script:State.BudgetName) 'OK'
        Write-Host '기존 구독 Budget은 삭제하지 않았습니다.' -ForegroundColor Green
      }catch{Write-DemoLog ("교육용 Budget 삭제 실패: {0}"-f$_.Exception.Message) 'ERROR';throw}
    }else{Write-DemoLog '교육용 Budget을 유지합니다. 이후 메뉴 15 또는 메뉴 90에서 정리할 수 있습니다.' 'INFO'}
    Pause-Demo
}
function Show-CleanupPreview {
    Show-Title '메뉴 89. Cleanup Preview' '삭제 대상만 표시하며 실제 삭제하지 않습니다.'
    Write-Host "Azure Resource Group : $($Script:State.ResourceGroup)" -ForegroundColor Yellow
    Write-Host "Budget               : $($Script:State.BudgetName)"
    Write-Host "CA Policy ID          : $($Script:State.ConditionalAccessPolicyId)"
    Write-Host "Application ID        : $($Script:State.App.ApplicationId)"
    Write-Host "Service Principal ID  : $($Script:State.App.ServicePrincipalId)"
    Write-Host 'Users:'; $Script:State.UserIds.PSObject.Properties|ForEach-Object{Write-Host " - $($_.Name): $($_.Value)"}
    Write-Host 'Groups:'; $Script:State.GroupIds.PSObject.Properties|ForEach-Object{Write-Host " - $($_.Name): $($_.Value)"}
    Write-Host 'PIM eligibility deletion is attempted through an adminRemove request before user deletion.' -ForegroundColor Yellow
    Pause-Demo
}
function Remove-AllDemoResources {
    Assert-Graph;Assert-Azure
    Show-Title '메뉴 90. 전체 데모 리소스 정리' '이 Launcher의 state에 기록된 Azure 및 Entra 개체만 삭제합니다.'
    Show-CleanupPreview
    if(-not(Confirm-Action '위 모든 데모 리소스를 삭제하시겠습니까?')){Write-DemoLog '정리 취소' 'WARN';return}
    if($Script:State.ConditionalAccessPolicyId){try{Invoke-Graph DELETE "/v1.0/identity/conditionalAccess/policies/$($Script:State.ConditionalAccessPolicyId)" $null;Write-DemoLog 'CA 정책 삭제' 'OK'}catch{Write-DemoLog $_.Exception.Message 'WARN'}}
    if($Script:State.PIM.RoleDefinitionId -and $Script:State.PIM.PrincipalId){try{$b=@{action='adminRemove';principalId=$Script:State.PIM.PrincipalId;roleDefinitionId=$Script:State.PIM.RoleDefinitionId;directoryScopeId='/';justification='KT demo cleanup'};Invoke-Graph POST '/v1.0/roleManagement/directory/roleEligibilityScheduleRequests' $b|Out-Null;Write-DemoLog 'PIM eligible 제거 요청' 'OK'}catch{Write-DemoLog "PIM 제거: $($_.Exception.Message)" 'WARN'}}
    if($Script:State.App.ServicePrincipalId){try{Invoke-Graph DELETE "/v1.0/servicePrincipals/$($Script:State.App.ServicePrincipalId)" $null;Write-DemoLog 'Service Principal 삭제' 'OK'}catch{Write-DemoLog $_.Exception.Message 'WARN'}}
    if($Script:State.App.ApplicationId){try{Invoke-Graph DELETE "/v1.0/applications/$($Script:State.App.ApplicationId)" $null;Write-DemoLog 'App registration 삭제' 'OK'}catch{Write-DemoLog $_.Exception.Message 'WARN'}}
    foreach($p in $Script:State.UserIds.PSObject.Properties){if($p.Value){try{Invoke-Graph DELETE "/v1.0/users/$($p.Value)" $null;Write-DemoLog "사용자 삭제: $($p.Name)" 'OK'}catch{Write-DemoLog $_.Exception.Message 'WARN'}}}
    foreach($p in $Script:State.GroupIds.PSObject.Properties){if($p.Value){try{Invoke-Graph DELETE "/v1.0/groups/$($p.Value)" $null;Write-DemoLog "그룹 삭제: $($p.Name)" 'OK'}catch{Write-DemoLog $_.Exception.Message 'WARN'}}}
    $sid=(Get-AzContext).Subscription.Id
    try{Invoke-AzRestMethod -Method DELETE -Path "/subscriptions/$sid/providers/Microsoft.Consumption/budgets/$($Script:State.BudgetName)?api-version=2023-05-01"|Out-Null;Write-DemoLog 'Budget 삭제' 'OK'}catch{Write-DemoLog 'Budget가 없거나 삭제 권한이 없습니다.' 'WARN'}
    if(Get-AzResourceGroup -Name $Script:State.ResourceGroup -ErrorAction SilentlyContinue){Remove-AzResourceGroup -Name $Script:State.ResourceGroup -Force;Write-DemoLog 'Azure Resource Group 및 내부 리소스 삭제 완료' 'OK'}
    $archive="$($Script:StatePath).deleted-$(Get-Date -Format yyyyMMddHHmmss)";Move-Item $Script:StatePath $archive -Force
    Write-DemoLog "전체 정리 완료. 상태 파일 보관: $archive" 'OK';Show-EvidenceGuide '90';Pause-Demo
}
function Show-Menu {
    Clear-Host
    Write-Host '======================================================================' -ForegroundColor DarkCyan
    Write-Host " KT Microsoft Entra + Azure Practical Demo Launcher v$Script:Version" -ForegroundColor Cyan
    Write-Host '======================================================================' -ForegroundColor DarkCyan
    Write-Host '  1. 사전 점검'
    Write-Host '  2. Azure + Microsoft Graph 로그인'
    Write-Host '  3. State Refresh'
    Write-Host '  4. Entra ID / 테넌트 / 계정 / 구독 / 라이선스 개요'
    Write-Host '  5. 테스트 사용자 3명 + 데모 그룹 생성'
    Write-Host '  6. MFA + 조건부 액세스 정책 (Report-only)'
    Write-Host '  7. 데모 사용자 3명용 Windows 11 VM 생성'
    Write-Host '  8. SSPR 구성 및 문의 대응 실습'
    Write-Host ' 81. 기존 단일 Windows 11 VM 데모 (Legacy/Skip 가능)'
    Write-Host '  9. 디바이스 등록/조인 상태 조회'
    Write-Host ' 10. PIM eligible 관리자 역할'
    Write-Host ' 11. App Service 재사용/생성 + 최소 권한 + 관리자 동의'
    Write-Host ' 12. App 접근 ALLOW/DENY 비교'
    Write-Host ' 13. Key Vault RBAC + Secret 실습'
    Write-Host ' 14. 구독 및 Azure RBAC Scope 실습'
    Write-Host ' 15. Cost query + Budget 실습'
    Write-Host ' 89. Cleanup Preview' -ForegroundColor Yellow
    Write-Host ' 90. 전체 데모 리소스 및 Resource Group 삭제' -ForegroundColor Red
    Write-Host '  0. 종료'
}
Initialize-State
Update-StateSchema
while($true){
  try{
    Show-Menu;$choice=Read-Host 'Select menu'
    switch($choice){
      '1'{Show-Prerequisites};'2'{Connect-DemoServices};'3'{Refresh-State};'4'{Show-TenantOverview};'5'{New-DemoIdentities}
      '6'{New-ConditionalAccessDemo};'7'{New-ThreeUserWindows11VmDemo};'8'{Show-SSPRDemo};'81'{New-Windows11VmDemo};'9'{Show-DeviceStatus};'10'{New-PimDemo}
      '11'{New-AppAccessDemo};'12'{Test-AppAccessDemo};'13'{New-KeyVaultDemo};'14'{Show-SubscriptionRbacDemo};'15'{Show-CostManagementDemo}
      '89'{Show-CleanupPreview};'90'{Remove-AllDemoResources};'0'{break};default{Write-DemoLog '올바른 메뉴 번호를 입력하세요.' 'WARN';Start-Sleep 1}
    }
    if($choice -eq '0'){break}
  }catch{Write-DemoLog $_.Exception.Message 'ERROR';Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray;Pause-Demo '오류를 확인한 후 Enter 키를 누르세요.'}
}
Write-DemoLog 'Launcher 종료' 'INFO'


