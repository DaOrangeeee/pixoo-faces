using System;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PixooFaces
{
    /// <summary>The big drawing area: 64x64 crisp squares in the Pixoo's black frame. It shows pixels and reports where the pointer is; it decides nothing.</summary>
    sealed class MakerCanvas : FrameworkElement
    {
        readonly WriteableBitmap bmp = new WriteableBitmap(64, 64, 96, 96, PixelFormats.Bgr32, null);
        public Action<int, int, bool> Pressed;          // column, row, right button
        public Action<int, int> Dragged; public Action Released; public Action Hovered;
        public int Zoom = 1; double panX, panY; Point panFrom; bool panning;
        bool grid = true; public bool Grid { get { return grid; } set { grid = value; InvalidateVisual(); } }
        public bool MirrorX, MirrorY; public Int32Rect Selection; public int Brush = 1; public bool Busy, Moving;
        public int AtX = -1, AtY = -1; public bool ByKeys;       // the pointed square, or -1

        public MakerCanvas() { Focusable = true; FocusVisualStyle = null; ClipToBounds = true; Cursor = Cursors.Cross; }
        public void Show(int[] flat) { bmp.WritePixels(new Int32Rect(0, 0, 64, 64), flat, 256, 0); }

        double Dpi { get { return VisualTreeHelper.GetDpi(this).DpiScaleX; } }
        const double Bezel = 9;
        int FitCell { get { return Math.Max(1, (int)((Math.Min(ActualWidth, ActualHeight) - 2 * Bezel) * Dpi / 64)); } }
        int Cell { get { return FitCell * Zoom; } }
        /// <summary>The visible window onto the picture, in screen pixels.</summary>
        Rect Port { get { double d = Dpi, fit = FitCell * 64, w = Zoom == 1 ? fit : Math.Min(Cell * 64, Math.Max(fit, (ActualWidth - 2 * Bezel) * d)), h = Zoom == 1 ? fit : Math.Min(Cell * 64, (ActualHeight - 2 * Bezel) * d); w = Math.Floor(w); h = Math.Floor(h); return new Rect(Math.Round((ActualWidth * d - w) / 2), Math.Round((ActualHeight * d - h) / 2), w, h); } }
        void Clamp() { var p = Port; panX = Math.Round(Math.Max(0, Math.Min(Cell * 64 - p.Width, panX))); panY = Math.Round(Math.Max(0, Math.Min(Cell * 64 - p.Height, panY))); }

        public void SetZoom(int z, Point? around)
        {
            z = Math.Max(1, Math.Min(6, z)); if (z == Zoom) return;
            var p = Port; double d = Dpi, ax = around.HasValue ? around.Value.X * d - p.X : p.Width / 2, ay = around.HasValue ? around.Value.Y * d - p.Y : p.Height / 2;
            double cx = (panX + ax) / Cell, cy = (panY + ay) / Cell; Zoom = z; var q = Port;
            if (!around.HasValue) { ax = q.Width / 2; ay = q.Height / 2; } else { ax = around.Value.X * d - q.X; ay = around.Value.Y * d - q.Y; }
            panX = cx * Cell - ax; panY = cy * Cell - ay; Clamp(); InvalidateVisual();
        }
        void Pan(double dx, double dy) { panX += dx; panY += dy; Clamp(); InvalidateVisual(); }
        protected override void OnRenderSizeChanged(SizeChangedInfo i) { base.OnRenderSizeChanged(i); Clamp(); InvalidateVisual(); }

        /// <summary>May be outside 0 to 63, so shapes can be pulled past the edge.</summary>
        void Locate(Point m, out int x, out int y) { var p = Port; double d = Dpi; x = (int)Math.Floor((m.X * d - p.X + panX) / Cell); y = (int)Math.Floor((m.Y * d - p.Y + panY) / Cell); }
        void Move(Point m) { int x, y; Locate(m, out x, out y); bool on = x >= 0 && y >= 0 && x < 64 && y < 64; ByKeys = false; AtX = on ? x : -1; AtY = on ? y : -1; if (Busy && Dragged != null) Dragged(x, y); if (Hovered != null) Hovered(); }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            var m = e.GetPosition(this);
            if (panning) { Pan((panFrom.X - m.X) * Dpi, (panFrom.Y - m.Y) * Dpi); panFrom = m; return; }
            Move(m);
        }
        protected override void OnMouseLeave(MouseEventArgs e) { if (!Busy) { AtX = AtY = -1; if (Hovered != null) Hovered(); } }
        protected override void OnMouseDown(MouseButtonEventArgs e)
        {
            Focus(); e.Handled = true;
            if (e.ChangedButton == MouseButton.Middle) { panning = CaptureMouse(); panFrom = e.GetPosition(this); return; }
            if (e.ChangedButton != MouseButton.Left && e.ChangedButton != MouseButton.Right || panning || Busy) return;
            int x, y; Locate(e.GetPosition(this), out x, out y); CaptureMouse(); if (Pressed != null) Pressed(x, y, e.ChangedButton == MouseButton.Right);
        }
        protected override void OnMouseUp(MouseButtonEventArgs e) { e.Handled = true; if (e.LeftButton == MouseButtonState.Pressed || e.RightButton == MouseButtonState.Pressed) return; ReleaseMouseCapture(); }
        protected override void OnLostMouseCapture(MouseEventArgs e) { panning = false; if (Released != null) Released(); }
        protected override void OnMouseWheel(MouseWheelEventArgs e)
        {
            e.Handled = true; bool ctrl = (Keyboard.Modifiers & ModifierKeys.Control) != 0, shift = (Keyboard.Modifiers & ModifierKeys.Shift) != 0;
            if (ctrl || Zoom == 1) { if (ctrl || e.Delta > 0) SetZoom(Zoom + (e.Delta > 0 ? 1 : -1), e.GetPosition(this)); }
            else if (shift) Pan(-e.Delta, 0); else Pan(0, -e.Delta);
        }

        /// <summary>Moves the pointed square with the arrow keys and keeps it in view.</summary>
        public void Step(int dx, int dy)
        {
            if (AtX < 0) { AtX = AtY = 32; } else { AtX = Math.Max(0, Math.Min(63, AtX + dx)); AtY = Math.Max(0, Math.Min(63, AtY + dy)); }
            ByKeys = true; var p = Port; int c = Cell; panX = Math.Max(Math.Min(panX, AtX * c), (AtX + 1) * c - p.Width); panY = Math.Max(Math.Min(panY, AtY * c), (AtY + 1) * c - p.Height); Clamp();
            if (Busy && Dragged != null) Dragged(AtX, AtY); if (Hovered != null) Hovered(); InvalidateVisual();
        }

        static Brush Solid(uint argb) { var b = new SolidColorBrush(Color.FromArgb((byte)(argb >> 24), (byte)(argb >> 16), (byte)(argb >> 8), (byte)argb)); b.Freeze(); return b; }
        static readonly Brush Fine = Solid(0x30808898), Strong = Solid(0x78909AAC), Axis = Solid(0xC0FFC03A), White = Solid(0xFFFFFFFF), Dark = Solid(0xFF000000), Amber = Solid(0xFFFFC03A), Case = Solid(0xFF050507), Rim = Solid(0xFF30333C);

        protected override void OnRender(DrawingContext dc)
        {
            double d = Dpi; var p = Port; int c = Cell; double one = 1 / d;
            dc.DrawRectangle(Brushes.Transparent, null, new Rect(RenderSize));      // so the wheel works everywhere
            var port = new Rect(p.X / d, p.Y / d, p.Width / d, p.Height / d); var frame = Rect.Inflate(port, Bezel, Bezel);
            dc.DrawRoundedRectangle(IsKeyboardFocused ? White : Rim, null, frame, 12, 12); dc.DrawRoundedRectangle(Case, null, Rect.Inflate(frame, -1, -1), 11, 11);
            RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.NearestNeighbor);
            dc.PushClip(new RectangleGeometry(port));
            double ox = (p.X - panX) / d, oy = (p.Y - panY) / d, k = c / d, all = 64 * k;
            dc.DrawImage(bmp, new Rect(ox, oy, all, all));
            Action<Brush, double, double, double, double> bar = delegate(Brush b, double x, double y, double w, double h) { dc.DrawRectangle(b, null, new Rect(x, y, w, h)); };
            if (Grid && !Moving && c >= 5) for (int i = 1; i < 64; i++) { var b = i % 8 == 0 ? Strong : Fine; bar(b, ox + i * k, oy, one, all); bar(b, ox, oy + i * k, all, one); }
            if (MirrorX) bar(Axis, ox + 32 * k - one, oy, 2 * one, all);
            if (MirrorY) bar(Axis, ox, oy + 32 * k - one, all, 2 * one);
            if (Selection.Width > 0)
            {
                var r = new Rect(ox + Selection.X * k, oy + Selection.Y * k, Selection.Width * k, Selection.Height * k); r.Inflate(-one / 2, -one / 2);
                dc.DrawRectangle(null, new Pen(Dark, 2 * one), r); dc.DrawRectangle(null, new Pen(White, 2 * one) { DashStyle = new DashStyle(new double[] { 3, 3 }, 0) }, r);
            }
            if (AtX >= 0 && Brush > 0)
            {
                int o = (Brush - 1) / 2; var r = new Rect(ox + (AtX - o) * k, oy + (AtY - o) * k, Brush * k, Brush * k);
                dc.DrawRectangle(null, new Pen(Dark, 3 * one), r); dc.DrawRectangle(null, new Pen(ByKeys ? Amber : White, one * (ByKeys ? 2 : 1)), r);
            }
            dc.Pop();
        }
        protected override void OnGotKeyboardFocus(KeyboardFocusChangedEventArgs e) { InvalidateVisual(); }
        protected override void OnLostKeyboardFocus(KeyboardFocusChangedEventArgs e) { InvalidateVisual(); }
        protected override AutomationPeer OnCreateAutomationPeer() { return new Peer(this); }
        sealed class Peer : FrameworkElementAutomationPeer { public Peer(MakerCanvas c) : base(c) { } protected override AutomationControlType GetAutomationControlTypeCore() { return AutomationControlType.Custom; } protected override string GetLocalizedControlTypeCore() { return "drawing canvas"; } protected override bool IsKeyboardFocusableCore() { return true; } }
    }
}
