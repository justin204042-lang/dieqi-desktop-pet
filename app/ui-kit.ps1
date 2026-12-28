# =====================================================================
# 蝶祈桌宠 · UI 改版组件库（2026-12-27）
# 设计语言：简约 + 轻手绘卡通（暖白纸感底 + 单一强调色 + 2px 手绘描边）
#   paper      #FBF8F4   桌面/画布纸感底
#   surface    #FFFCF9   卡片/窗口纸白
#   soft       #F5EDE8   柔和次级底（消息、列表行）
#   ink        #2E2626   主文字 + 2px 描边
#   muted      #857A76   次级/辅助文字
#   line       #E2D6D0   细分隔线
#   accent     #D9535F   唯一活力强调色
#   accentSoft #FCE9EA   强调浅底（选中态、用户气泡、按钮）
#
# 说明：本文件在 dieqi-pet.ps1 的原界面函数全部定义之后加载（见主脚本调用处），
#       用同名函数覆盖旧界面实现；原 v2.4.0 界面代码仍保留在主脚本中，
#       方便对照与回退（git 基线 tag: pre-ui-redesign-2026-12-27 / main @ cfa31bc）。
# =====================================================================

$script:UiPal = @{
    Paper      = [System.Drawing.Color]::FromArgb(251, 248, 244)
    Surface    = [System.Drawing.Color]::FromArgb(255, 252, 249)
    Soft       = [System.Drawing.Color]::FromArgb(245, 237, 232)
    Ink        = [System.Drawing.Color]::FromArgb(46, 38, 38)
    Muted      = [System.Drawing.Color]::FromArgb(133, 122, 118)
    Line       = [System.Drawing.Color]::FromArgb(226, 214, 208)
    Accent     = [System.Drawing.Color]::FromArgb(217, 83, 95)
    AccentSoft = [System.Drawing.Color]::FromArgb(252, 233, 234)
    White      = [System.Drawing.Color]::White
}
$script:UiFontCache = @{}
$script:UiInstalledFamilies = $null
$script:UiFontFamilyName = ""

