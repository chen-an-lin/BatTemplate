# BatTemplate

給 Windows 工作排程器使用的 bat 排程範本。程式與設定分離：**bat 只寫邏輯，所有可調整的值都放在 `config\*.ini`**。

## 目錄結構

```
BatTemplate\
├─ config\
│  ├─ global.ini                 全域設定 (log 路徑、排程資料夾、執行身分…)
│  ├─ global.local.ini           (選用) 本機覆蓋，不進版控
│  └─ jobs\
│     ├─ <job名稱>.ini            各 job 的設定，檔名與 bat 同名
│     └─ <job名稱>.local.ini      (選用) 本機覆蓋，不進版控
├─ jobs\                         排程要執行的 bat
│  ├─ _template.bat              新 job 範本
│  ├─ backup_folder.bat          robocopy 目錄備份 (可依日期保留 N 天)
│  ├─ cleanup_files.bat          刪除超過 N 天的舊檔
│  ├─ check_disk.bat             磁碟剩餘空間檢查
│  ├─ check_service.bat          Windows 服務檢查 / 自動啟動
│  └─ check_url.bat              網站 / API HTTP 健康檢查
├─ lib\                          共用函式 (一般不需修改)
│  ├─ init.bat                   初始化、依序載入設定檔
│  ├─ load_config.bat            讀取 KEY=VALUE 設定檔
│  ├─ log.bat                    寫 log (畫面 + 檔案 + 事件檢視器)
│  ├─ require.bat                檢查必要設定是否存在
│  └─ sleep.bat                  等待 N 秒 (排程中可用)
├─ tools\
│  ├─ register_task.bat          依設定檔註冊到工作排程器
│  ├─ unregister_task.bat        移除排程
│  └─ list_tasks.bat             列出排程與上次執行結果
└─ logs\                         執行 log：<job名稱>_<yyyyMMdd>.log
```

## 設定檔

格式為 `KEY=VALUE`，一行一個：

```ini
# 註解以 # 或 ; 開頭，[區段] 僅供閱讀、會被忽略
LOG_DIR=%BASE_DIR%\logs
TARGET_DIRS=D:\App\logs;D:\App\temp
```

- 等號兩側**不要加空白**，值**不需要引號**（路徑含空白也一樣）
- 多個值以 `;` 分隔
- 可引用先前已定義的變數，例如 `%BASE_DIR%`（專案根目錄）、`%LOG_DIR%`
- 值中需要字面的 `%` 時寫成 `%%%%`

### 載入順序（後者覆蓋前者）

1. `config\global.ini`
2. `config\global.local.ini`
3. `config\jobs\<job名稱>.ini`
4. `config\jobs\<job名稱>.local.ini`

同一套程式部署到多台主機時，共用的值寫在 `.ini` 進版控，各主機不同的路徑寫在 `.local.ini`（已加入 `.gitignore`）。

## 新增一個 job

1. 複製 `jobs\_template.bat` 為 `jobs\my_job.bat`
2. 建立 `config\jobs\my_job.ini`，寫入設定與排程設定
3. 在 bat 中用 `require.bat` 列出必要設定，用 `%KEY%` 取值
4. 手動執行測試：`jobs\my_job.bat`，檢查 `logs\my_job_yyyyMMdd.log`
5. 註冊排程：`tools\register_task.bat my_job`

## 註冊到工作排程器

最簡單的方式：在 `tools\register_task.bat` 上**按右鍵 →「以系統管理員身分執行」**，依選單輸入 job 名稱。`unregister_task.bat` 也一樣。

或以**系統管理員身分**開啟命令提示字元：

```bat
tools\register_task.bat check_disk     :: 註冊單一 job
tools\register_task.bat --all          :: 註冊所有 job (底線開頭的除外)
tools\list_tasks.bat                   :: 查看狀態與上次結果
tools\unregister_task.bat check_disk   :: 移除
tools\unregister_task.bat --all        :: 移除全部 job
```

