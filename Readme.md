# Microsoft Entra ID + Azure Practical Demo Launcher

**PowerShell 기반 Microsoft Entra ID 및 Azure 실습 교육 프로젝트**  
Version: **v2.5.9.2 Final** · Language: **한국어** · 

> **교육 및 테스트 전용**: Microsoft Entra ID 테넌트와 Azure 구독의 실제 개체를 생성, 수정, 삭제합니다. 운영 테넌트가 아닌 별도 실습 환경에서 사용하세요.

## 프로젝트 소개

이 프로젝트는 Microsoft Entra ID의 ID 관리, 인증 정책, 디바이스, 특권 접근, 애플리케이션 접근 제어와 Azure의 역할 기반 접근 제어(RBAC), Key Vault, 비용 관리를 하나의 대화형 PowerShell 메뉴에서 실습하도록 만든 데모 런처입니다. 각 메뉴는 콘솔 결과와 함께 Azure Portal 및 Microsoft Entra 관리 센터에서 확인할 항목을 안내합니다.

<img width="1536" height="1024" alt="Entra-Azure-Practical-Training" src="https://github.com/user-attachments/assets/695f780d-8775-4301-a507-3c71bf8f7da7" />

**주요 학습 목표**
- Entra 테넌트, 사용자, 그룹, 라이선스와 Azure 구독의 관계 이해
- 다단계 인증(MFA)과 조건부 액세스(Conditional Access) 평가
- 셀프 서비스 암호 재설정(SSPR) 준비 상태 확인
- Windows 11 Azure VM과 Microsoft Entra 로그인 및 디바이스 상태 비교
- Privileged Identity Management(PIM) Eligible 역할 실습
- App Registration, Enterprise Application, App Role Assignment, App Service 인증 비교
- Key Vault, Managed Identity, Private Endpoint와 Azure RBAC 실습
- Cost Management 비용 조회, 교육용 Budget 및 정리 절차 학습

## 사전 요구 사항

| 항목 | 요구 사항 |
|---|---|
| 실행 환경 | Windows PowerShell 5.1 또는 PowerShell 7.x (Windows 실습 환경 권장) |
| Microsoft Entra | 실습용 테넌트, 사용자/그룹/앱/조건부 액세스/PIM 작업에 필요한 관리자 권한 및 Graph 동의 |
| Azure | 활성 구독, 리소스 생성/역할 할당/삭제 및 비용 조회 권한 |
| 라이선스 | Conditional Access에 적절한 Entra ID P1, PIM에 적절한 P2 또는 Entra ID Governance 등 기능별 라이선스 확인 |
| 모듈 | Az.Accounts, Az.Resources, Az.Compute, Az.Network, Az.KeyVault, Az.PrivateDns, Az.Websites, Microsoft.Graph.Authentication |
| 비용 | Windows 11 VM, Public IP, App Service, Key Vault, Private Endpoint 등에서 요금 발생 가능 |

런처는 일부 누락된 PowerShell 모듈을 현재 사용자 범위에 설치하도록 확인을 요청합니다. Microsoft Graph의 `User.ReadWrite.All`, `Group.ReadWrite.All`, `Application.ReadWrite.All`, `AppRoleAssignment.ReadWrite.All`, `Directory.Read.All`, `Policy.ReadWrite.ConditionalAccess`, `RoleManagement.ReadWrite.Directory`, `AuditLog.Read.All`, `Organization.Read.All` 등의 위임 권한을 요청합니다. 실제 권한 승인 가능 여부는 계정 역할 및 테넌트 정책에 따라 달라집니다.

## 빠른 시작

1. 저장소의 런처 파일을 내려받아 `.ps1` 확장자로 저장합니다. 원본 배포명이 `.ps1.txt`인 경우 **파일 이름을 변경**해야 합니다.
2. PowerShell에서 런처가 있는 폴더로 이동합니다.
3. 아래 예시의 테넌트 ID, 구독 ID, 사용자 도메인을 **본인 실습 환경 값으로 교체**합니다.