# ---------- 原生控件（C# 双缓冲自绘，避免闪烁与锯齿） ----------
if (-not ("DieqiUi.UiRoundPanel" -as [type])) {
    $uiCSharpSource = @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace DieqiUi
{
    public static class UiGeom
    {
        public static GraphicsPath RoundRect(RectangleF r, float radius)
        {
            float minSide = Math.Min(r.Width, r.Height);
            float d = radius * 2f;
            if (d > minSide) d = minSide;
            if (d < 1f) d = 1f;
            GraphicsPath p = new GraphicsPath();
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }
    }

    public class UiRoundPanel : Panel
    {
        public int Radius { get; set; }
        public Color FillColor { get; set; }
        public Color StrokeColor { get; set; }
        public float StrokeWidth { get; set; }
        public bool Highlight { get; set; }
        public Color HighlightColor { get; set; }
        public int ShadowOffset { get; set; }
        public Color ShadowColor { get; set; }

        public UiRoundPanel()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
            Radius = 12;
            FillColor = Color.FromArgb(255, 252, 249);
            StrokeColor = Color.FromArgb(46, 38, 38);
            StrokeWidth = 2f;
            HighlightColor = Color.FromArgb(217, 83, 95);
            ShadowOffset = 0;
            ShadowColor = Color.FromArgb(24, 46, 38, 38);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float sw = StrokeWidth;
            float inset = sw > 0.01f ? sw / 2f : 0f;
            RectangleF rect = new RectangleF(inset, inset, Math.Max(1f, Width - (inset * 2f)), Math.Max(1f, Height - (inset * 2f)));
            using (GraphicsPath path = UiGeom.RoundRect(rect, Radius))
            {
                if (ShadowOffset > 0)
                {
                    using (GraphicsPath sp = UiGeom.RoundRect(new RectangleF(rect.X + ShadowOffset, rect.Y + ShadowOffset, rect.Width, rect.Height), Radius))
                    {
                        using (SolidBrush sb = new SolidBrush(ShadowColor)) g.FillPath(sb, sp);
                    }
                }
                if (FillColor.A > 0)
                {
                    using (SolidBrush b = new SolidBrush(FillColor)) g.FillPath(b, path);
                }
                if (sw > 0.01f)
                {
                    Color sc = Highlight ? HighlightColor : StrokeColor;
                    if (sc.A > 0)
                    {
                        using (Pen p = new Pen(sc, sw))
                        {
                            p.LineJoin = LineJoin.Round;
                            g.DrawPath(p, path);
                        }
                    }
                }
            }
            base.OnPaint(e);
        }
    }

    public static class UiText
    {
        public static SizeF Measure(string text, Font font, float width)
        {
            if (string.IsNullOrEmpty(text)) return SizeF.Empty;
            using (Bitmap bmp = new Bitmap(1, 1))
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                using (StringFormat fmt = new StringFormat())
                {
                    fmt.FormatFlags = StringFormatFlags.LineLimit;
                    fmt.Trimming = StringTrimming.None;
                    return g.MeasureString(text, font, new SizeF(Math.Max(8f, width), 8000f), fmt);
                }
            }
        }
    }

    // 逐像素分层窗口：用于气泡等纯自绘浮层。整张位图带 alpha 通道一次性提交给 DWM 合成，
    // 圆角/尖角边缘是真正的抗锯齿半透明像素（不是 Region 二值裁剪），且每次更新是原子替换，不会闪。
    public class UiLayeredOverlay : Form
    {
        private const int WS_EX_LAYERED = 0x00080000;
        private const int WS_EX_TOOLWINDOW = 0x00000080;
        private const int ULW_ALPHA = 2;
        private const byte AC_SRC_OVER = 0x00;
        private const byte AC_SRC_ALPHA = 0x01;

        [StructLayout(LayoutKind.Sequential)]
        private struct POINT { public int X; public int Y; }

        [StructLayout(LayoutKind.Sequential)]
        private struct SIZE { public int cx; public int cy; }

        [StructLayout(LayoutKind.Sequential, Pack = 1)]
        private struct BLENDFUNCTION
        {
            public byte BlendOp;
            public byte BlendFlags;
            public byte SourceConstantAlpha;
            public byte AlphaFormat;
        }

        [DllImport("user32.dll")] private static extern IntPtr GetDC(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr hdcDst, ref POINT pptDst, ref SIZE psize, IntPtr hdcSrc, ref POINT pptSrc, int crKey, ref BLENDFUNCTION pblend, int dwFlags);
        [DllImport("gdi32.dll")] private static extern IntPtr CreateCompatibleDC(IntPtr hdc);
        [DllImport("gdi32.dll")] private static extern bool DeleteDC(IntPtr hdc);
        [DllImport("gdi32.dll")] private static extern IntPtr SelectObject(IntPtr hdc, IntPtr hObject);
        [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr hObject);

        public UiLayeredOverlay()
        {
            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            TopMost = true;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            SetStyle(ControlStyles.Opaque | ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint, true);
        }

        protected override bool ShowWithoutActivation { get { return true; } }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ExStyle |= WS_EX_LAYERED | WS_EX_TOOLWINDOW;
                return cp;
            }
        }

        protected override void OnPaintBackground(PaintEventArgs e) { }

        [StructLayout(LayoutKind.Sequential)]
        private struct BITMAPINFOHEADER
        {
            public int biSize;
            public int biWidth;
            public int biHeight;
            public short biPlanes;
            public short biBitCount;
            public int biCompression;
            public int biSizeImage;
            public int biXPelsPerMeter;
            public int biYPelsPerMeter;
            public int biClrUsed;
            public int biClrImportant;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct BITMAPINFO
        {
            public BITMAPINFOHEADER bmiHeader;
            public int bmiColors0;
        }

        [DllImport("gdi32.dll")] private static extern IntPtr CreateDIBSection(IntPtr hdc, ref BITMAPINFO pbmi, uint usage, out IntPtr bits, IntPtr hSection, uint offset);
        [DllImport("kernel32.dll", EntryPoint = "RtlMoveMemory")] private static extern void CopyMemory(IntPtr dest, IntPtr src, int length);

        // 提交 32bpp 预乘 ARGB 位图。不能用 Bitmap.GetHbitmap：它会把 alpha 丢掉，
        // 结果整个窗口矩形变成不透明白底（气泡四角出现白框）。这里直接建 32bpp DIB，
        // 把预乘后的像素逐行拷进去再 UpdateLayeredWindow，四角才是真正透明的。
        public void SetSurface(Bitmap bitmap)
        {
            if (IsDisposed || bitmap == null) return;
            if (!IsHandleCreated) CreateHandle();
            int x = Left;
            int y = Top;
            int w = bitmap.Width;
            int h = bitmap.Height;
            if (Width != w || Height != h)
            {
                base.SetBounds(x, y, w, h, BoundsSpecified.Size);
            }
            IntPtr screenDc = GetDC(IntPtr.Zero);
            IntPtr memDc = CreateCompatibleDC(screenDc);
            IntPtr hBitmap = IntPtr.Zero;
            IntPtr oldBitmap = IntPtr.Zero;
            Bitmap converted = null;
            try
            {
                Bitmap src = bitmap;
                if (bitmap.PixelFormat != PixelFormat.Format32bppPArgb)
                {
                    converted = new Bitmap(w, h, PixelFormat.Format32bppPArgb);
                    using (Graphics cg = Graphics.FromImage(converted))
                    {
                        cg.CompositingMode = CompositingMode.SourceCopy;
                        cg.DrawImage(bitmap, new Rectangle(0, 0, w, h), 0, 0, w, h, GraphicsUnit.Pixel);
                    }
                    src = converted;
                }
                BITMAPINFO bmi = new BITMAPINFO();
                bmi.bmiHeader.biSize = Marshal.SizeOf(typeof(BITMAPINFOHEADER));
                bmi.bmiHeader.biWidth = w;
                bmi.bmiHeader.biHeight = -h; // top-down DIB
                bmi.bmiHeader.biPlanes = 1;
                bmi.bmiHeader.biBitCount = 32;
                bmi.bmiHeader.biCompression = 0; // BI_RGB
                IntPtr bits;
                hBitmap = CreateDIBSection(memDc, ref bmi, 0, out bits, IntPtr.Zero, 0);
                if (hBitmap == IntPtr.Zero) return;
                BitmapData bd = src.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppPArgb);
                try
                {
                    int rowBytes = w * 4;
                    for (int row = 0; row < h; row++)
                    {
                        CopyMemory(IntPtr.Add(bits, row * rowBytes), IntPtr.Add(bd.Scan0, row * bd.Stride), rowBytes);
                    }
                }
                finally { src.UnlockBits(bd); }
                oldBitmap = SelectObject(memDc, hBitmap);
                SIZE size = new SIZE();
                size.cx = w;
                size.cy = h;
                POINT srcPt = new POINT();
                srcPt.X = 0; srcPt.Y = 0;
                POINT dst = new POINT();
                dst.X = x; dst.Y = y;
                BLENDFUNCTION blend = new BLENDFUNCTION();
                blend.BlendOp = AC_SRC_OVER;
                blend.BlendFlags = 0;
                blend.SourceConstantAlpha = 255;
                blend.AlphaFormat = AC_SRC_ALPHA;
                UpdateLayeredWindow(Handle, screenDc, ref dst, ref size, memDc, ref srcPt, 0, ref blend, ULW_ALPHA);
            }
            finally
            {
                if (oldBitmap != IntPtr.Zero && memDc != IntPtr.Zero) SelectObject(memDc, oldBitmap);
                if (hBitmap != IntPtr.Zero) DeleteObject(hBitmap);
                if (memDc != IntPtr.Zero) DeleteDC(memDc);
                if (screenDc != IntPtr.Zero) ReleaseDC(IntPtr.Zero, screenDc);
                if (converted != null) converted.Dispose();
            }
        }
}

    public class PaperMenuRenderer : ToolStripProfessionalRenderer
    {
        public PaperMenuRenderer() : base(new PaperMenuTable()) { RoundedEdges = false; }
        protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e) { }
    }

    public enum UiButtonKind { Primary, Secondary, Ghost }

    public class UiButton : Control
    {
        private bool hover;
        private bool pressed;
        private UiButtonKind kind;
        private int radius;
        private Color baseColor;
        private Color ghostText;
        private bool selected;

        public UiButtonKind Kind { get { return kind; } set { kind = value; Invalidate(); } }
        public bool Selected { get { return selected; } set { selected = value; Invalidate(); } }
        public int Radius { get { return radius; } set { radius = value; Invalidate(); } }
        public Color BaseColor { get { return baseColor; } set { baseColor = value; Invalidate(); } }
        public Color GhostTextColor { get { return ghostText; } set { ghostText = value; Invalidate(); } }

        public UiButton()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.Selectable, true);
            kind = UiButtonKind.Secondary;
            radius = 10;
            baseColor = Color.FromArgb(255, 252, 249);
            ghostText = Color.FromArgb(133, 122, 118);
            Cursor = Cursors.Hand;
            TabStop = true;
            Size = new Size(96, 36);
            BackColor = Color.FromArgb(255, 252, 249);
            Font = new Font("Microsoft YaHei UI", 9f, FontStyle.Bold);
        }

        public void PerformClick()
        {
            if (Enabled) OnClick(EventArgs.Empty);
        }

        protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { hover = false; pressed = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left) { pressed = true; Focus(); Invalidate(); }
            base.OnMouseDown(e);
        }
        protected override void OnMouseUp(MouseEventArgs e) { pressed = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Enter || e.KeyCode == Keys.Space)
            {
                e.Handled = true;
                e.SuppressKeyPress = true;
                OnClick(EventArgs.Empty);
            }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.ClearTypeGridFit;
            Color ink = Color.FromArgb(46, 38, 38);
            Color accent = Color.FromArgb(217, 83, 95);
            Color accentHover = Color.FromArgb(199, 66, 80);
            Color accentDown = Color.FromArgb(174, 56, 68);
            Color accentSoft = Color.FromArgb(252, 233, 234);
            Color accentPress = Color.FromArgb(246, 220, 223);
            Color soft = Color.FromArgb(245, 237, 232);
            Color line = Color.FromArgb(226, 214, 208);
            Color muted = Color.FromArgb(133, 122, 118);
            Color surface = Color.FromArgb(255, 252, 249);

            Color fill = baseColor;
            Color stroke = Color.Empty;
            float sw = 0f;
            Color textColor = ink;
            if (!Enabled)
            {
                fill = soft;
                stroke = line;
                sw = 2f;
                textColor = muted;
            }
            else if (kind == UiButtonKind.Primary)
            {
                fill = pressed ? accentDown : (hover ? accentHover : accent);
                stroke = ink;
                sw = 2f;
                textColor = Color.White;
            }
            else if (kind == UiButtonKind.Secondary)
            {
                fill = pressed ? accentPress : (hover ? accentSoft : surface);
                stroke = ink;
                sw = 2f;
                textColor = ink;
            }
            else if (selected)
            {
                // 侧边导航选中态：强调浅底 + 墨线 + 强调色文字
                fill = accentSoft;
                stroke = ink;
                sw = 1.5f;
                textColor = accent;
            }
            else
            {
                fill = pressed ? accentPress : (hover ? accentSoft : baseColor);
                stroke = Color.Empty;
                sw = 0f;
                textColor = ghostText;
            }

            float inset = sw > 0.01f ? sw / 2f : 0f;
            RectangleF rect = new RectangleF(inset, inset, Math.Max(1f, Width - (inset * 2f)), Math.Max(1f, Height - (inset * 2f)));
            using (GraphicsPath path = UiGeom.RoundRect(rect, radius))
            {
                if (fill.A > 0)
                {
                    using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, path);
                }
                if (sw > 0.01f)
                {
                    using (Pen p = new Pen(stroke, sw)) { p.LineJoin = LineJoin.Round; g.DrawPath(p, path); }
                }
            }
            if (!string.IsNullOrEmpty(Text))
            {
                using (SolidBrush tb = new SolidBrush(textColor))
                {
                    StringFormat sf = new StringFormat();
                    sf.Alignment = StringAlignment.Center;
                    sf.LineAlignment = StringAlignment.Center;
                    sf.FormatFlags = StringFormatFlags.NoWrap;
                    sf.Trimming = StringTrimming.EllipsisCharacter;
                    g.DrawString(Text, Font, tb, new RectangleF(0f, 0f, Width, Height), sf);
                    sf.Dispose();
                }
            }
        }
    }

    public class UiToggle : Control
    {
        private bool isChecked;
        private bool hover;

        public bool Checked
        {
            get { return isChecked; }
            set { if (isChecked != value) { isChecked = value; Invalidate(); } }
        }

        public UiToggle()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.Selectable, true);
            Size = new Size(44, 24);
            Cursor = Cursors.Hand;
            TabStop = true;
            BackColor = Color.FromArgb(255, 252, 249);
        }

        protected override void OnClick(EventArgs e)
        {
            isChecked = !isChecked;
            Invalidate();
            base.OnClick(e);
        }
        protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { hover = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Enter || e.KeyCode == Keys.Space)
            {
                e.Handled = true;
                e.SuppressKeyPress = true;
                OnClick(EventArgs.Empty);
            }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            Color accent = Color.FromArgb(217, 83, 95);
            Color accentHover = Color.FromArgb(199, 66, 80);
            Color soft = Color.FromArgb(245, 237, 232);
            float sw = 1.5f;
            RectangleF rect = new RectangleF(sw / 2f, sw / 2f, Width - sw, Height - sw);
            using (GraphicsPath path = UiGeom.RoundRect(rect, Height / 2f))
            {
                Color fill = isChecked ? (hover ? accentHover : accent) : soft;
                using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, path);
                using (Pen p = new Pen(isChecked ? Color.FromArgb(190, 66, 79) : Color.FromArgb(150, 46, 38, 38), sw))
                {
                    p.LineJoin = LineJoin.Round;
                    g.DrawPath(p, path);
                }
            }
            int knob = 18;
            int knobX = isChecked ? Width - knob - 3 : 3;
            int knobY = (Height - knob) / 2;
            using (SolidBrush kb = new SolidBrush(Color.White)) g.FillEllipse(kb, knobX, knobY, knob, knob);
            using (Pen kp = new Pen(Color.FromArgb(45, 46, 38, 38), 1f)) g.DrawEllipse(kp, knobX, knobY, knob, knob);
        }
    }

    public class PaperMenuTable : ProfessionalColorTable
    {
        private static readonly Color Surface = Color.FromArgb(255, 252, 249);
        private static readonly Color Line = Color.FromArgb(226, 214, 208);
        private static readonly Color AccentSoft = Color.FromArgb(252, 233, 234);

        public override Color MenuItemSelected { get { return AccentSoft; } }
        public override Color MenuItemBorder { get { return AccentSoft; } }
        public override Color MenuItemSelectedGradientBegin { get { return AccentSoft; } }
        public override Color MenuItemSelectedGradientEnd { get { return AccentSoft; } }
        public override Color MenuItemPressedGradientBegin { get { return AccentSoft; } }
        public override Color MenuItemPressedGradientEnd { get { return AccentSoft; } }
        public override Color ToolStripDropDownBackground { get { return Surface; } }
        public override Color ImageMarginGradientBegin { get { return Surface; } }
        public override Color ImageMarginGradientMiddle { get { return Surface; } }
        public override Color ImageMarginGradientEnd { get { return Surface; } }
        public override Color SeparatorDark { get { return Line; } }
        public override Color SeparatorLight { get { return Line; } }
        public override Color MenuBorder { get { return Line; } }
    }
}
'@
    Add-HujishengCSharp -Source $uiCSharpSource
}

