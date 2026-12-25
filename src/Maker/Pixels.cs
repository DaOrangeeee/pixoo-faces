using System;
using System.Globalization;
using System.IO;
using System.IO.Compression;

namespace PixooFaces.Maker
{
    /// <summary>Colors are 0xRRGGBB numbers. A drawing is 64x64 of them, row by row; Clear means the background shows.</summary>
    public static class Px
    {
        public const int N = 64, Count = N * N, Clear = -1;

        public static int Rgb(int r, int g, int b) { return Clamp(r) << 16 | Clamp(g) << 8 | Clamp(b); }
        static int Clamp(int v) { return v < 0 ? 0 : v > 255 ? 255 : v; }
        public static int R(int c) { return c >> 16 & 255; }
        public static int G(int c) { return c >> 8 & 255; }
        public static int B(int c) { return c & 255; }

        /// <summary>From a (t = 0) to b (t = 1).</summary>
        public static int Mix(int a, int b, double t)
        {
            return Rgb((int)Math.Round(R(a) + (R(b) - R(a)) * t), (int)Math.Round(G(a) + (G(b) - G(a)) * t), (int)Math.Round(B(a) + (B(b) - B(a)) * t));
        }
        public static double Light(int c) { return (0.299 * R(c) + 0.587 * G(c) + 0.114 * B(c)) / 255; }

