using System;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PixooFaces
{
    /// <summary>A large picture of a face as it glows on the Pixoo, for chats and posts.</summary>
    public static class SharePicture
    {
        const int Size = 1280, Panel = 1126;      // the panel fits LEDs of exactly 16 pixels

        public static BitmapSource Draw(byte[] rgb)
        {
            var light = new AmbientLight(); light.Paint(rgb, false);
            var led = new LedView { Width = Panel, Height = Panel, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
            var glow = new Image { Source = light.Bitmap, Stretch = Stretch.Fill, Width = Size * 1.5, Height = Size * 1.5, Margin = new Thickness(-Size * 0.25), Opacity = 1 };
            RenderOptions.SetBitmapScalingMode(glow, BitmapScalingMode.HighQuality);
            var all = new Grid { Width = Size, Height = Size, Background = new SolidColorBrush(Color.FromRgb(16, 17, 21)), ClipToBounds = true };
            all.Children.Add(glow); all.Children.Add(led);
            all.Measure(new Size(Size, Size)); all.Arrange(new Rect(0, 0, Size, Size)); led.SetFrame(rgb); all.UpdateLayout();
            var shot = new RenderTargetBitmap(Size, Size, 96, 96, PixelFormats.Pbgra32); shot.Render(all);
            var flat = new FormatConvertedBitmap(shot, PixelFormats.Bgr24, null, 0); flat.Freeze();
            return flat;
        }

        /// <summary>Saves it in Pictures\Pixoo Faces and returns the path.</summary>
        public static string Save(BitmapSource picture, string name, string folder)
        {
            folder = folder ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyPictures), "Pixoo Faces");
            Directory.CreateDirectory(folder);
            string safe = new string(name.Select(ch => Path.GetInvalidFileNameChars().Contains(ch) ? '-' : ch).ToArray()).Trim(' ', '.');
            string file = Path.Combine(folder, (safe == "" ? "Face" : safe) + " " + DateTime.Now.ToString("yyyy-MM-dd HH.mm.ss") + ".png");
            var e = new PngBitmapEncoder(); e.Frames.Add(BitmapFrame.Create(picture));
            using (var s = File.Create(file)) e.Save(s);
            return file;
        }
    }
}