# ---------- 字体（中文统一 Noto Sans SC，缺失时回退微软雅黑） ----------
function Get-UiFont {
    param([double]$Px = 12.5, [string]$Weight = "Regular")
    $key = ("{0}|{1}" -f $Px, $Weight)
    if ($script:UiFontCache.ContainsKey($key)) { return $script:UiFontCache[$key] }
    if ($null -eq $script:UiInstalledFamilies) {
        try { $script:UiInstalledFamilies = @((New-Object System.Drawing.Text.InstalledFontCollection).Families) } catch { $script:UiInstalledFamilies = @() }
    }
    $point = [single]([Math]::Round($Px * 0.75, 2))
    $regular = [System.Drawing.FontStyle]::Regular
    $bold = [System.Drawing.FontStyle]::Bold
    $candidates = @()
    if ($Weight -eq "Bold") {
        $candidates = @(@("Noto Sans SC", $bold), @("Noto Sans SC Bold", $regular), @("Microsoft YaHei UI", $bold), @("Microsoft YaHei", $bold))
    }
    elseif ($Weight -eq "Medium") {
        $candidates = @(@("Noto Sans SC Medium", $regular), @("Noto Sans SC", $regular), @("Microsoft YaHei UI", $regular), @("Microsoft YaHei", $regular))
    }
    else {
        $candidates = @(@("Noto Sans SC", $regular), @("Microsoft YaHei UI", $regular), @("Microsoft YaHei", $regular))
    }
    $font = $null
    foreach ($cand in $candidates) {
        $familyName = [string]$cand[0]
        $fontStyle = $cand[1]
        $family = $script:UiInstalledFamilies | Where-Object { $_.Name -eq $familyName } | Select-Object -First 1
        if ($null -eq $family) { continue }
        try {
            if ($family.IsStyleAvailable($fontStyle)) {
                $font = [System.Drawing.Font]::new($family, $point, $fontStyle, [System.Drawing.GraphicsUnit]::Point)
                if ([string]::IsNullOrEmpty($script:UiFontFamilyName)) { $script:UiFontFamilyName = [string]$family.Name }
                break
            }
        }
        catch { }
    }
    if ($null -eq $font) {
        try { $font = [System.Drawing.Font]::new("Microsoft YaHei UI", $point, $regular, [System.Drawing.GraphicsUnit]::Point) }
        catch { $font = [System.Drawing.Font]::new("Microsoft YaHei UI", $point) }
    }
    $script:UiFontCache[$key] = $font
    return $font
}

