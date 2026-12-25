using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using PixooFaces.Maker;

namespace PixooFaces
{
    /// <summary>A small pixel picture, drawn with whole screen pixels so it stays crisp. Used for icons, stamps and thumbnails.</summary>
    sealed class PixelArt : FrameworkElement
    {
        Sprite art; WriteableBitmap bmp; int[] shown;
        public PixelArt(Sprite s, double size) { Width = Height = size; IsHitTestVisible = false; Set(s); }
        public PixelArt(double size) { Width = Height = size; IsHitTestVisible = false; }
        public void Set(Sprite s) { art = s; bmp = null; shown = null; InvalidateVisual(); }
        /// <summary>A full 64x64 picture.</summary>
        public void Set(int[] flat)
        {
            if (ReferenceEquals(flat, shown)) return; shown = flat;
            if (bmp == null || bmp.PixelWidth != 64) { art = null; bmp = new WriteableBitmap(64, 64, 96, 96, PixelFormats.Bgr32, null); InvalidateVisual(); }
            bmp.WritePixels(new Int32Rect(0, 0, 64, 64), flat, 256, 0);
        }
        protected override void OnRender(DrawingContext dc)
        {
            if (bmp == null && art != null)
            {
                var px = new int[art.Px.Length]; for (int i = 0; i < px.Length; i++) px[i] = art.Px[i] < 0 ? 0 : unchecked((int)0xFF000000) | art.Px[i];
                bmp = new WriteableBitmap(art.W, art.H, 96, 96, PixelFormats.Bgra32, null); bmp.WritePixels(new Int32Rect(0, 0, art.W, art.H), px, art.W * 4, 0);
            }
            if (bmp == null) return;
            double dpi = VisualTreeHelper.GetDpi(this).DpiScaleX, n = Math.Min(ActualWidth, ActualHeight) * dpi, k = Math.Floor(n / Math.Max(bmp.PixelWidth, bmp.PixelHeight) + 0.01);
            RenderOptions.SetBitmapScalingMode(this, k >= 1 ? BitmapScalingMode.NearestNeighbor : BitmapScalingMode.HighQuality); if (k < 1) k = n / Math.Max(bmp.PixelWidth, bmp.PixelHeight);
            double w = bmp.PixelWidth * k / dpi, h = bmp.PixelHeight * k / dpi;
            dc.DrawImage(bmp, new Rect(Math.Round((ActualWidth - w) / 2 * dpi) / dpi, Math.Round((ActualHeight - h) / 2 * dpi) / dpi, w, h));
        }
    }

