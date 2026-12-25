using System;
using System.Collections.Generic;

namespace PixooFaces.Maker
{
    public sealed class EffectOptions
    {
        public string Text = "HELLO"; public int TextSize = 2, Color = 0xFFFFFF;
        public int Amount = 1;          // 0 a little, 1 some, 2 a lot
        public int Direction;           // 0 from the left, 1 right, 2 top, 3 bottom. For text: 0 top, 1 middle, 2 bottom
        public bool Behind = true;      // only where nothing is drawn
        public bool Stripes = true;     // for the rainbow
    }

    /// <summary>Builds moving frames from a picture. One picture becomes many frames. If there are frames already, they keep playing underneath,
    /// so effects can be put on top of each other. All of them loop without a jump.</summary>
    public static class Effects
    {
        public static readonly string[] Names = { "Moving text", "Snow", "Rain", "Stars", "Sparkle", "Pulse", "Slide in", "Rainbow" };

        public static Frame[] Build(string name, IList<Frame> source, EffectOptions o, out int speed)
        {
            int wanted = 24; speed = 100;
            switch (name)
            {
                case "Moving text": wanted = TextFrames(o); speed = 80; break;
                case "Snow": wanted = 32; break;
                case "Rain": wanted = 16; speed = 60; break;
                case "Stars": wanted = 24; speed = 120; break;
                case "Sparkle": wanted = 24; break;
                case "Pulse": wanted = 16; speed = 80; break;
                case "Slide in": wanted = 30; speed = 60; break;
                case "Rainbow": wanted = 24; speed = 80; break;
                default: throw new ArgumentException(name);
            }
            int n = wanted;
            if (source.Count > 1) { int k = (wanted + source.Count - 1) / source.Count; while (k > 1 && k * source.Count > Document.MaxFrames) k--; n = k * source.Count; }
            var made = new Frame[n]; var rnd = new Random(7);
            Action<int, int[], Frame> paint;
            switch (name)
            {
                case "Moving text": paint = Text(o, n); break;
                case "Snow": paint = Snow(o, n, rnd); break;
                case "Rain": paint = Rain(o, n, rnd); break;
                case "Stars": paint = Stars(o, n, rnd, source); break;
                case "Sparkle": paint = Sparkle(o, n, rnd, source); break;
                case "Pulse": paint = Pulse(o, n); break;
                case "Slide in": paint = Slide(o, n); break;
                default: paint = Rainbow(o, n); break;
            }
            for (int t = 0; t < n; t++) { var f = source[t % source.Count]; var p = Px.Copy(f.Pixels); paint(t, p, f); made[t] = new Frame(p, f.Back); }
            return made;
        }

        // light falls on top of what is there; "behind" keeps the drawing in front
        static void Put(int[] p, Frame f, int x, int y, int c, double strength, bool behind)
        {
            if (x < 0 || y < 0 || x > 63 || y > 63) return;
            int i = y * 64 + x; if (behind && f.Pixels[i] >= 0) return;
            p[i] = Px.Mix(p[i] < 0 ? f.Back.Pixels[i] : p[i], c, strength);
        }
        static double Wave(double turns) { return 0.5 - 0.5 * Math.Cos(turns * 2 * Math.PI); }      // 0, up to 1, and back

        static Action<int, int[], Frame> Snow(EffectOptions o, int n, Random r)
        {
            int many = new[] { 14, 30, 60 }[o.Amount]; var x0 = new int[many]; var y0 = new int[many]; var sway = new double[many];
            for (int i = 0; i < many; i++) { x0[i] = r.Next(64); y0[i] = r.Next(64); sway[i] = r.NextDouble(); }
            return delegate(int t, int[] p, Frame f)
            {
                for (int i = 0; i < many; i++)
                {
                    int depth = i % 3;      // far, middle, near: near ones are bright, big and fast
                    int y = (y0[i] + (depth == 2 ? 2 : 1) * 64 * t / n) % 64, x = (x0[i] + (int)Math.Round(Math.Sin((sway[i] + (double)t / n) * 2 * Math.PI) * (1 + depth)) + 64) % 64;
                    double s = depth == 0 ? 0.45 : depth == 1 ? 0.75 : 1;
                    Put(p, f, x, y, o.Color, s, o.Behind);
                    if (i % 6 == 5) { Put(p, f, x + 1, y, o.Color, s, o.Behind); Put(p, f, x, y + 1, o.Color, s, o.Behind); Put(p, f, x + 1, y + 1, o.Color, s, o.Behind); }
                }
            };
        }