```powershell
$Launcher = '.\Entra-Azure-Practical-Demo-Launcher-v2.5.9.2-Final_Github.ps1'
& $Launcher -TenantId '<YOUR-TENANT-ID>' -SubscriptionId '<YOUR-SUBSCRIPTION-ID>' -UserDomain 'contoso.onmicrosoft.com' -Location 'koreacentral' -DemoPrefix 'kt-entra-demo'
```

4. 메뉴 `1`에서 사전 점검, `2`에서 Azure 및 Microsoft Graph 로그인을 진행합니다.
5. 메뉴 `4`에서 테넌트·구독·라이선스를 확인한 다음 실습 목적에 맞는 메뉴를 선택합니다.

> **주의:** 예시의 `<...>` 값은 실제 값이 아닙니다. `contoso.onmicrosoft.com`도 예시 도메인입니다. 기존 상태 파일이 있다면 새 실행 인수와 별개로 이전 실행 상태가 재사용될 수 있으므로 테넌트·구독·리소스 그룹을 확인하세요.

## 메뉴 안내

| 메뉴 | 실습 | 핵심 확인 항목 |
|---|---|---|
| 1 | 사전 점검 | PowerShell 버전, 모듈, 환경 |
| 2 | Azure + Microsoft Graph 로그인 | Tenant/Subscription 일치 여부 |
| 3 | State Refresh | 기존 데모 개체 재조회 및 상태 저장 |
| 4 | 테넌트·계정·구독·라이선스 | Entra와 Azure 경계 |
| 5 | 테스트 사용자 3명 및 그룹 | Allowed, Denied, PIM Operator 사용자 |
| 6 | MFA + Conditional Access | **Report-only** 정책, What If, 로그인 로그 |
| 7 | Windows 11 VM 3대 | 공유 VNet/Subnet, AADLoginForWindows, VM 로그인 역할 |
| 8 | SSPR | 파일럿 그룹, 등록 상태 조회, 포털 수동 설정 |
| 81 | 레거시 단일 Windows 11 VM | 선택 실습, 3대 VM 경로와 구분 |
| 9 | 디바이스 등록/조인 | Entra Devices, `dsregcmd /status` |
| 10 | PIM | User Administrator Eligible/Active/Pending 상태 |
| 11 | App Service + Enterprise Application | 앱 등록, Easy Auth, User.Read, 관리자 동의 |
| 12 | App ALLOW/DENY | **역할 배정 모델 검증**; 실제 로그인 성공/실패의 자동 검증은 아님 |
| 13 | Key Vault | Azure RBAC, Secret, 필요 시 Private Endpoint + Managed Identity |
| 14 | Azure RBAC Scope | Entra 관리자 역할과 Azure RBAC 비교 |
| 15 | Cost Management | 월 누적 비용, 월 10 USD 교육용 Budget, 80% 알림 |
| 89 | Cleanup Preview | 삭제 예정 개체 확인, 실제 삭제 없음 |
| 90 | Cleanup | 확인 후 데모 개체 및 리소스 그룹 삭제 시도 |
| 0 | 종료 | 런처 종료 |

**권장 실습 흐름:** `1 → 2 → 4 → 5 → 6 → 7 → 8 → 9 → 10 → 11 → 12 → 13 → 14 → 15 → 89 → 90`. 메뉴 `81`은 선택적인 레거시 경로입니다. 메뉴 13의 Private Endpoint 경로는 메뉴 7의 `win11allow` VM과 공유 VNet을 사용합니다.

## 설계와 검증 포인트

- **Conditional Access:** 메뉴 6은 MFA 정책을 `enabledForReportingButNotEnforced`로 생성합니다. 실제 강제 적용 정책이 아닙니다.
- **SSPR:** 메뉴 8은 등록 정보 조회 및 포털 설정 안내를 수행합니다. SSPR 정책 범위 지정 자체는 포털에서 수동으로 수행합니다.
- **PIM:** 기존 Active, Eligible, Pending 상태를 조회하고 필요한 경우에만 Eligible 요청을 생성하려고 합니다. 역할 활성화는 별도 단계입니다.
- **애플리케이션 접근:** 메뉴 12의 PASS는 App Role Assignment 상태 비교 결과입니다. 웹 브라우저 로그인 결과까지 보장하지 않습니다.
- **Key Vault:** Public Network Access 설정에 따라 운영자 데이터 평면 경로 또는 Private Endpoint/Managed Identity 경로로 분기합니다. 조직 정책과 사전 네트워크 구성에 따라 성공 여부가 달라집니다.
- **비용:** Budget은 알림용이며 리소스를 자동 중지하거나 비용을 차단하지 않습니다.