排程頻率寫在各 job 的 ini：

| 設定 | 說明 | 範例 |
|---|---|---|
| `TASK_SCHEDULE` | MINUTE / HOURLY / DAILY / WEEKLY / MONTHLY / ONSTART | `DAILY` |
| `TASK_MODIFIER` | 間隔 | `MINUTE` + `5` = 每 5 分鐘 |
| `TASK_START_TIME` | 開始時間 | `02:00` |
| `TASK_DAYS` | WEEKLY 用 `MON,FRI`；MONTHLY 用 `1` | `MON,WED,FRI` |

排程預設以 `SYSTEM` 身分執行（`global.ini` 的 `TASK_RUN_AS`）。若 job 需要存取網路磁碟，SYSTEM 通常沒有權限，請改在工作排程器 GUI 中設定服務帳號；**不要把密碼寫進設定檔**。

> **看不到排程？** 以 SYSTEM 執行的排程，一般權限開啟的工作排程器不會顯示。請用**系統管理員身分**開啟工作排程器，展開「工作排程器程式庫 → BatTemplate」。`list_tasks.bat` 也需要系統管理員身分執行才看得到。

## Log 異常通報 (alert_log)

`jobs\alert_log.bat` 每分鐘掃描 log **新增的內容**，出現 `[ERROR]` 就發送通知。設定在 `config\jobs\alert_log.ini`，掃描邏輯在 `lib\alert_log.ps1`。

1. 設定 `NOTIFY_METHOD`：`EMAIL`、`TEAMS` 或 `SLACK`（預設 `LOGONLY` 只寫 log，不發送）
2. EMAIL 填 `SMTP_SERVER`、`MAIL_FROM`、`MAIL_TO`；TEAMS / SLACK 把 Webhook 網址貼到 `config\webhook_url.txt`（不進版控）
3. 測試發送：`jobs\alert_log.bat --test`
4. 註冊排程：`tools\register_task.bat alert_log`

- 第一次執行只記錄目前位置，不會通報舊的錯誤
- 同一個問題在 `REPEAT_HOURS` 小時內只通報一次（比對時忽略時間、百分比與容量數字）
- 發送失敗時不會更新進度，下次執行會重送
- 排程沒有執行就不會產生 log，這種情況 alert_log **不會發現**

## 回傳碼

所有 job 統一回傳碼，工作排程器的「上次執行結果」可直接判斷：

| 回傳碼 | 意義 |
|---|---|
| 0 | 成功 / 正常 |
| 1 | 執行失敗或檢查結果異常 |
| 2 | 設定錯誤（缺少設定、設定檔不存在） |

設定 `EVENTLOG_ENABLED=1` 後，ERROR 等級的 log 也會寫入事件檢視器「應用程式」記錄（來源 `BatTemplate`），可交給監控系統告警。

## 撰寫注意事項

- **.bat 檔內不要使用中文**（註解與訊息一律英文）。cmd.exe 讀取含 UTF-8 中文的 bat 時，可能算錯行的位置，把半行註解當成指令執行，出現 `'...' is not recognized` 之類的錯誤；是否發生取決於執行環境，很難事先測出
- 中文可以放在 **.ini 設定檔**（以 UTF-8 儲存）與 README，不受影響
- 換行必須是 **CRLF**（`.gitattributes` 已設定），LF 會讓 `goto` / `call :label` 失效
- 等待請用 `lib\sleep.bat`，排程背景執行時 `timeout` 指令會失敗
- 排程的工作目錄是 `C:\Windows\System32`，路徑一律用 `%~dp0`、`%BASE_DIR%` 等絕對路徑
- `log.bat` 會把 ERRORLEVEL 重設為 0，指令結果請先存到變數再寫 log
- 傳給 `log.bat` 的訊息要顯示 `%` 時寫成 `%%%%`
