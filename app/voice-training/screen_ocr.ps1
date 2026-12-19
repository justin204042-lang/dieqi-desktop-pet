param(
    [string]$ImagePath = "",
    [int]$ExcludeProcessId = 0,
    [string]$Language = "zh-Hans-CN",
    [int]$MaxChars = 3000,
    [string]$OutputPath = ""
)

# Local-only screen OCR helper for Dieqi Pet v2.2.
# Runs under Windows PowerShell 5.1 (which exposes the built-in Windows.Media.Ocr
# WinRT API; PowerShell 7 on this machine does not). It captures ONLY the current
# foreground window to a temporary PNG, reads its text locally, and deletes the
# PNG before returning. No screenshot or OCR text is written to user data or logs.
#
# Optional -ImagePath is for automated tests only; it skips screen capture.

$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }

function Write-Result {
    param([hashtable]$Value)
    if (-not $Value.ContainsKey("ok")) { $Value["ok"] = $true }
    if (-not $Value.ContainsKey("skipped")) { $Value["skipped"] = $false }
    if (-not $Value.ContainsKey("reason")) { $Value["reason"] = "" }
    $json = $Value | ConvertTo-Json -Compress -Depth 4
    if (-not [string]::IsNullOrWhiteSpace($OutputPath)) {
        [System.IO.File]::WriteAllText($OutputPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    }
    else {
        [Console]::Out.WriteLine($json)
    }
}

try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    if (-not ("DieqiScreenNative" -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
namespace DieqiScreen {
    public static class Native {
        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int count);
        [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern IntPtr GetTopWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr hWnd, uint uCmd);
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
        public static string GetTitle(IntPtr hWnd) {
            int length = GetWindowTextLength(hWnd);
            if (length <= 0) return "";
            StringBuilder sb = new StringBuilder(length + 2);
            GetWindowText(hWnd, sb, sb.Capacity);
            return sb.ToString();
        }
        // Some automation/sandbox shells run on a non-input desktop where
        // GetForegroundWindow returns 0 even though normal user-launched
        // processes see the active window. Fall back to the topmost visible
        // titled window in Z-order (never one owned by the pet itself).
        public static IntPtr FindTopVisibleWindow(int excludePid) {
            IntPtr hWnd = GetTopWindow(IntPtr.Zero);
            int guard = 0;
            while (hWnd != IntPtr.Zero && guard < 4096) {
                guard++;
                if (IsWindowVisible(hWnd) && !IsIconic(hWnd) && GetWindowTextLength(hWnd) > 0) {
                    uint pid;
                    GetWindowThreadProcessId(hWnd, out pid);
                    if ((int)pid != excludePid && pid != 0) {
                        RECT r;
                        if (GetWindowRect(hWnd, out r) && (r.Right - r.Left) >= 240 && (r.Bottom - r.Top) >= 160) return hWnd;
                    }
                }
                hWnd = GetWindow(hWnd, 2);
            }
            return IntPtr.Zero;
        }
    }
}
"@
    }
    try { [void][DieqiScreen.Native]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch { try { [void][DieqiScreen.Native]::SetProcessDPIAware() } catch { } }

    $sensitiveProcesses = @(
        "keepass", "keepassxc", "1password", "bitwarden", "lastpass", "dashlane", "enpass",
        "roboform", "protonpass", "keeper", "nordpass", "authenticator", "alipay", "wechatpay",
        "wechat", "weixin", "qq", "tim", "telegram", "discord", "slack", "teams", "ms-teams",
        "feishu", "lark", "dingtalk", "whatsapp", "signal", "skype", "outlook", "thunderbird",
        "foxmail", "explorer", "lockapp", "logonui", "searchhost", "shellexperiencehost"
    )
    $sensitiveTitlePattern = '(?i)(密码|口令|登录|登陆|网上银行|网银|支付|付款|转账|银行卡|信用卡|验证码|私密|隐私|健康档案|身份证|护照|InPrivate|Incognito|Private Browsing|Sign in|Log in|Login|Password|Checkout|Payment|Banking|2FA|Two-factor)'
    $title = ""
    $app = "test-image"
    $processName = "test"
    $captureWidth = 0
    $captureHeight = 0
    $targetPath = $ImagePath
    $temporaryImage = ""

    if ([string]::IsNullOrWhiteSpace($ImagePath)) {
        $hwnd = [DieqiScreen.Native]::GetForegroundWindow()
        if ($hwnd -eq [IntPtr]::Zero) { $hwnd = [DieqiScreen.Native]::FindTopVisibleWindow($ExcludeProcessId) }
        if ($hwnd -eq [IntPtr]::Zero) { Write-Result @{ ok = $true; skipped = $true; reason = "no_foreground_window" }; exit 0 }
        $foregroundPid = [uint32]0
        [void][DieqiScreen.Native]::GetWindowThreadProcessId($hwnd, [ref]$foregroundPid)
        if ($ExcludeProcessId -gt 0 -and [int]$foregroundPid -eq $ExcludeProcessId) {
            Write-Result @{ ok = $true; skipped = $true; reason = "own_window" }; exit 0
        }
        try {
            $foregroundProcess = Get-Process -Id ([int]$foregroundPid) -ErrorAction Stop
            $processName = [string]$foregroundProcess.ProcessName
        }
        catch {
            Write-Result @{ ok = $true; skipped = $true; reason = "unknown_process" }; exit 0
        }
        $normalizedProcess = $processName.ToLowerInvariant()
        foreach ($blocked in $sensitiveProcesses) {
            if ($normalizedProcess -eq $blocked -or $normalizedProcess -like "$blocked*") {
                Write-Result @{ ok = $true; skipped = $true; reason = "sensitive_app"; app = $processName }; exit 0
            }
        }
        $title = [string][DieqiScreen.Native]::GetTitle($hwnd)
        if ($title -match $sensitiveTitlePattern) {
            Write-Result @{ ok = $true; skipped = $true; reason = "sensitive_title"; app = $processName }; exit 0
        }
        if ([DieqiScreen.Native]::IsIconic($hwnd)) {
            Write-Result @{ ok = $true; skipped = $true; reason = "minimized"; app = $processName }; exit 0
        }
        $rect = New-Object DieqiScreen.Native+RECT
        if (-not [DieqiScreen.Native]::GetWindowRect($hwnd, [ref]$rect)) {
            Write-Result @{ ok = $true; skipped = $true; reason = "no_window_rect"; app = $processName }; exit 0
        }
        $virtual = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $left = [Math]::Max([int]$rect.Left, [int]$virtual.Left)
        $top = [Math]::Max([int]$rect.Top, [int]$virtual.Top)
        $right = [Math]::Min([int]$rect.Right, [int]$virtual.Right)
        $bottom = [Math]::Min([int]$rect.Bottom, [int]$virtual.Bottom)
        $captureWidth = $right - $left
        $captureHeight = $bottom - $top
        if ($captureWidth -lt 240 -or $captureHeight -lt 160) {
            Write-Result @{ ok = $true; skipped = $true; reason = "window_too_small"; app = $processName; title = $title }; exit 0
        }
        # Keep very large (multi-monitor / 4K+) captures bounded so OCR and memory stay modest.
        $maxWidth = 2560
        $maxHeight = 1600
        $scale = 1.0
        if ($captureWidth -gt $maxWidth) { $scale = [Math]::Min($scale, $maxWidth / $captureWidth) }
        if ($captureHeight -gt $maxHeight) { $scale = [Math]::Min($scale, $maxHeight / $captureHeight) }
        $bitmapWidth = [int][Math]::Round($captureWidth * $scale)
        $bitmapHeight = [int][Math]::Round($captureHeight * $scale)
        $temporaryImage = Join-Path $env:TEMP ("dieqi-screen-{0}.png" -f [Guid]::NewGuid().ToString("N"))
        $bitmap = New-Object System.Drawing.Bitmap($bitmapWidth, $bitmapHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        try {
            $graphics.CopyFromScreen($left, $top, 0, 0, (New-Object System.Drawing.Size($bitmapWidth, $bitmapHeight)), [System.Drawing.CopyPixelOperation]::SourceCopy)
            $bitmap.Save($temporaryImage, [System.Drawing.Imaging.ImageFormat]::Png)
        }
        finally {
            $graphics.Dispose()
            $bitmap.Dispose()
        }
        $targetPath = $temporaryImage
        $app = $processName
    }
    else {
        if (-not (Test-Path -LiteralPath $ImagePath)) { throw "Test image not found: $ImagePath" }
    }

    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [void][Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
    [void][Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]
    [void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
    [void][Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
    $asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    } | Select-Object -First 1)
    function Await-WinRt {
        param($Operation, [Type]$ResultType)
        $method = $asTaskGeneric.MakeGenericMethod($ResultType)
        $task = $method.Invoke($null, @($Operation))
        [void]$task.Wait(-1)
        return $task.Result
    }

    $file = Await-WinRt ([Windows.Storage.StorageFile]::GetFileFromPathAsync($targetPath)) ([Windows.Storage.StorageFile])
    $stream = Await-WinRt ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    try {
        $decoder = Await-WinRt ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $softwareBitmap = Await-WinRt ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        $recognizerLanguage = New-Object Windows.Globalization.Language($Language)
        $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($recognizerLanguage)
        if ($null -eq $engine) { $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages() }
        if ($null -eq $engine) {
            Write-Result @{ ok = $false; skipped = $true; reason = "ocr_unavailable"; error = "Windows OCR is not available. Install a language OCR pack (Settings > Time & language > Language & region)."; app = $app }; exit 0
        }
        $ocr = Await-WinRt ($engine.RecognizeAsync($softwareBitmap)) ([Windows.Media.Ocr.OcrResult])
        $lines = @()
        foreach ($line in $ocr.Lines) {
            $lineText = [string]$line.Text
            if (-not [string]::IsNullOrWhiteSpace($lineText)) { $lines += $lineText.Trim() }
        }
        $text = ($lines -join "`n")
        # Windows OCR often inserts spaces between CJK glyphs; remove only CJK-to-CJK spaces.
        $text = [regex]::Replace($text, '(?<=[\u3400-\u9fff])\s+(?=[\u3400-\u9fff])', '')
        $text = [regex]::Replace($text, '[ \t]{2,}', ' ')
        $text = $text.Trim()
        if ($MaxChars -gt 0 -and $text.Length -gt $MaxChars) { $text = $text.Substring(0, $MaxChars) }
        Write-Result @{
            ok = $true
            skipped = $false
            reason = ""
            app = $app
            process = $processName
            title = $title
            text = $text
            language = [string]$engine.RecognizerLanguage.LanguageTag
            lineCount = $lines.Count
            width = $captureWidth
            height = $captureHeight
            capturedAt = (Get-Date).ToString("o")
        }
    }
    finally {
        if ($null -ne $stream) { try { $stream.Dispose() } catch { } }
    }
}
catch {
    Write-Result @{ ok = $false; skipped = $false; reason = "error"; error = [string]$_.Exception.Message }
    exit 1
}
finally {
    if (-not [string]::IsNullOrWhiteSpace($temporaryImage) -and (Test-Path -LiteralPath $temporaryImage)) {
        Remove-Item -LiteralPath $temporaryImage -Force -ErrorAction SilentlyContinue
    }
}