        static Action<int, int[], Frame> Rain(EffectOptions o, int n, Random r)
        {
            int many = new[] { 10, 22, 44 }[o.Amount]; var x0 = new int[many]; var y0 = new int[many];
            for (int i = 0; i < many; i++) { x0[i] = r.Next(64); y0[i] = r.Next(68); }
            return delegate(int t, int[] p, Frame f)
            {
                for (int i = 0; i < many; i++)
                {
                    int near = i % 2, y = (y0[i] + (1 + near) * 68 * t / n) % 68, len = 3 + near * 2;
                    for (int k = 0; k < len; k++) Put(p, f, x0[i], y - k, o.Color, (near == 1 ? 0.95 : 0.55) * (1 - k / (double)(len + 1)), o.Behind);
                    if (y >= 64) { Put(p, f, x0[i] - 1 - (y - 64) / 2, 62, o.Color, 0.6, o.Behind); Put(p, f, x0[i] + 1 + (y - 64) / 2, 62, o.Color, 0.6, o.Behind); Put(p, f, x0[i], 63, o.Color, 0.6, o.Behind); }     // a splash
                }
            };
        }

        static Action<int, int[], Frame> Stars(EffectOptions o, int n, Random r, IList<Frame> source)
        {
            var free = new List<int>();
            for (int i = 0; i < Px.Count; i++) { bool ok = true; if (o.Behind) foreach (var f in source) if (f.Pixels[i] >= 0) { ok = false; break; } if (ok) free.Add(i); }
            int many = Math.Min(new[] { 14, 30, 60 }[o.Amount], free.Count / 12 + (free.Count > 0 ? 1 : 0)); var at = new int[many]; var phase = new double[many];
            for (int i = 0; i < many; i++) { at[i] = free[r.Next(free.Count)]; phase[i] = r.NextDouble(); }
            return delegate(int t, int[] p, Frame f)
            {
                for (int i = 0; i < many; i++)
                {
                    double s = Wave(phase[i] + (i % 3 + 1) * t / (double)n); int x = at[i] % 64, y = at[i] / 64;
                    Put(p, f, x, y, o.Color, 0.25 + 0.75 * s, o.Behind);
                    if (i % 7 == 0 && s > 0.8) for (int k = 0; k < 4; k++) Put(p, f, x + (k == 0 ? 1 : k == 1 ? -1 : 0), y + (k == 2 ? 1 : k == 3 ? -1 : 0), o.Color, 0.45, o.Behind);
                }
            };
        }

        static Action<int, int[], Frame> Sparkle(EffectOptions o, int n, Random r, IList<Frame> source)
        {
            var on = new List<int>(); var p0 = source[0].Pixels;
            for (int i = 0; i < Px.Count; i++) if (p0[i] >= 0 && Px.Light(p0[i]) > 0.2) on.Add(i);
            if (on.Count == 0) for (int i = 0; i < Px.Count; i++) on.Add(i);
            int many = new[] { 4, 9, 18 }[o.Amount]; const int life = 6; var at = new int[many]; var born = new int[many];
            for (int i = 0; i < many; i++) { at[i] = on[r.Next(on.Count)]; born[i] = (int)((i + r.NextDouble() * 0.8) * n / many); }
            return delegate(int t, int[] p, Frame f)
            {
                for (int i = 0; i < many; i++)
                {
                    int age = ((t - born[i]) % n + n) % n; if (age >= life) continue;
                    double s = Wave((age + 0.5) / life); int arm = s > 0.8 ? 2 : s > 0.3 ? 1 : 0, x = at[i] % 64, y = at[i] / 64;
                    Put(p, f, x, y, o.Color, 0.4 + 0.6 * s, false);
                    for (int k = 1; k <= arm; k++) { double d = s * (k == 1 ? 0.8 : 0.4); Put(p, f, x + k, y, o.Color, d, false); Put(p, f, x - k, y, o.Color, d, false); Put(p, f, x, y + k, o.Color, d, false); Put(p, f, x, y - k, o.Color, d, false); }
                }
            };
        }