# ---------- 文本测量 / 圆角路径辅助 ----------
function Measure-UiTextHeight {
    param([string]$Text, [System.Drawing.Font]$Font, [int]$Width)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    $flags = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPadding
    $size = [System.Windows.Forms.TextRenderer]::MeasureText($Text, $Font, [System.Drawing.Size]::new([Math]::Max(8, $Width), 4000), $flags)
    return [int]$size.Height
}

function Measure-UiTextWidth {
    param([string]$Text, [System.Drawing.Font]$Font)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    $flags = [System.Windows.Forms.TextFormatFlags]::NoPadding -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
    $size = [System.Windows.Forms.TextRenderer]::MeasureText($Text, $Font, [System.Drawing.Size]::new(4000, 400), $flags)
    return [int]$size.Width
}

function Get-UiRoundPath {
    param([single]$X, [single]$Y, [single]$W, [single]$H, [single]$Radius)
    $d = [Math]::Min([single]([Math]::Min($W, $H)), [single]($Radius * 2))
    if ($d -lt 1) { $d = 1 }
    $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc([single]($X + $W - $d), $Y, $d, $d, 270, 90)
    $path.AddArc([single]($X + $W - $d), [single]($Y + $H - $d), $d, $d, 0, 90)
    $path.AddArc($X, [single]($Y + $H - $d), $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

# ---------- 控件工厂 ----------
function New-UiLabel {
    param(
        [string]$Text = "",
        [double]$Px = 12.5,
        [string]$Weight = "Regular",
        [object]$Color = $null,
        [switch]$NoAutoSize,
        [object]$Back = $null
    )
    $label = [System.Windows.Forms.Label]::new()
    if ($null -eq $Color) { $Color = $script:UiPal.Ink }
    $label.Text = $Text
    $label.Font = Get-UiFont -Px $Px -Weight $Weight
    $label.ForeColor = $Color
    $label.AutoSize = (-not $NoAutoSize)
    if ($null -ne $Back -and $Back.A -gt 0) {
        $label.BackColor = $Back
    }
    else {
        $label.BackColor = [System.Drawing.Color]::Transparent
    }
    $label.UseMnemonic = $false
    return $label
}

function New-UiCard {
    param(
        [int]$X = 0, [int]$Y = 0, [int]$W = 200, [int]$H = 100,
        [int]$Radius = 16,
        [object]$Fill = $null,
        [object]$Stroke = $null,
        [double]$StrokeWidth = 2,
        [object]$Back = $null,
        [int]$ShadowOffset = 0,
        [bool]$Highlight = $false
    )
    $panel = [DieqiUi.UiRoundPanel]::new()
    if ($null -eq $Fill) { $Fill = $script:UiPal.Surface }
    if ($null -eq $Stroke) { $Stroke = $script:UiPal.Ink }
    $panel.Radius = $Radius
    $panel.FillColor = $Fill
    $panel.StrokeColor = $Stroke
    $panel.StrokeWidth = [single]$StrokeWidth
    $panel.Highlight = $Highlight
    $panel.HighlightColor = $script:UiPal.Accent
    $panel.ShadowOffset = $ShadowOffset
    if ($null -ne $Back -and $Back.A -gt 0) { $panel.BackColor = $Back } else { $panel.BackColor = [System.Drawing.Color]::Transparent }
    $panel.Location = [System.Drawing.Point]::new($X, $Y)
    $panel.Size = [System.Drawing.Size]::new($W, $H)
    return $panel
}

function New-UiButton {
    param(
        [string]$Text = "",
        [ValidateSet("Primary", "Secondary", "Ghost")]
        [string]$Kind = "Secondary",
        [int]$X = 0, [int]$Y = 0, [int]$W = 96, [int]$H = 36,
        [int]$Radius = 10,
        [double]$Px = 13,
        [string]$Weight = "Bold",
        [object]$Back = $null,
        [object]$TextColor = $null,
        [scriptblock]$OnClick = $null
    )
    $button = [DieqiUi.UiButton]::new()
    $button.Text = $Text
    $button.Kind = [DieqiUi.UiButtonKind]$Kind
    $button.Radius = $Radius
    $button.Location = [System.Drawing.Point]::new($X, $Y)
    $button.Size = [System.Drawing.Size]::new($W, $H)
    $button.Font = Get-UiFont -Px $Px -Weight $Weight
    if ($null -ne $Back -and $Back.A -gt 0) { $button.BaseColor = $Back; $button.BackColor = $Back }
    if ($null -ne $TextColor) { $button.GhostTextColor = $TextColor }
    if ($null -ne $OnClick) { $button.Add_Click($OnClick) }
    return $button
}

function New-UiInput {
    param(
        [string]$Text = "",
        [string]$Placeholder = "",
        [int]$X = 0, [int]$Y = 0, [int]$W = 200, [int]$H = 36,
        [int]$Radius = 9,
        [bool]$Multiline = $false,
        [bool]$ReadOnly = $false,
        [bool]$Password = $false,
        [object]$Fill = $null,
        [object]$Back = $null,
        [double]$Px = 13,
        [string]$Weight = "Regular",
        [ValidateSet("Left", "Center")]
        [string]$Align = "Left"
    )
    if ($null -eq $Fill) { $Fill = $script:UiPal.Surface }
    $hostPanel = [DieqiUi.UiRoundPanel]::new()
    $hostPanel.Radius = $Radius
    $hostPanel.FillColor = $Fill
    $hostPanel.StrokeColor = $script:UiPal.Ink
    $hostPanel.HighlightColor = $script:UiPal.Accent
    $hostPanel.StrokeWidth = 2
    if ($null -ne $Back -and $Back.A -gt 0) { $hostPanel.BackColor = $Back } else { $hostPanel.BackColor = [System.Drawing.Color]::Transparent }
    $hostPanel.Location = [System.Drawing.Point]::new($X, $Y)
    $hostPanel.Size = [System.Drawing.Size]::new($W, $H)
    $hostPanel.Tag = @{ UiInput = $true }
    if ($Multiline) {
        $hostPanel.Padding = [System.Windows.Forms.Padding]::new(14, 12, 8, 12)
    }
    else {
        $hostPanel.Padding = [System.Windows.Forms.Padding]::new(14, 5, 12, 5)
    }
    $box = [System.Windows.Forms.TextBox]::new()
    $box.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $box.Font = Get-UiFont -Px $Px -Weight $Weight
    $box.BackColor = $Fill
    $box.ForeColor = $script:UiPal.Ink
    $box.ReadOnly = $ReadOnly
    $box.Multiline = $Multiline
    $box.AutoSize = $false
    $box.Dock = [System.Windows.Forms.DockStyle]::Fill
    if ($Password) { $box.UseSystemPasswordChar = $true }
    if ($Align -eq "Center") { $box.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Center }
    if ($Multiline) {
        $box.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
        $box.AcceptsReturn = $true
        $box.WordWrap = $true
    }
    $box.Text = $Text
    $placeholderColor = [System.Drawing.Color]::FromArgb(160, 148, 143)
    if (-not [string]::IsNullOrWhiteSpace($Placeholder)) {
        $box.Tag = [pscustomobject]@{ Placeholder = $Placeholder; ShowingPlaceholder = $true }
        $box.Text = $Placeholder
        $box.ForeColor = $placeholderColor
        $box.Add_MouseDown({
            param($sender, $eventArgs)
            if ($null -ne $sender.Tag -and $sender.Tag.ShowingPlaceholder) {
                $sender.Text = ""
                $sender.ForeColor = $script:UiPal.Ink
                $sender.Tag.ShowingPlaceholder = $false
            }
        })
        $box.Add_KeyDown({
            param($sender, $eventArgs)
            if ($null -ne $sender.Tag -and $sender.Tag.ShowingPlaceholder -and
                $eventArgs.KeyCode -notin @(
                    [System.Windows.Forms.Keys]::ShiftKey,
                    [System.Windows.Forms.Keys]::ControlKey,
                    [System.Windows.Forms.Keys]::Menu,
                    [System.Windows.Forms.Keys]::Enter,
                    [System.Windows.Forms.Keys]::Escape
                )) {
                $sender.Text = ""
                $sender.ForeColor = $script:UiPal.Ink
                $sender.Tag.ShowingPlaceholder = $false
            }
        })
        $box.Add_Leave({
            param($sender, $eventArgs)
            if ($null -ne $sender.Tag -and [string]::IsNullOrWhiteSpace($sender.Text)) {
                $sender.Tag.ShowingPlaceholder = $true
                $sender.Text = [string]$sender.Tag.Placeholder
                $sender.ForeColor = [System.Drawing.Color]::FromArgb(160, 148, 143)
            }
        })
    }
    $box.Add_GotFocus({
        param($sender, $eventArgs)
        if ($null -ne $sender.Parent) {
            $sender.Parent.Highlight = $true
            $sender.Parent.Invalidate()
        }
        try { $sender.SelectionLength = 0 } catch { }
    })
    $box.Add_LostFocus({
        param($sender, $eventArgs)
        if ($null -ne $sender.Parent) {
            $sender.Parent.Highlight = $false
            $sender.Parent.Invalidate()
        }
    })
    if (-not $ReadOnly) {
        $hostPanel.Add_Click({
            param($sender, $eventArgs)
            try { $sender.Controls[0].Focus() } catch { }
        })
    }
    $hostPanel.Controls.Add($box)
    return [pscustomobject]@{
        Container = $hostPanel
        TextBox = $box
    }
}

function New-UiToggle {
    param(
        [bool]$Checked = $false,
        [string]$Name = "",
        [scriptblock]$OnToggle = $null,
        [int]$X = 0, [int]$Y = 0,
        [object]$Back = $null
    )
    $toggle = [DieqiUi.UiToggle]::new()
    $toggle.Checked = $Checked
    if ($null -ne $Back -and $Back.A -gt 0) { $toggle.BackColor = $Back }
    $toggle.Location = [System.Drawing.Point]::new($X, $Y)
    $toggle.Size = [System.Drawing.Size]::new(44, 24)
    $toggle.Tag = [pscustomobject]@{ Checked = $Checked; OnToggle = $OnToggle; Text = $Name }
    $toggle.Add_Click({
        param($sender, $eventArgs)
        $state = $sender.Tag
        $state.Checked = [bool]$sender.Checked
        try { $sender.AccessibleName = "$($state.Text)，当前：$(Get-OnOffWord ([bool]$sender.Checked))" } catch { }
        if ($null -ne $state.OnToggle) { & $state.OnToggle ([bool]$sender.Checked) }
    })
    try { $toggle.AccessibleName = "$Name，当前：$(Get-OnOffWord $Checked)" } catch { }
    return $toggle
}

function Set-UiToggleChecked {
    param([object]$Toggle, [bool]$Checked)
    if ($null -eq $Toggle) { return }
    if ($null -ne $Toggle.Tag) { $Toggle.Tag.Checked = $Checked }
    $Toggle.Checked = $Checked
    try { $Toggle.AccessibleName = "$($Toggle.Tag.Text)，当前：$(Get-OnOffWord $Checked)" } catch { }
}

function Get-UiToggleChecked {
    param([object]$Toggle, [bool]$Fallback = $false)
    if ($null -eq $Toggle) { return $Fallback }
    try { return [bool]$Toggle.Checked } catch { return $Fallback }
}

function Enable-UiDrag {
    param([System.Windows.Forms.Control]$Control)
    if ($null -eq $Control) { return }
    $handler = {
        param($sender, $eventArgs)
        if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
            $form = $sender.FindForm()
            if ($null -ne $form) {
                [Hujisheng.WindowDrag]::ReleaseCapture() | Out-Null
                [Hujisheng.WindowDrag]::SendMessage($form.Handle, 0xA1, 0x2, 0) | Out-Null
            }
        }
    }
    $Control.Add_MouseDown($handler)
    foreach ($child in @($Control.Controls)) {
        if ($child -is [System.Windows.Forms.Label]) { $child.Add_MouseDown($handler) }
    }
}

# 判断控件是否适合作为“拖动窗口”的把手：静态文字/卡片/空白面板可以，输入框/按钮/开关/分段/可点击列表行不行。
function Test-UiDragControl {
    param([System.Windows.Forms.Control]$Control)
    if ($null -eq $Control) { return $false }
    if ($Control -is [System.Windows.Forms.Form]) { return $true }
    if ($Control -is [System.Windows.Forms.TextBox] -or $Control -is [System.Windows.Forms.RichTextBox]) { return $false }
    if ($Control -is [DieqiUi.UiButton] -or $Control -is [DieqiUi.UiToggle]) { return $false }
    if ($Control.Cursor -eq [System.Windows.Forms.Cursors]::Hand) { return $false }
    if ($Control.Tag -is [hashtable] -and $Control.Tag.ContainsKey("UiInput")) { return $false }
    foreach ($c in @($Control.Controls)) {
        if ($c -is [System.Windows.Forms.TextBox] -or $c -is [System.Windows.Forms.RichTextBox]) { return $false }
    }
    return $true
}

function Enable-UiDragScope {
    param([System.Windows.Forms.Control]$Root)
    if ($null -eq $Root -or $Root.IsDisposed) { return }
    $dragHandler = {
        param($sender, $eventArgs)
        if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
            $form = $sender.FindForm()
            if ($null -ne $form) {
                [Hujisheng.WindowDrag]::ReleaseCapture() | Out-Null
                [Hujisheng.WindowDrag]::SendMessage($form.Handle, 0xA1, 0x2, 0) | Out-Null
            }
        }
    }
    $stack = [System.Collections.Generic.Stack[System.Windows.Forms.Control]]::new()
    $stack.Push($Root)
    while ($stack.Count -gt 0) {
        $current = $stack.Pop()
        if ($null -eq $current -or $current.IsDisposed) { continue }
        $allow = Test-UiDragControl -Control $current
        if ($allow) {
            try { $current.Add_MouseDown($dragHandler) } catch { }
            foreach ($child in @($current.Controls)) { $stack.Push($child) }
        }
    }
}

