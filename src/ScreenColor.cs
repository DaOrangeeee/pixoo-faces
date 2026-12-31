using System;

namespace PixooFaces
{
    /// <summary>
    /// How this Pixoo's colors are corrected. Many of its screens show white too blue. Red, Green and Blue are percent;
    /// Dark makes dark parts lighter (above 0) or darker (below 0).
    /// </summary>
    public sealed class ScreenColor
    {
        public readonly int Red, Green, Blue, Dark;
        public static readonly ScreenColor Off = new ScreenColor(100, 100, 100, 0);
        byte[][] table;

        public ScreenColor(int red, int green, int blue, int dark)
        {
            Red = Between(red, 20, 100); Green = Between(green, 20, 100); Blue = Between(blue, 20, 100); Dark = Between(dark, -60, 60);
        }

        static int Between(int v, int least, int most) { return Math.Max(least, Math.Min(most, v)); }
        public bool IsOff { get { return Red == 100 && Green == 100 && Blue == 100 && Dark == 0; } }
        public bool Same(ScreenColor o) { return o != null && o.Red == Red && o.Green == Green && o.Blue == Blue && o.Dark == Dark; }

        /// <summary>From the numbers 1 to 6 that version 1.5 used.</summary>
        public static ScreenColor FromNumber(int n) { n = n < 1 || n > 6 ? 0 : n - 1; return n == 0 ? Off : new ScreenColor(100, (int)Math.Round((255 - 15 * n) / 2.55), (int)Math.Round((255 - 35 * n) / 2.55), 0); }

        /// <summary>
        /// From the calibration: warm is how much less blue (0 is none, below 0 is less red instead), tint is more green (above 0) or
        /// more pink (below 0), in percent. The strongest color stays at 100, so no light is lost for nothing.
        /// </summary>
        public static ScreenColor From(double warm, double tint)
        {
            double r = 100 + Math.Min(0, warm) * 12, g = 100 - Math.Abs(warm) * 4 + tint, b = 100 - Math.Max(0, warm) * 8.5, k = 100 / Math.Max(r, Math.Max(g, b));
            return new ScreenColor((int)Math.Round(r * k), (int)Math.Round(g * k), (int)Math.Round(b * k), 0);
        }

        public byte[] Correct(byte[] frame)
        {
            if (IsOff) return frame;
            var t = table;
            if (t == null)
            {
                t = new byte[3][]; double curve = Math.Pow(2, -Dark / 60.0); var gain = new[] { Red, Green, Blue };
                for (int c = 0; c < 3; c++)
                {
                    t[c] = new byte[256];
                    for (int v = 1; v < 256; v++) t[c][v] = (byte)Math.Max(1, Math.Round(255 * Math.Pow(v / 255.0, curve) * gain[c] / 100));      // a lit dot stays lit
                }
                table = t;
            }
            var o = new byte[frame.Length];
            for (int i = 0; i < frame.Length; i++) o[i] = t[i % 3][frame[i]];
            return o;
        }

        /// <summary>The same picture with this correction already in it, sent as it is.</summary>
        public FaceImage On(FaceImage i)
        {
            var f = new byte[i.Frames.Length][]; for (int n = 0; n < f.Length; n++) f[n] = Correct(i.Frames[n]);
            return new FaceImage { Frames = f, SpeedMs = i.SpeedMs, AsIs = true };
        }

        // ---------------- pictures for the calibration ----------------

        static readonly string[] Digits = { ".#.##..#..#.###", "##...#.#.#..###", "##...#.#...###.", "#.##.####..#..#", "####..##...###.", ".###..####.####", "###..#..#.#..#.", "####.#####.####", "####.####..###." };

        static void Box(byte[] f, int x0, int y0, int w, int h, int r, int g, int b)
        {
            for (int y = y0; y < y0 + h; y++) for (int x = x0; x < x0 + w; x++) { int i = (y * FaceImage.Size + x) * 3; f[i] = (byte)r; f[i + 1] = (byte)g; f[i + 2] = (byte)b; }
        }

        /// <summary>Nine numbered boxes, each white as one of the nine corrections would show it.</summary>
        public static FaceImage Boxes(ScreenColor[] nine)
        {
            var f = new byte[FaceImage.FrameBytes]; var white = new byte[] { 255, 255, 255 };
            for (int n = 0; n < 9; n++)
            {
                var w = nine[n].Correct(white); int x0 = 1 + n % 3 * 21, y0 = 1 + n / 3 * 21; Box(f, x0, y0, 20, 20, w[0], w[1], w[2]);
                for (int k = 0; k < 15; k++) if (Digits[n][k] == '#') Box(f, x0 + 7 + k % 3 * 2, y0 + 5 + k / 3 * 2, 2, 2, 0, 0, 0);
            }
            return new FaceImage { Frames = new[] { f }, AsIs = true };
        }

        /// <summary>White, grays, skin, strong and soft colors: what gives a wrong correction away.</summary>
        public static FaceImage CheckPicture()
        {
            var f = new byte[FaceImage.FrameBytes];
            Box(f, 0, 0, 64, 12, 255, 255, 255);
            for (int i = 0; i < 8; i++) { int v = (int)Math.Round(255 * Math.Pow((i + 1) / 8.0, 1.6)); Box(f, i * 8, 13, 8, 9, v, v, v); }
            int[] skin = { 255, 224, 196, 234, 184, 146, 190, 128, 88, 104, 62, 42 }; for (int i = 0; i < 4; i++) Box(f, i * 16, 23, 16, 11, skin[i * 3], skin[i * 3 + 1], skin[i * 3 + 2]);
            int[] strong = { 255, 0, 0, 255, 140, 0, 255, 230, 0, 0, 200, 40, 0, 200, 220, 20, 80, 255, 140, 60, 255, 255, 60, 170 }; for (int i = 0; i < 8; i++) Box(f, i * 8, 35, 8, 14, strong[i * 3], strong[i * 3 + 1], strong[i * 3 + 2]);
            for (int x = 0; x < 64; x++) { int v = x * 255 / 63; Box(f, x, 50, 1, 7, v, v, v); double h = x / 64.0 * 6; int k = (int)h; int up = (int)(127 * (h - k)), dn = 127 - up; int[] c = k == 0 ? new[] { 255, 128 + up, 128 } : k == 1 ? new[] { 128 + dn, 255, 128 } : k == 2 ? new[] { 128, 255, 128 + up } : k == 3 ? new[] { 128, 128 + dn, 255 } : k == 4 ? new[] { 128 + up, 128, 255 } : new[] { 255, 128, 128 + dn }; Box(f, x, 58, 1, 6, c[0], c[1], c[2]); }
            return new FaceImage { Frames = new[] { f } };
        }
    }
}