        static Action<int, int[], Frame> Pulse(EffectOptions o, int n)
        {
            double deep = new[] { 0.35, 0.6, 0.85 }[o.Amount];
            return delegate(int t, int[] p, Frame f)
            {
                double k = 1 - deep * Wave(t / (double)n); var b = f.Back.Pixels;
                bool any = false; foreach (int c in p) if (c >= 0) { any = true; break; }
                for (int i = 0; i < Px.Count; i++) if (p[i] >= 0) p[i] = Px.Mix(0, p[i], k); else if (!any) p[i] = Px.Mix(0, b[i], k);     // an empty drawing pulses its background
            };
        }

        static Action<int, int[], Frame> Slide(EffectOptions o, int n)
        {
            int dx = o.Direction == 0 ? -1 : o.Direction == 1 ? 1 : 0, dy = o.Direction == 2 ? -1 : o.Direction == 3 ? 1 : 0, move = Math.Max(2, n / 2);
            return delegate(int t, int[] p, Frame f)
            {
                double left = t >= move ? 0 : 1 - t / (double)move; int d = (int)Math.Round(64 * left * left * left);      // fast at first, then settling
                var s = f.Pixels;
                for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++) { int fx = x - dx * d, fy = y - dy * d; p[y * 64 + x] = fx < 0 || fy < 0 || fx > 63 || fy > 63 ? Px.Clear : s[fy * 64 + fx]; }
            };
        }

        static Action<int, int[], Frame> Rainbow(EffectOptions o, int n)
        {
            return delegate(int t, int[] p, Frame f)
            {
                double turn = 360.0 * t / n; bool any = false; foreach (int c in p) if (c >= 0) { any = true; break; }
                for (int i = 0; i < Px.Count; i++)
                {
                    int c = p[i]; if (c < 0) { if (any) continue; c = f.Back.Pixels[i]; }
                    double h, s, v; Px.ToHsv(c, out h, out s, out v);
                    p[i] = o.Stripes ? Px.FromHsv((i % 64 + i / 64) * 360.0 / 64 - turn, 0.85, v) : Px.FromHsv(h + turn, s, v);
                }
            };
        }

        // ---- text ----
        /// <summary>How far the words jump per frame. 1 or 2 looks smooth; long text needs more, as there are 40 frames at most.</summary>
        public static int TextStep(EffectOptions o) { int way = 64 + TextWidth(o); return Math.Max(2, (way + Document.MaxFrames - 1) / Document.MaxFrames); }
        static int TextWidth(EffectOptions o) { return PixelFont.Width(PixelFont.Plain(o.Text).Replace('\n', ' ').Trim(), o.TextSize); }
        static int TextFrames(EffectOptions o) { int s = TextStep(o); return Math.Max(2, Math.Min(Document.MaxFrames, (64 + TextWidth(o) + s - 1) / s)); }

        static Action<int, int[], Frame> Text(EffectOptions o, int n)
        {
            var s = PixelFont.Render(PixelFont.Plain(o.Text).Replace('\n', ' '), o.TextSize, o.Color, 1);
            int way = 64 + (s == null ? 0 : s.W), edge = Px.Light(o.Color) > 0.35 ? 0x000000 : 0xFFFFFF;
            return delegate(int t, int[] p, Frame f)
            {
                if (s == null) return;
                int x = 64 - (int)((long)way * t / n), y = o.Direction == 0 ? 3 : o.Direction == 1 ? (64 - s.H) / 2 : 61 - s.H;
                // a dark edge keeps the words readable on any picture
                for (int j = 0; j < s.H; j++) for (int i = 0; i < s.W; i++) if (s.Px[j * s.W + i] >= 0)
                    for (int b = -1; b <= 1; b++) for (int a = -1; a <= 1; a++) { int q = (y + j + b) * 64 + x + i + a; if (x + i + a >= 0 && x + i + a < 64 && f.Pixels[q] >= 0) p[q] = edge; }
                s.DrawOn(p, x, y);
            };
        }
    }
}