# 无边框 + 真正的系统级抗锯齿圆角：保留 WS_THICKFRAME/WS_CAPTION 让 DWM 给圆角、阴影与边缘缩放，
# 再用 WM_NCCALCSIZE 把非客户区清零；描边交给 DWMWA_BORDER_COLOR（墨色 1px，随圆角抗锯齿），
# 不再自绘贴边圆角、也不用 Region 二值裁剪（那正是之前“白边 + 颗粒圆角”的根源）。
function Enable-UiDwmChrome {
    param([System.Windows.Forms.Form]$Form, [bool]$Resizable = $true)
    if ($null -eq $Form) { return }
    if ($null -eq $script:WindowFrameRefs) { $script:WindowFrameRefs = @() }
    try { $script:WindowFrameRefs += [Hujisheng.FramelessFrame]::new($Form, $Resizable) } catch { }
    $apply = {
        param($sender, $eventArgs)
        try { [void][Hujisheng.DwmCorners]::Apply($sender.Handle) } catch { }
    }
    $Form.Add_HandleCreated($apply)
    if ($Form.IsHandleCreated) { & $apply $Form $null }
}

function Enable-UiFrameless {
    param([System.Windows.Forms.Form]$Form, [bool]$Resizable = $true)
    Enable-UiDwmChrome -Form $Form -Resizable $Resizable
}

