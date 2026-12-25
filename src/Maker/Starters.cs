using System;

namespace PixooFaces.Maker
{
    /// <summary>Simple pictures to begin with, drawn here so there are no files to ship.</summary>
    public static class Starters
    {
        public static readonly string[] Names = { "Heartbeat", "Sunset", "Snowy night", "Big smile", "Name sign", "Campfire" };

        public static Frame[] Make(string name, out int speed)
        {
            speed = 200; var p = Px.Blank(); var o = new EffectOptions();
            switch (name)
            {
                case "Heartbeat":
                    Stamps.Get("Heart").Scaled(4).DrawOn(p, 6, 8); o.Amount = 1;
                    return Effects.Build("Pulse", new[] { new Frame(p, new Back(BackKind.Round, 0x4A1030, 0x12040E)) }, o, out speed);
                case "Sunset":
                    Draw.Shape(p, 16, 14, 47, 45, true, true, 1, 0xFFD55C, false, false);
                    for (int y = 14; y < 40; y++) for (int x = 16; x < 48; x++) if (p[y * 64 + x] >= 0) p[y * 64 + x] = Px.Mix(0xFFE98A, 0xFF6A4D, (y - 14) / 26.0);
                    for (int y = 40; y < 64; y++) for (int x = 0; x < 64; x++) p[y * 64 + x] = Px.Mix(0x31356E, 0x0E1030, (y - 40) / 24.0);
                    int[] wide = { 13, 9, 11, 6, 8, 3, 4 };
                    for (int k = 0; k < wide.Length; k++) for (int x = 32 - wide[k]; x < 32 + wide[k]; x++) p[(41 + k * 3) * 64 + x] = Px.Mix(0xFFB45C, 0xB4486A, k / 7.0);
                    return new[] { new Frame(p, new Back(BackKind.Down, 0x2A1A5E, 0xFF7A5C)) };
                case "Snowy night":
                    for (int x = 0; x < 64; x++) { int top = 47 + (int)Math.Round(3 * Math.Sin(x / 9.0) + 2 * Math.Sin(x / 4.0 + 1)); for (int y = top; y < 64; y++) p[y * 64 + x] = Px.Mix(0xDCE8FF, 0x6E8CCB, Math.Min(1, (y - top) / 16.0)); }
                    Stamps.Get("Tree").DrawOn(p, 3, 34); Stamps.Get("House").DrawOn(p, 24, 37); Stamps.Get("Tree").DrawOn(p, 47, 36); Stamps.Get("Moon").DrawOn(p, 47, 5);
                    o.Behind = false;
                    return Effects.Build("Snow", new[] { new Frame(p, new Back(BackKind.Down, 0x070B2A, 0x2C4C94)) }, o, out speed);
                case "Big smile":
                    Stamps.Get("Smile").Scaled(4).DrawOn(p, 6, 6);
                    return new[] { new Frame(p, new Back(BackKind.Plain, 0x2456B8, 0x2456B8)) };
                case "Name sign":
                    Draw.Shape(p, 2, 14, 61, 49, false, false, 2, 0xFFFFFF, false, false);
                    PixelFont.Render("YOUR\nNAME", 2, 0xFFFFFF, 1).DrawOn(p, 20, 23);
                    return Effects.Build("Rainbow", new[] { new Frame(p, Back.Black) }, o, out speed);
                default:
                    var a = new Frame[6]; speed = 120; var fire = Stamps.Get("Flame").Scaled(3); var r = new Random(3);
                    for (int f = 0; f < a.Length; f++)
                    {
                        p = Px.Blank(); double turn = f * 2 * Math.PI / a.Length;
                        for (int y = 0; y < fire.H; y++) for (int x = 0; x < fire.W; x++)     // the tips sway more than the bottom
                        { int c = fire.Px[y * fire.W + x], sx = 15 + x + (int)Math.Round(Math.Sin(turn + y / 7.0) * (fire.H - y) / 14.0); if (c >= 0) p[(9 + y) * 64 + sx] = c; }
                        for (int k = 0; k < 4; k++) { int y = (k * 16 + 48 - f * 48 / a.Length) % 48; p[(y + 2) * 64 + 12 + k * 13 + (y / 6 % 2)] = y > 24 ? 0xFFB03A : 0x8A3A14; }
                        for (int k = -1; k <= 1; k += 2) for (int x = -17; x <= 17; x++) for (int w = 0; w < 5; w++) { int y = 52 + w + (int)Math.Round(x * k * 0.18); p[y * 64 + 32 + x] = w == 0 ? 0xA66B35 : w == 4 ? 0x4A2A12 : 0x7A4A22; }
                        a[f] = new Frame(p, new Back(BackKind.Round, 0x3A1808, 0x070510));
                    }
                    return a;
            }
        }
    }
}
