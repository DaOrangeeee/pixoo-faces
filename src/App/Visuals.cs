using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PixooFaces
{
    /// <summary>Keeps its child square, as wide as it is allowed to be.</summary>
    public class SquareBox : Decorator
    {
        protected override Size MeasureOverride(Size s)
        {
            double n = double.IsInfinity(s.Width) ? s.Height : s.Width;
            if (double.IsInfinity(n)) n = 128;
            if (Child != null) Child.Measure(new Size(n, n));
            return new Size(n, n);
        }
        protected override Size ArrangeOverride(Size s)
        {
            double n = Math.Min(s.Width, s.Height), dpi = VisualTreeHelper.GetDpi(this).DpiScaleX;
            // whole screen pixels per Pixoo pixel when that nearly fills the space, else smooth scaling
            double whole = Math.Floor(n * dpi / 64 + 0.01) * 64 / dpi; bool crisp = whole >= n * 0.88;
            if (crisp) n = whole;
            if (Child != null) RenderOptions.SetBitmapScalingMode(Child, crisp ? BitmapScalingMode.NearestNeighbor : BitmapScalingMode.HighQuality);
            if (Child != null) Child.Arrange(new Rect((s.Width - n) / 2, (s.Height - n) / 2, n, n));
            return s;
        }
    }

    /// <summary>Equal columns, as many as fit.</summary>
    public class CardPanel : Panel
    {
        const double Wanted = 196;
        static int Columns(double w) { return Math.Max(1, (int)(w / Wanted)); }
        double row;
        protected override Size MeasureOverride(Size s)
        {
            double w = double.IsInfinity(s.Width) ? Wanted * 3 : s.Width;
            int c = Columns(w); row = 0;
            foreach (UIElement e in InternalChildren) { e.Measure(new Size(CardWidth(w, c), double.PositiveInfinity)); row = Math.Max(row, e.DesiredSize.Height); }
            return new Size(w, row * ((InternalChildren.Count + c - 1) / c));
        }
        static double CardWidth(double w, int c) { return Math.Min(Math.Floor(w / c), 300); }
        protected override Size ArrangeOverride(Size s)
        {
            int c = Columns(s.Width), i = 0; double w = CardWidth(s.Width, c);
            foreach (UIElement e in InternalChildren) { e.Arrange(new Rect(i % c * w, i / c * row, w, row)); i++; }
            return s;
        }
    }

    /// <summary>The left side: the big panel at the top as large as fits, the face's name right under it, controls at the bottom.</summary>
    public class StagePanel : Panel
    {
        double led;
        protected override Size MeasureOverride(Size s)
        {
            InternalChildren[1].Measure(new Size(s.Width, double.PositiveInfinity)); InternalChildren[2].Measure(new Size(s.Width, double.PositiveInfinity));
            led = Math.Max(140, Math.Min(s.Width, s.Height - InternalChildren[1].DesiredSize.Height - InternalChildren[2].DesiredSize.Height));
            InternalChildren[0].Measure(new Size(s.Width, led));
            return new Size(s.Width, s.Height);
        }
        protected override Size ArrangeOverride(Size s)
        {
            double name = InternalChildren[1].DesiredSize.Height, low = InternalChildren[2].DesiredSize.Height;
            InternalChildren[0].Arrange(new Rect(0, 0, s.Width, led));
            var view = InternalChildren[0] as LedView; double under = view != null && view.Frame.Height > 0 ? view.Frame.Height : led;
            InternalChildren[1].Arrange(new Rect(0, under, s.Width, name));
            InternalChildren[2].Arrange(new Rect(0, Math.Max(led + name, s.Height - low), s.Width, low));
            return s;
        }
    }

    /// <summary>Plays a FaceImage into 64x64 or larger bitmaps in step with the clock.</summary>
    public sealed class Player
    {
        public FaceImage Image; int shown = -1;
        public byte[] Next(long ms, bool still)
        {
            if (Image == null) return null;
            int f = still ? 0 : (int)(ms / Image.SpeedMs % Image.Frames.Length);
            if (f == shown) return null;
            shown = f; return Image.Frames[f];
        }
        public void Set(FaceImage i) { if (!ReferenceEquals(Image, i)) { Image = i; shown = -1; } }
        public void Again() { shown = -1; }
    }

    /// <summary>The large panel: 64 x 64 round LEDs that glow, in a black frame like the real one.</summary>
    public class LedView : FrameworkElement
    {
        WriteableBitmap bmp; int cell; int[] buf; float[] core; byte[] rgb = new byte[FaceImage.FrameBytes];
        readonly float[] soft = new float[FaceImage.FrameBytes]; readonly float[] tmp = new float[FaceImage.FrameBytes];
        bool off;
        public bool Off { get { return off; } set { if (off != value) { off = value; Paint(); InvalidateVisual(); } } }
        public void SetFrame(byte[] frame) { rgb = frame ?? new byte[FaceImage.FrameBytes]; Paint(); }
        double Dpi { get { return VisualTreeHelper.GetDpi(this).DpiScaleX; } }
        const double Bezel = 0.045;

        protected override Size MeasureOverride(Size s) { double n = Math.Min(s.Width, s.Height); if (double.IsInfinity(n)) n = 400; return new Size(n, n); }
        protected override Size ArrangeOverride(Size s) { Fit(s); return s; }
        protected override void OnDpiChanged(DpiScale a, DpiScale b) { Fit(RenderSize); InvalidateVisual(); }

        void Fit(Size s)
        {
            double n = Math.Min(s.Width, s.Height) * (1 - 2 * Bezel) * Dpi;
            int c = Math.Max(2, Math.Min(16, (int)(n / 64)));
            if (c == cell) return;
            cell = c;
            bmp = new WriteableBitmap(64 * c, 64 * c, 96, 96, PixelFormats.Bgr32, null);
            buf = new int[64 * c * 64 * c];
            core = new float[c * c];
            double r = c * 0.42;
            for (int y = 0; y < c; y++) for (int x = 0; x < c; x++)
            {
                // squarish dot with a soft edge, brightest in the middle
                double dx = Math.Abs(x + .5 - c / 2.0) / r, dy = Math.Abs(y + .5 - c / 2.0) / r;
                double d = Math.Pow(Math.Pow(dx, 3.2) + Math.Pow(dy, 3.2), 1 / 3.2);
                double edge = Math.Max(0, Math.Min(1, (1.08 - d) * r));
                core[y * c + x] = (float)(edge * (1 - 0.16 * d * d));
            }
            Paint();
        }

        void Paint()
        {
            if (bmp == null) return;
            // light spilling onto the neighbours: a small blur of the picture
            Blur(rgb, soft, tmp);
            int c = cell, w = 64 * c; float dim = off ? 0.0f : 1f;
            for (int y = 0; y < w; y++)
            {
                int ly = y / c, ky = y % c; float fy = (y + .5f) / c - .5f; int y0 = Math.Max(0, (int)Math.Floor(fy)), y1 = Math.Min(63, (int)Math.Floor(fy) + 1); float ty = fy - (float)Math.Floor(fy);
                for (int x = 0; x < w; x++)
                {
                    int lx = x / c; float k = core[ky * c + x % c]; int i = (ly * 64 + lx) * 3;
                    float fx = (x + .5f) / c - .5f; float fl = (float)Math.Floor(fx); int x0 = Math.Max(0, (int)fl), x1 = Math.Min(63, (int)fl + 1); float tx = fx - fl;
                    int a = (y0 * 64 + x0) * 3, b = (y0 * 64 + x1) * 3, d = (y1 * 64 + x0) * 3, e = (y1 * 64 + x1) * 3, o = 0;
                    for (int ch = 0; ch < 3; ch++)
                    {
                        float g = (soft[a + ch] * (1 - tx) + soft[b + ch] * tx) * (1 - ty) + (soft[d + ch] * (1 - tx) + soft[e + ch] * tx) * ty;
                        float v = Math.Max(rgb[i + ch] * k * dim, 11f * k + 3f) + g * 0.34f * (1 - k) * dim;    // the dot keeps its true colour, the glow fills the gaps
                        o = o << 8 | (v > 255 ? 255 : (int)v);
                    }
                    buf[y * w + x] = o;
                }
            }
            bmp.WritePixels(new Int32Rect(0, 0, w, w), buf, w * 4, 0);
        }

        internal static void Blur(byte[] src, float[] dst, float[] t)
        {
            for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++) for (int c = 0; c < 3; c++)
            { int i = (y * 64 + x) * 3 + c; t[i] = (src[(y * 64 + Math.Max(0, x - 1)) * 3 + c] + 2 * src[i] + src[(y * 64 + Math.Min(63, x + 1)) * 3 + c]) / 4f; }
            for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++) for (int c = 0; c < 3; c++)
            { int i = (y * 64 + x) * 3 + c; dst[i] = (t[(Math.Max(0, y - 1) * 64 + x) * 3 + c] + 2 * t[i] + t[(Math.Min(63, y + 1) * 64 + x) * 3 + c]) / 4f; }
        }

        /// <summary>Where the black frame is drawn.</summary>
        public Rect Frame { get { double n = Side(); return new Rect(0, 0, n, n); } }
        double Side() { return Math.Min(Math.Min(RenderSize.Width, RenderSize.Height), 64 * cell / Dpi / (1 - 2 * Bezel)); }

        protected override void OnRender(DrawingContext dc)
        {
            if (bmp == null) return;
            var f = Frame; double d = Dpi, n = 64 * cell / d;
            dc.DrawRoundedRectangle(new SolidColorBrush(Color.FromRgb(5, 5, 7)), new Pen(new SolidColorBrush(Color.FromRgb(48, 51, 60)), 1), f, f.Width * 0.05, f.Width * 0.05);
            double x = Math.Round((f.X + (f.Width - n) / 2) * d) / d, y = Math.Round((f.Y + (f.Height - n) / 2) * d) / d;
            RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.NearestNeighbor);
            dc.DrawImage(bmp, new Rect(x, y, n, n));
        }
        protected override System.Windows.Automation.Peers.AutomationPeer OnCreateAutomationPeer() { return new System.Windows.Automation.Peers.FrameworkElementAutomationPeer(this); }
    }

    /// <summary>The light the Pixoo throws on the wall behind it, as a small blurred picture.</summary>
    public sealed class AmbientLight
    {
        const int N = 48, In = 24, Pad = (N - In) / 2;
        public readonly WriteableBitmap Bitmap = new WriteableBitmap(N, N, 96, 96, PixelFormats.Pbgra32, null);
        public const double Scale = N / (double)In;
        readonly float[] a = new float[N * N * 3], b = new float[N * N * 3]; readonly byte[] o = new byte[N * N * 4];

        public void Paint(byte[] rgb, bool off)
        {
            Array.Clear(a, 0, a.Length);
            if (rgb != null && !off)
                for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++) for (int c = 0; c < 3; c++)
                    a[((Pad + y * In / 64) * N + Pad + x * In / 64) * 3 + c] += rgb[(y * 64 + x) * 3 + c] / 7.1f;
            for (int pass = 0; pass < 3; pass++) { Box(a, b, 3); Box(b, a, N * 3); }
            for (int i = 0; i < N * N; i++)
            {
                float r = a[i * 3], g = a[i * 3 + 1], bl = a[i * 3 + 2], m = Math.Max(r, Math.Max(g, bl));
                float edge = Math.Min(Math.Min(i % N, N - 1 - i % N), Math.Min(i / N, N - 1 - i / N)) / 9f; if (edge > 1) edge = 1;
                float k = 0.42f * edge;             // light only adds, so alpha stays low
                o[i * 4] = (byte)(bl * k); o[i * 4 + 1] = (byte)(g * k); o[i * 4 + 2] = (byte)(r * k); o[i * 4 + 3] = (byte)(m * k);
            }
            Bitmap.WritePixels(new Int32Rect(0, 0, N, N), o, N * 4, 0);
        }

        static void Box(float[] s, float[] d, int step)
        {
            const int R = 3;
            for (int y = 0; y < N; y++) for (int x = 0; x < N; x++)
            {
                int p = step == 3 ? x : y, i = (y * N + x) * 3;
                for (int c = 0; c < 3; c++)
                {
                    float t = 0;
                    for (int k = -R; k <= R; k++) if (p + k >= 0 && p + k < N) t += s[i + k * step + c];
                    d[i + c] = t / (2 * R + 1);
                }
            }
        }
    }
}