# 统一窗口外壳：无边框 + DWM 抗锯齿圆角 + 墨色系统描边 + 可拖动/可缩放；Esc 关闭。
function New-UiWindow {
    param(
        [int]$Width,
        [int]$Height,
        [object]$Fill = $null,
        [int]$Radius = 22,
        [bool]$TopMost = $false,
        [switch]$Paper,
        [bool]$Resizable = $true,
        [int]$MinWidth = 0,
        [int]$MinHeight = 0
    )
    if ($null -eq $Fill) { if ($Paper) { $Fill = $script:UiPal.Paper } else { $Fill = $script:UiPal.Surface } }
    if ($MinWidth -le 0) { $MinWidth = [Math]::Min($Width, 340) }
    if ($MinHeight -le 0) { $MinHeight = [Math]::Min($Height, 360) }
    $form = [System.Windows.Forms.Form]::new()
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $form.ClientSize = [System.Drawing.Size]::new($Width, $Height)
    $form.MinimumSize = [System.Drawing.Size]::new($MinWidth, $MinHeight)
    $form.BackColor = $Fill
    $form.Font = Get-UiFont -Px 12.5
    $form.TopMost = $TopMost
    $form.KeyPreview = $true
    $form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::None
    $form.Tag = @{ Radius = $Radius; Fill = $Fill; Resizable = $Resizable }
    $form.Add_KeyDown({
        param($sender, $eventArgs)
        if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Escape) {
            $eventArgs.Handled = $true
            $eventArgs.SuppressKeyPress = $true
            $sender.Close()
        }
    })
    $form.Add_Shown({
        param($sender, $eventArgs)
        Enable-UiDragScope -Root $sender
    })
    Enable-UiDwmChrome -Form $form -Resizable $Resizable
    return $form
}

