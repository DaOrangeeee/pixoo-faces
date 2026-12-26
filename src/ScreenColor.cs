using System;

namespace PixooFaces
{
    /// <summary>Many Pixoo screens show white too blue. The owner looks at a test picture and picks the number that is really white, and every picture is corrected by that much.</summary>
    public static class ScreenColor
    {
        public const int Most = 6;      // 1 changes nothing
        public static int Clean(int number) { return number < 1 || number > Most ? 1 : number; }
        /// <summary>What white becomes: red stays, green goes down a little and blue more.</summary>
        public static byte[] White(int number) { int n = Clean(number) - 1; return new[] { (byte)255, (byte)(255 - 15 * n), (byte)(255 - 35 * n) }; }

        public static byte[] Correct(byte[] frame, int number)
        {
            if (Clean(number) == 1) return frame;
            var w = White(number); var o = new byte[frame.Length];
            for (int i = 0; i < frame.Length; i++) { int v = frame[i]; o[i] = (byte)(v == 0 ? 0 : Math.Max(1, (v * w[i % 3] + 127) / 255)); }
            return o;
        }

        static readonly string[] Digits = { ".#.##..#..#.###", "##...#.#.#..###", "##...#.#...###.", "#.##.####..#..#", "####..##...###.", ".###..####.####" };

        /// <summary>Six numbered boxes, each with a warmer white. It is sent as it is, whatever number is chosen.</summary>
        public static FaceImage TestPicture()
        {
            var f = new byte[FaceImage.FrameBytes];
            for (int n = 0; n < Most; n++)
            {
                var w = White(n + 1); int x0 = 1 + n % 3 * 21, y0 = 1 + n / 3 * 32;
                for (int y = 0; y < 30; y++)
                    for (int x = 0; x < 20; x++)
                    {
                        int dx = x - 5, dy = y - 7;
                        if (dx >= 0 && dx < 9 && dy >= 0 && dy < 15 && Digits[n][dy / 3 * 3 + dx / 3] == '#') continue;
                        Array.Copy(w, 0, f, ((y0 + y) * FaceImage.Size + x0 + x) * 3, 3);
                    }
            }
            return new FaceImage { Frames = new[] { f }, AsIs = true };
        }
    }
}
