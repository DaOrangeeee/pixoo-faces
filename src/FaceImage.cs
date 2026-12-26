using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

namespace PixooFaces
{
    /// <summary>A picture ready for the Pixoo: one or more 64x64 RGB frames.</summary>
    public sealed class FaceImage
    {
        public const int Size = 64;
        public const int FrameBytes = Size * Size * 3;
        public const int MaxFrames = 40;
        const long MaxFileBytes = 40L * 1024 * 1024;

        public byte[][] Frames;
        public int SpeedMs = 1000;
        public int SourceFrames = 1;
        public bool AsIs;           // sent without the screen color correction

        public bool SameAs(FaceImage o)
        {
            if (o == null || o.Frames.Length != Frames.Length || o.SpeedMs != SpeedMs) return false;
            for (int f = 0; f < Frames.Length; f++)
                for (int i = 0; i < FrameBytes; i++)
                    if (Frames[f][i] != o.Frames[f][i]) return false;
            return true;
        }

        /// <summary>Reads a file that another program may be writing. IOException means "try again soon".</summary>
        public static byte[] ReadShared(string path)
        {
            using (var s = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete))
            {
                if (s.Length > MaxFileBytes) throw new InvalidDataException("The picture file is too big (over 40 MB).");
                var b = new byte[s.Length];
                int at = 0, n;
                while (at < b.Length && (n = s.Read(b, at, b.Length - at)) > 0) at += n;
                return b;
            }
        }

        public static FaceImage Load(string path) { return Decode(ReadShared(path)); }

        /// <summary>Throws InvalidDataException when the bytes are not a usable picture.</summary>
        public static FaceImage Decode(byte[] bytes)
        {
            try
            {
                using (var ms = new MemoryStream(bytes))
                using (var img = Image.FromStream(ms))
                {
                    if ((long)img.Width * img.Height > 64L * 1000 * 1000) throw new InvalidDataException("The picture is too large.");
                    Straighten(img);
                    int count = 1;
                    bool gif = img.RawFormat.Guid == ImageFormat.Gif.Guid;
                    if (gif) count = Math.Max(1, img.GetFrameCount(FrameDimension.Time));

                    var r = new FaceImage();
                    r.SourceFrames = count;
                    int keep = Math.Min(count, MaxFrames);
                    r.Frames = new byte[keep][];
                    for (int i = 0; i < keep; i++)
                    {
                        if (count > 1) img.SelectActiveFrame(FrameDimension.Time, (int)((long)i * count / keep));
                        r.Frames[i] = Shrink(img);
                    }
                    if (count > 1) r.SpeedMs = Math.Max(20, (int)Math.Round(TotalMs(img, count) / (double)keep));
                    return r;
                }
            }
            catch (InvalidDataException) { throw; }
            catch (Exception)   // GDI+ reports bad files with several exception types, even OutOfMemory
            {
                throw new InvalidDataException("The picture could not be read. It may be damaged or not really a picture.");
            }
        }

        static long TotalMs(Image img, int count)
        {
            long total = 0;
            byte[] d = null;
            try { d = img.GetPropertyItem(0x5100).Value; } catch (ArgumentException) { }
            for (int i = 0; i < count; i++)
            {
                int ms = 0;
                if (d != null && d.Length >= (i + 1) * 4) ms = BitConverter.ToInt32(d, i * 4) * 10;
                total += ms <= 10 ? 100 : ms;      // same rule as web browsers
            }
            return total;
        }

        static void Straighten(Image img)
        {
            // phone photos carry their rotation as a note inside the file
            if (Array.IndexOf(img.PropertyIdList, 0x0112) < 0) return;
            int o = img.GetPropertyItem(0x0112).Value[0];
            if (o == 3) img.RotateFlip(RotateFlipType.Rotate180FlipNone);
            else if (o == 6) img.RotateFlip(RotateFlipType.Rotate90FlipNone);
            else if (o == 8) img.RotateFlip(RotateFlipType.Rotate270FlipNone);
        }

        static byte[] Shrink(Image img)
        {
            int w = img.Width, h = img.Height;
            if (w == h && w % Size == 0) return BoxAverage(img, w / Size);      // keeps pixel art exact
            using (var bmp = new Bitmap(Size, Size, PixelFormat.Format32bppArgb))
            {
                using (var g = Graphics.FromImage(bmp))
                using (var wrap = new ImageAttributes())
                {
                    g.Clear(Color.Black);
                    double k = Math.Min(Size / (double)w, Size / (double)h);
                    if (k >= 1)
                    {
                        k = Math.Floor(k);
                        g.InterpolationMode = InterpolationMode.NearestNeighbor;
                    }
                    else g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.PixelOffsetMode = PixelOffsetMode.Half;
                    wrap.SetWrapMode(WrapMode.TileFlipXY);
                    int dw = Math.Max(1, (int)Math.Round(w * k)), dh = Math.Max(1, (int)Math.Round(h * k));
                    g.DrawImage(img, new Rectangle((Size - dw) / 2, (Size - dh) / 2, dw, dh), 0, 0, w, h, GraphicsUnit.Pixel, wrap);
                }
                return BoxAverage(bmp, 1);
            }
        }

        static byte[] BoxAverage(Image img, int k)
        {
            int n = Size * k;
            using (var bmp = new Bitmap(n, n, PixelFormat.Format32bppArgb))
            {
                using (var g = Graphics.FromImage(bmp))
                {
                    g.Clear(Color.Black);
                    g.InterpolationMode = InterpolationMode.NearestNeighbor;
                    g.PixelOffsetMode = PixelOffsetMode.Half;
                    g.DrawImage(img, new Rectangle(0, 0, n, n), 0, 0, n, n, GraphicsUnit.Pixel);
                }
                var data = bmp.LockBits(new Rectangle(0, 0, n, n), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                var row = new byte[n * 4];
                var sum = new int[Size * 3];
                var o = new byte[FrameBytes];
                try
                {
                    for (int y = 0; y < Size; y++)
                    {
                        Array.Clear(sum, 0, sum.Length);
                        for (int j = 0; j < k; j++)
                        {
                            Marshal.Copy(IntPtr.Add(data.Scan0, (y * k + j) * data.Stride), row, 0, row.Length);
                            for (int x = 0; x < n; x++)
                            {
                                int t = x / k * 3;
                                sum[t] += row[x * 4 + 2]; sum[t + 1] += row[x * 4 + 1]; sum[t + 2] += row[x * 4];
                            }
                        }
                        for (int i = 0; i < sum.Length; i++) o[y * Size * 3 + i] = (byte)(sum[i] / (k * k));
                    }
                }
                finally { bmp.UnlockBits(data); }
                return o;
            }
        }

        public void SavePng(string path)
        {
            using (var bmp = new Bitmap(Size, Size, PixelFormat.Format24bppRgb))
            {
                for (int i = 0; i < Size * Size; i++)
                    bmp.SetPixel(i % Size, i / Size, Color.FromArgb(Frames[0][i * 3], Frames[0][i * 3 + 1], Frames[0][i * 3 + 2]));
                bmp.Save(path, ImageFormat.Png);
            }
        }
    }
}