# 小号 ✕ 关闭按钮（右上角，悬停强调浅底）
function New-UiCloseButton {
    param(
        [int]$X, [int]$Y,
        [int]$Size = 26,
        [object]$Back = $null,
        [scriptblock]$OnClick = $null
    )
    $button = New-UiButton -Text "×" -Kind Ghost -X $X -Y $Y -W $Size -H $Size -Radius 8 -Px 17 -Weight "Regular" -Back $Back -OnClick $OnClick
    try { $button.AccessibleName = "关闭" } catch { }
    return $button
}

# ---------- 滚动支持：鼠标滚轮转发到窗口的主滚动容器（form.Tag.ScrollHost） ----------
function Enable-UiWheelScroll {
    param([System.Windows.Forms.Control]$Root)
    if ($null -eq $Root) { return }
    $wheelHandler = {
        param($sender, $eventArgs)
        $form = $sender.FindForm()
        if ($null -eq $form -or $null -eq $form.Tag) { return }
        $host2 = $null
        try { $host2 = $form.Tag.ScrollHost } catch { $host2 = $null }
        if ($null -eq $host2 -or $host2.IsDisposed) { return }
        $max = [Math]::Max(0, $host2.DisplayRectangle.Height - $host2.ClientSize.Height)
        if ($max -le 0) { return }
        $cur = -[int]$host2.AutoScrollPosition.Y
        $delta = [Math]::Sign([int]$eventArgs.Delta) * 70
        $next = [Math]::Max(0, [Math]::Min($max, $cur - $delta))
        $host2.AutoScrollPosition = [System.Drawing.Point]::new(0, $next)
    }
    $Root.Add_MouseWheel($wheelHandler)
    foreach ($child in @($Root.Controls)) {
        if ($child -is [System.Windows.Forms.TextBox]) { continue }
        $child.Add_MouseWheel($wheelHandler)
    }
}