        /// <summary>Hue 0 to 360, strength and brightness 0 to 1.</summary>
        public static int FromHsv(double h, double s, double v)
        {
            h = ((h % 360) + 360) % 360 / 60; int i = (int)h; double f = h - i;
            double p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f)), r, g, b;
            switch (i) { case 0: r = v; g = t; b = p; break; case 1: r = q; g = v; b = p; break; case 2: r = p; g = v; b = t; break; case 3: r = p; g = q; b = v; break; case 4: r = t; g = p; b = v; break; default: r = v; g = p; b = q; break; }
            return Rgb((int)Math.Round(r * 255), (int)Math.Round(g * 255), (int)Math.Round(b * 255));
        }
        public static void ToHsv(int c, out double h, out double s, out double v)
        {
            double r = R(c) / 255.0, g = G(c) / 255.0, b = B(c) / 255.0, max = Math.Max(r, Math.Max(g, b)), min = Math.Min(r, Math.Min(g, b)), d = max - min;
            v = max; s = max == 0 ? 0 : d / max;
            h = d == 0 ? 0 : max == r ? 60 * ((g - b) / d) : max == g ? 60 * ((b - r) / d + 2) : 60 * ((r - g) / d + 4);
            if (h < 0) h += 360;
        }

        public static string Hex(int c) { return "#" + (c & 0xFFFFFF).ToString("X6"); }
        /// <summary>Accepts #F80, F80, #FF8800 and FF8800.</summary>
        public static bool TryHex(string s, out int c)
        {
            c = 0; s = (s ?? "").Trim().TrimStart('#');
            if (s.Length == 3) s = "" + s[0] + s[0] + s[1] + s[1] + s[2] + s[2];
            return s.Length == 6 && int.TryParse(s, NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out c);
        }

        public static int[] Blank() { var p = new int[Count]; for (int i = 0; i < Count; i++) p[i] = Clear; return p; }
        public static int[] Copy(int[] p) { return (int[])p.Clone(); }
        public static bool Same(int[] a, int[] b) { if (ReferenceEquals(a, b)) return true; for (int i = 0; i < Count; i++) if (a[i] != b[i]) return false; return true; }
    }

    /// <summary>A small see-through picture: a stamp, some text, or a piece that was cut out.</summary>
    public sealed class Sprite
    {
        public readonly int W, H; public readonly int[] Px;
        public Sprite(int w, int h) { W = w; H = h; Px = new int[w * h]; for (int i = 0; i < Px.Length; i++) Px[i] = Maker.Px.Clear; }

        public Sprite Scaled(int k) { var s = new Sprite(W * k, H * k); for (int i = 0; i < s.Px.Length; i++) s.Px[i] = Px[i / s.W / k * W + i % s.W / k]; return s; }
        public Sprite FlippedX() { var s = new Sprite(W, H); for (int i = 0; i < Px.Length; i++) s.Px[i / W * W + W - 1 - i % W] = Px[i]; return s; }
        public Sprite FlippedY() { var s = new Sprite(W, H); for (int i = 0; i < Px.Length; i++) s.Px[(H - 1 - i / W) * W + i % W] = Px[i]; return s; }
        /// <summary>The same shape in shades of one color.</summary>
        public Sprite Tinted(int c)
        {
            double top = 0.01; foreach (int p in Px) if (p >= 0) top = Math.Max(top, Maker.Px.Light(p));
            var s = new Sprite(W, H);
            for (int i = 0; i < Px.Length; i++) if (Px[i] >= 0) s.Px[i] = Maker.Px.Mix(0, c, 0.25 + 0.75 * Maker.Px.Light(Px[i]) / top);
            return s;
        }
        public void DrawOn(int[] p, int x, int y)
        {
            for (int j = Math.Max(0, -y); j < H && y + j < Maker.Px.N; j++) for (int i = Math.Max(0, -x); i < W && x + i < Maker.Px.N; i++)
                if (Px[j * W + i] >= 0) p[(y + j) * Maker.Px.N + x + i] = Px[j * W + i];
        }
    }

    public enum BackKind { Plain, Down, Across, Diagonal, Round }

    /// <summary>What shows where nothing is drawn: one color, or two that blend.</summary>
    public sealed class Back
    {
        public static readonly Back Black = new Back(BackKind.Plain, 0, 0);
        public readonly BackKind Kind; public readonly int A, B;
        int[] made;
        public Back(BackKind kind, int a, int b) { Kind = kind; A = a; B = kind == BackKind.Plain ? a : b; }
        public bool Same(Back o) { return Kind == o.Kind && A == o.A && B == o.B; }

        /// <summary>Do not change the result.</summary>
        public int[] Pixels
        {
            get
            {
                if (made != null) return made;
                var p = new int[Px.Count];
                for (int i = 0; i < Px.Count; i++)
                {
                    double x = i % 64, y = i / 64, t = 0;
                    if (Kind == BackKind.Down) t = y / 63; else if (Kind == BackKind.Across) t = x / 63; else if (Kind == BackKind.Diagonal) t = (x + y) / 126;
                    else if (Kind == BackKind.Round) t = Math.Min(1, Math.Sqrt((x - 31.5) * (x - 31.5) + (y - 31.5) * (y - 31.5)) / 44);
                    p[i] = t == 0 ? A : Px.Mix(A, B, t);
                }
                return made = p;
            }
        }
    }

    /// <summary>One frame. Never changes once made, so undo steps and copies can share it.</summary>
    public sealed class Frame
    {
        int[] px; byte[] packed; public readonly Back Back;
        public Frame(int[] pixels, Back back) { if (pixels.Length != Px.Count) throw new ArgumentException("size"); px = pixels; Back = back; }

        /// <summary>The drawing without its background. Do not change it; make a new frame.</summary>
        public int[] Pixels { get { if (px == null) px = Unpack(packed); return px; } }

        /// <summary>Squeezes a frame that only the undo history still needs. It opens again by itself.</summary>
        public void Pack()
        {
            if (px == null) return;
            if (packed == null)
            {
                var raw = new byte[Px.Count * 4]; Buffer.BlockCopy(px, 0, raw, 0, raw.Length);
                using (var m = new MemoryStream()) { using (var d = new DeflateStream(m, CompressionMode.Compress)) d.Write(raw, 0, raw.Length); packed = m.ToArray(); }
            }
            px = null;
        }
        static int[] Unpack(byte[] b)
        {
            var raw = new byte[Px.Count * 4]; int at = 0, n;
            using (var d = new DeflateStream(new MemoryStream(b), CompressionMode.Decompress)) while (at < raw.Length && (n = d.Read(raw, at, raw.Length - at)) > 0) at += n;
            var p = new int[Px.Count]; Buffer.BlockCopy(raw, 0, p, 0, raw.Length); return p;
        }
        public int Bytes { get { return (px == null ? 0 : Px.Count * 4) + (packed == null ? 0 : packed.Length); } }

        public int[] Flat() { return Flatten(Pixels, Back); }
        public static int[] Flatten(int[] p, Back back) { var b = back.Pixels; var o = new int[Px.Count]; for (int i = 0; i < Px.Count; i++) o[i] = p[i] < 0 ? b[i] : p[i]; return o; }
        public bool Same(Frame o) { return ReferenceEquals(this, o) || Back.Same(o.Back) && Px.Same(Pixels, o.Pixels); }
        public Frame With(int[] pixels) { return new Frame(pixels, Back); }
    }
}
