# ProxyCertAudit
# Proxy Root CA Audit Tool (使用 PowerShell 5.1)

## 📌 專案目的

本專案提供一套 **適用於 Windows AD 環境、PowerShell 5.1** 的企業級稽核腳本，用於快速檢核各端點是否已正確匯入 **Proxy Root CA 憑證**（例如用於 SSL Inspection 的 ProxyrootCA.crt）。

此工具設計目標為：

- 驗證 Proxy 升級/換憑證後的端點合規狀態
- 提供可交付之 **稽核證據（CSV 報表）**
- 支援大量端點且避免單點卡死
- 與 AD GPO 部署流程互補（非取代）

---

## 🏗 架構設計概念

```
Active Directory
   ↓
限制 OU / Enabled Computer
   ↓
Online 檢測 (Ping)
   ↓
WinRM 可管性預檢
   ↓
RunspacePool 平行稽核
   ↓
Root CA Thumbprint 驗證
   ↓
(選用) 補救安裝
   ↓
CSV 報表 + 統計
```

✅ 適用 **PowerShell 5.1**（未使用 ForEach-Object -Parallel）

✅ 採用 **RunspacePool** 提供高效平行處理

---

## ✅ 核心功能

- ✔ 指定 **OU 範圍** 掃描
- ✔ 僅掃描 **Online 且 WinRM Ready** 的端點（大幅提速）
- ✔ 以憑證 **Thumbprint** 作為唯一驗證依據（避免誤判）
- ✔ 主/中繼憑證 Subject 比對輔助偵測（WRONG_CERT）
- ✔ 可選擇自動補救（AutoRemediate）
- ✔ 輸出 UTF-8 CSV，可直接用於稽核/主管報告

---

## 📂 檔案說明

| 檔案 | 說明 |
|---|---|
| ProxyCertAudit.ps1 | 主稽核腳本（支援 PowerShell 5.1） |
| ProxyrootCA.crt | Proxy 新 Root CA 憑證（由管理者提供） |
| README.md | 本說明文件 |

---

## ⚙️ 執行需求

| 項目 | 需求 |
|---|---|
| PowerShell | Windows PowerShell 5.1 |
| 模組 | ActiveDirectory |
| 權限 | 網域使用者（稽核）<br>Local Administrator（AutoRemediate） |
| 網路 | WinRM 啟用（TCP 5985/5986） |

> ⚠️ **AutoRemediate 模式需本機系統管理員權限**

---

## ▶ 使用方式

### 1️⃣ 基本稽核（唯讀）

```powershell
powershell.exe -ExecutionPolicy Bypass -File ProxyCertAudit.ps1 \
  -CertThumbprint "<NEW_ROOT_CA_THUMBPRINT>"
```

### 2️⃣ 指定 OU 範圍

```powershell
-SearchBase "OU=Workstations,DC=example,DC=com"
```

### 3️⃣ 啟用自動補救（謹慎使用）

```powershell
-AutoRemediate
```

---

## 📊 輸出結果說明

| Computer | Status |
|---|---|
| PC-001 | OK |
| PC-015 | MISSING |
| PC-023 | REMEDIATED |
| PC-088 | WRONG_CERT |
| PC-120 | OFFLINE_OR_ERROR |

### Status 定義

| 狀態 | 說明 |
|---|---|
| OK | 已安裝正確 Root CA |
| WRONG_CERT | 有 ProxyrootCA 名稱但 Thumbprint 不符 |
| MISSING | 未安裝 Root CA |
| REMEDIATED | 偵測缺失並已自動補安 |
| REMEDIATE_FAILED | 補救失敗（權限/存取問題） |
| OFFLINE_OR_ERROR | 無回應 / WinRM存取失敗 |

---

## 🔐 設計原則與安全考量

- ✅ GPO 為 **主要部署機制**，本工具僅用於「驗證與例外補救」
- ✅ 不修改使用者憑證存放區（僅 LocalMachine\\Root）
- ✅ 不寫入 AD、不變更 GPO
- ✅ 適合於 Proxy 換憑證、稽核、內控查核情境

---

## 🧾 稽核交付說法（範例）

> Proxy Root CA 已透過 AD GPO 部署完成，並以自動化稽核工具驗證端點實際憑證狀態。  \
> 稽核結果顯示，目前 Online 且可管理端點均已完成憑證更新，僅剩離線設備列為資產控管清冊。

---

## 🛠 後續可擴充方向（不含於本專案）

- CRL / Chain Validity 檢查
- SCCM / Intune Compliance Script
- Scheduled Task 定期稽核
- Server OU 分離稽核

---

## 📄 授權

本專案為 **Internal Use Script**，可依組織政策自行修改與使用。

---

## ✉ 聯絡 / 貢獻

如需調整或擴充，請透過 Issue / Pull Request 提出建議。