function Clear-UiInput {
    param([System.Windows.Forms.TextBox]$Box)
    if ($null -eq $Box) { return }
    if ($null -ne $Box.Tag -and ($Box.Tag.PSObject.Properties.Name -contains "Placeholder")) {
        $Box.Tag.ShowingPlaceholder = $true
        $Box.Text = [string]$Box.Tag.Placeholder
        $Box.ForeColor = [System.Drawing.Color]::FromArgb(160, 148, 143)
    }
    else {
        $Box.Text = ""
    }
}

function New-UiHLine {
    param([int]$X, [int]$Y, [int]$W, [object]$Color = $null)
    if ($null -eq $Color) { $Color = $script:UiPal.Line }
    $line = [System.Windows.Forms.Panel]::new()
    $line.BackColor = $Color
    $line.Location = [System.Drawing.Point]::new($X, $Y)
    $line.Size = [System.Drawing.Size]::new($W, 1)
    return $line
}

# ---------- 分段控件（小 / 中 / 大，提醒 / 倒计时） ----------
function New-UiSegmented {
    param(
        [string[]]$Items,
        [int]$SelectedIndex = 0,
        [int]$X = 0, [int]$Y = 0, [int]$W = 150, [int]$H = 32,
        [int]$Radius = 9,
        [object]$SelectedFill = $null,
        [object]$Back = $null
    )
    if ($null -eq $SelectedFill) { $SelectedFill = $script:UiPal.Surface }
    $panel = [DieqiUi.UiRoundPanel]::new()
    $panel.Radius = $Radius
    $panel.FillColor = $script:UiPal.Soft
    $panel.StrokeColor = $script:UiPal.Ink
    $panel.StrokeWidth = 1.5
    if ($null -ne $Back -and $Back.A -gt 0) { $panel.BackColor = $Back } else { $panel.BackColor = [System.Drawing.Color]::Transparent }
    $panel.Location = [System.Drawing.Point]::new($X, $Y)
    $panel.Size = [System.Drawing.Size]::new($W, $H)
    $panel.Cursor = [System.Windows.Forms.Cursors]::Hand
    $panel.Tag = [pscustomobject]@{ Items = @($Items); SelectedIndex = $SelectedIndex; SelectedFill = $SelectedFill; OnSelect = $null }
    $panel.Add_Paint({
        param($sender, $eventArgs)
        $state = $sender.Tag
        $items = @($state.Items)
        if ($items.Count -le 0) { return }
        $g = $eventArgs.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $segW = [single]($sender.Width / $items.Count)
        $sel = [int]$state.SelectedIndex
        if ($sel -ge 0 -and $sel -lt $items.Count) {
            $rect = [System.Drawing.RectangleF]::new([single]($sel * $segW + 2), 2, [single]($segW - 4), [single]($sender.Height - 4))
            $path = Get-UiRoundPath -X $rect.X -Y $rect.Y -W $rect.Width -H $rect.Height -Radius 6
            $fillBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]$state.SelectedFill)
            $pen = [System.Drawing.Pen]::new($script:UiPal.Ink, 1.5)
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.Alignment = [System.Drawing.StringAlignment]::Center
            $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
            $brush = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
            try {
                $g.FillPath($fillBrush, $path)
                $g.DrawPath($pen, $path)
                $g.DrawString([string]$items[$sel], (Get-UiFont -Px 11.5 -Weight "Bold"), $brush, $rect, $fmt)
            }
            finally {
                $path.Dispose(); $fillBrush.Dispose(); $pen.Dispose(); $fmt.Dispose(); $brush.Dispose()
            }
        }
        $mutedBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
        $fmt2 = [System.Drawing.StringFormat]::new()
        $fmt2.Alignment = [System.Drawing.StringAlignment]::Center
        $fmt2.LineAlignment = [System.Drawing.StringAlignment]::Center
        try {
            for ($i = 0; $i -lt $items.Count; $i++) {
                if ($i -eq $sel) { continue }
                $rect2 = [System.Drawing.RectangleF]::new([single]($i * $segW), 0, $segW, $sender.Height)
                $g.DrawString([string]$items[$i], (Get-UiFont -Px 11.5 -Weight "Regular"), $mutedBrush, $rect2, $fmt2)
            }
        }
        finally { $mutedBrush.Dispose(); $fmt2.Dispose() }
    })
    $panel.Add_MouseDown({
        param($sender, $eventArgs)
        $state = $sender.Tag
        $items = @($state.Items)
        if ($items.Count -le 0) { return }
        $idx = [int]([Math]::Floor($eventArgs.X / ($sender.Width / $items.Count)))
        if ($idx -lt 0) { $idx = 0 }
        if ($idx -ge $items.Count) { $idx = $items.Count - 1 }
        if ($idx -ne [int]$state.SelectedIndex) {
            $state.SelectedIndex = $idx
            $sender.Invalidate()
            if ($null -ne $state.OnSelect) { & $state.OnSelect $idx }
        }
    })
    return $panel
}

# 加载各屏实现（同目录）
foreach ($uiPart in @("ui-overlays.ps1", "ui-windows.ps1", "ui-settings.ps1", "ui-chat.ps1")) {
    $uiPartPath = Join-Path $PSScriptRoot $uiPart
    if (Test-Path -LiteralPath $uiPartPath) {
        . $uiPartPath
    }
}