## 상태 관리와 Cleanup

런처 폴더에 `KT-Entra-Demo-State.json`과 타임스탬프가 포함된 `KT-Entra-Demo-*.log` 파일이 생성됩니다. 상태 파일에는 테넌트/구독/리소스 식별자 등이 포함될 수 있으므로 **GitHub에 커밋하지 마세요.** 암호 및 Key Vault Secret 값은 상태 파일에 저장하도록 설계되어 있지 않습니다.

- `3`: 기존 상태의 개체를 다시 조회합니다. 완전한 복구를 보장하지 않으므로 실행 전 상태 파일을 백업하세요.
- `89`: 삭제 대상 목록을 미리 보여줍니다.
- `90`: `YES` 확인 후 상태에 기록된 사용자, 그룹, 앱, CA 정책, PIM 요청, Budget 및 데모 리소스 그룹 삭제를 시도합니다.
- 일부 Graph 삭제 실패는 경고로 처리되며, 상태 파일이 `.deleted-...`로 이동할 수 있습니다. **Cleanup 성공 메시지가 잔여 개체 0건을 보장하지 않습니다.** Azure Portal과 Entra 관리 센터에서 재확인하세요.

권장 `.gitignore` 예시:

```gitignore
KT-Entra-Demo-State.json
KT-Entra-Demo-State.json.deleted-*
KT-Entra-Demo-*.log
*.secret
*.pfx
```

## 공개 버전 사용 시 주의사항

1. 소스 전체에서 실제 Tenant ID, 사용자 계정, 고객명, 구독 ID 및 기타 환경 식별자를 확인하세요. **기본 매개변수뿐 아니라 `.NOTES` 헤더도 검사**해야 합니다.
2. `kt-entra-demo`, `KT Demo` 등은 현재 코드의 기본 실습 명칭입니다. `-DemoPrefix`만 변경해도 모든 하드코딩된 이름이 변경되지는 않습니다.
3. 메뉴 3의 사용자 State Refresh는 최초 `allow`/`deny`/`pim` 키와 다르게 복구할 수 있습니다. 복구된 ID를 확인한 뒤 후속 메뉴를 진행하세요.
4. 메뉴 11은 같은 리소스 그룹의 기존 Web App을 재사용할 수 있습니다. **실습 전용 리소스 그룹**에서만 실행하세요.
5. 메뉴 5와 6 등 일부 생성 메뉴는 반복 실행 시 중복 개체를 만들 수 있습니다. 전체 메뉴의 멱등성은 보장되지 않습니다.
6. Windows 11 VM 이미지, 지역별 SKU/쿼터, Entra 라이선스, Graph 동의 및 조직 정책에 따라 일부 메뉴는 실행되지 않을 수 있습니다.
7. 실제 고객 데이터, 스크린샷, 상태 파일, 로그, 자격 증명은 공개 저장소에 업로드하지 마세요.

## 범위 및 면책

이 프로젝트는 학습·시연용 샘플이며 운영 환경용 자동화 제품이 아닙니다. 현재 문서는 제공된 **v2.5.9.2 Final 소스에 대한 정적 검토**를 기반으로 하며, 모든 환경에서의 성공 또는 완전한 Cleanup을 보증하지 않습니다. Microsoft의 공식 제품이나 공식 지원 도구가 아닙니다. 라이선스 파일은 저장소 소유자가 별도로 선택하고 추가해야 합니다.

---

**언어:** [English](README_EN.md) · **기술:** PowerShell · Microsoft Graph · Azure PowerShell · Microsoft Entra ID · Azure