    /// <summary>The icons, drawn as pixel art like everything else here. # is light, a is amber, o is gray.</summary>
    static class Icons
    {
        static readonly Dictionary<string, string> Art = new Dictionary<string, string>
        {
            { "Pencil", "..........#. .........### ........###a .......###a. ......###a.. .....###a... ....###a.... ...###a..... ..o##a...... ..ooa....... .#oo........ .#.........." },
            { "Eraser", "............ ......####.. .....######. ....#######. ...########. ..a#######.. .aaa#####... .aaaa###.... .aaaaa#..... ..aaaa...... ...aa....... ooooooooooo." },
            { "Fill", "....#....... ...###...... ..##.##..... .##...##.... ##.....##... #aaaaaaa##.a ##aaaaaaa#.a .##aaaaa#..a ..##aaa#..aa ...##a#...aa ....##....aa ............" },
            { "Line", "..........aa ..........aa .........#.. ........#... .......#.... ......#..... .....#...... ....#....... ...#........ ..#......... aa.......... aa.........." },
            { "Rectangle", "............ .##########. .#........#. .#........#. .#........#. .#........#. .#........#. .#........#. .#........#. .#........#. .########aa. .........aa." },
            { "Ellipse", "....####.... ..##....##.. .#........#. .#........#. #..........# #..........# #..........# #..........# .#........#. .#........#. ..##....##.. ....####...." },
            { "Pick", "........##.. .......####. ......#####. ....o#####.. .....ooo#... ....##oo.... ...##.#o.... ..aa.#...... .aaa#....... .aa#........ .a#......... a..........." },
            { "Text", ".##########. .##########. .#...##...#. .....##..... .....##..... .....##..... .....##..... .....##..... .....##..... .....##..... ....####.... ............" },
            { "Stamp", ".....aa..... .....aa..... ....a##a.... aaaa####aaaa .aa######aa. ..a######a.. ...a####a... ..a######a.. ..a##aa##a.. .aaaa..aaaa. .aa......aa. ............" },
            { "Select", "##.##.##.##. #..........# ............ #..........# #....a.....# .....aa..... #....aaa...# #....aaaa..# .....aaaaa.. #....aa....# #......a...# .##.##..a##." },
            { "Undo", "............ ...#........ ..##........ .########... #########... .########.#. ..##.....##. ...#.....##. .........##. ........##.. .....####... ............" },
            { "Redo", "............ ........#... ........##.. ...########. ...######### .#.########. .##.....##.. .##.....#... .##......... ..##........ ...####..... ............" },
            { "Play", "..##........ ..####...... ..######.... ..########.. ..#########. ..########## ..########## ..#########. ..########.. ..######.... ..####...... ..##........" },
            { "Pause", "............ ..###..###.. ..###..###.. ..###..###.. ..###..###.. ..###..###.. ..###..###.. ..###..###.. ..###..###.. ..###..###.. ..###..###.. ............" },
            { "Copy", "#######..... #.....#..... #.....#..... #..#######.. #..#.....#.. #..#..a..#.. #..#..a..#.. ####aaaaa#.. ...#..a..#.. ...#..a..#.. ...#.....#.. ...#######.." },
            { "Trash", "....####.... .##########. ............ ..########.. ..#.#..#.#.. ..#.#..#.#.. ..#.#..#.#.. ..#.#..#.#.. ..#.#..#.#.. ..#.#..#.#.. ..########.. ............" },
            { "Left", "............ .....#...... ....##...... ...###...... ..#########. .##########. .##########. ..#########. ...###...... ....##...... .....#...... ............" },
            { "Up", "............ .....##..... ....####.... ...######... ..########.. .##########. ....####.... ....####.... ....####.... ....####.... ....####.... ............" },
            { "FlipX", ".....a...... .....a...... ...#.a.o.... ..##.a.oo... .###.a.ooo.. ####.a.oooo. ####.a.oooo. .###.a.ooo.. ..##.a.oo... ...#.a.o.... .....a...... .....a......" },
            { "Turn", "............ ....####.... ...######... ..##....##.. ..##.....##. ######...##. .####....##. ..##.....##. ........##.. ......ooo... .....oo..... ............" },
            { "MirrorX", ".....aa..... .....aa..... .##..aa..##. .##..aa..##. .....aa..... .....aa..... .#...aa...#. .#...aa...#. ..#..aa..#.. ...#.aa.#... .....aa..... .....aa....." },
            { "Grid", "#..#..#..#.. ############ #..#..#..#.. #..#..#..#.. ############ #..#..#..#.. #..#..#..#.. ############ #..#..#..#.. #..#..#..#.. ############ #..#..#..#.." },
            { "Fit", "####....#### #..........# #..........# #..........# ....aaaa.... ....aaaa.... ....aaaa.... ....aaaa.... #..........# #..........# #..........# ####....####" },
            { "ZoomIn", "...####..... ..#....#.... .#..aa..#... #...aa...#.. #.aaaaaa.#.. #.aaaaaa.#.. #...aa...#.. .#..aa..#... ..#....##... ...####.##.. .........##. ..........##" },
            { "ZoomOut", "...####..... ..#....#.... .#......#... #........#.. #.aaaaaa.#.. #.aaaaaa.#.. #........#.. .#......#... ..#....##... ...####.##.. .........##. ..........##" },
            { "Blank", "############ #..........# #..........# #....aa....# #....aa....# #..aaaaaa..# #..aaaaaa..# #....aa....# #....aa....# #..........# #..........# ############" },
            { "Picture", "############ #..........# #.aa.......# #.aa....#..# #......###.# #..#..#####. #.###.#####. #.########## ############ ############ ############ ............" }
        };
        public static Sprite Get(string name)
        {
            bool turn = name == "Right" || name == "Down" || name == "FlipY" || name == "MirrorY" || name == "TurnR";
            string from = name == "Right" ? "Left" : name == "Down" ? "Up" : name == "FlipY" ? "FlipX" : name == "MirrorY" ? "MirrorX" : name == "TurnR" || name == "TurnL" ? "Turn" : name;
            var rows = Art[from].Split(' '); var s = new Sprite(12, 12);
            for (int y = 0; y < 12; y++) for (int x = 0; x < 12; x++) { char c = rows[y][x]; s.Px[y * 12 + x] = c == '#' ? 0xF4F2EC : c == 'a' ? 0xFFC03A : c == 'o' ? 0x8E93A1 : Px.Clear; }
            if (!turn) return s;
            if (name == "Right" || name == "TurnR") return s.FlippedX(); if (name == "Down") return s.FlippedY();
            var t = new Sprite(12, 12); for (int i = 0; i < 144; i++) t.Px[i % 12 * 12 + i / 12] = s.Px[i]; return t;       // on its side
        }
    }
}
