using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;

namespace PixooFaces.Maker
{
    /// <summary>A picture that was read from a file, as frames.</summary>
    public sealed class Opened { public Frame[] Frames; public int SpeedMs, SourceFrames, Width, Height; public bool Exact { get { return Width == 64 && Height == 64 && SourceFrames <= Document.MaxFrames; } } }

    /// <summary>Reading, saving and naming faces.</summary>
    public static class Files
    {
        // ---- to the Pixoo and to disk ----
        public static FaceImage Image(IEnumerable<Frame> frames, int speedMs)
        {
            var f = frames.Select(x => Bytes(x.Flat())).ToArray();
            var r = new FaceImage { Frames = f, SourceFrames = f.Length }; if (f.Length > 1) r.SpeedMs = speedMs; return r;
        }
        static byte[] Bytes(int[] p) { var b = new byte[FaceImage.FrameBytes]; for (int i = 0; i < p.Length; i++) { b[i * 3] = (byte)(p[i] >> 16); b[i * 3 + 1] = (byte)(p[i] >> 8); b[i * 3 + 2] = (byte)p[i]; } return b; }
        public static byte[] Encode(IList<Frame> frames, int speedMs)
        {
            if (frames.Count > 1) return Gif.Write(frames.Select(f => f.Flat()).ToList(), speedMs);
            string t = Path.GetTempFileName();
            try { Image(frames, speedMs).SavePng(t); return File.ReadAllBytes(t); } finally { File.Delete(t); }
        }
        public static string Extension(int frames) { return frames > 1 ? ".gif" : ".png"; }

        /// <summary>Writes beside the old file first, so a full disk or a crash never leaves half a face.</summary>
        public static void Save(string path, IList<Frame> frames, int speedMs)
        {
            var bytes = Encode(frames, speedMs); string part = path + "." + Guid.NewGuid().ToString("N").Substring(0, 6) + ".saving";
            try
            {
                File.WriteAllBytes(part, bytes);
                if (File.Exists(path)) File.Replace(part, path, null); else File.Move(part, path);
            }
            finally { try { File.Delete(part); } catch (IOException) { } catch (UnauthorizedAccessException) { } }
        }

        // ---- names ----
        static readonly string[] Reserved = { "CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9", "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9" };
        /// <summary>The name without anything Windows does not allow in a file name. Empty if nothing is left.</summary>
        public static string SafeName(string name)
        {
            var bad = Path.GetInvalidFileNameChars(); var b = new System.Text.StringBuilder(); char last = ' ';
            for (int i = 0; i < (name ?? "").Length; i++)
            {
                char c = name[i]; bool pair = char.IsHighSurrogate(c) && i + 1 < name.Length && char.IsLowSurrogate(name[i + 1]);
                if (pair) { b.Append(c).Append(name[++i]); last = 'x'; continue; }
                if (Array.IndexOf(bad, c) >= 0 || char.IsControl(c) || char.IsSurrogate(c) || char.GetUnicodeCategory(c) == System.Globalization.UnicodeCategory.Format || char.IsWhiteSpace(c)) c = ' ';
                if (c == ' ' && last == ' ') continue;
                b.Append(c); last = c;
            }
            string s = b.ToString(); if (s.Length > 60) s = s.Substring(0, char.IsHighSurrogate(s[59]) ? 59 : 60);
            s = s.Trim(' ', '.');
            string stem = s.Split('.')[0].Trim(); if (Array.IndexOf(Reserved, stem.ToUpperInvariant()) >= 0) s = "My " + s;
            return s;
        }
        /// <summary>The name, or the name with a number if a face in the folder has it already.</summary>
        public static string FreeName(string folder, string name)
        {
            for (int i = 1; ; i++) { string n = i == 1 ? name : name + " " + i; if (!new[] { ".png", ".gif", ".jpg", ".jpeg", ".bmp", "" }.Any(e => File.Exists(Path.Combine(folder, n + e)) || Directory.Exists(Path.Combine(folder, n + e)))) return n; }
        }

        // ---- reading ----
        /// <summary>Any picture as frames. Fit shows all of it with black around it, crop fills the square. Throws InvalidDataException or IOException with a message for people.</summary>
        public static Opened Open(string path, bool crop)
        {
            var bytes = FaceImage.ReadShared(path); var img = FaceImage.Decode(bytes); var r = new Opened { SourceFrames = img.SourceFrames, SpeedMs = img.Frames.Length > 1 ? Document.CleanSpeed(img.SpeedMs) : 200 };
            List<byte[]> frames = img.Frames.ToList();
            using (var ms = new MemoryStream(bytes)) using (var i = System.Drawing.Image.FromStream(ms))
            {
                int turn = Array.IndexOf(i.PropertyIdList, 0x0112) < 0 ? 1 : i.GetPropertyItem(0x0112).Value[0];
                if (turn == 3) i.RotateFlip(RotateFlipType.Rotate180FlipNone); else if (turn == 6) i.RotateFlip(RotateFlipType.Rotate90FlipNone); else if (turn == 8) i.RotateFlip(RotateFlipType.Rotate270FlipNone);
                r.Width = i.Width; r.Height = i.Height;
                if (crop && i.Width != i.Height)
                {
                    frames.Clear(); int keep = img.Frames.Length;
                    for (int k = 0; k < keep; k++) { if (img.SourceFrames > 1) i.SelectActiveFrame(FrameDimension.Time, (int)((long)k * img.SourceFrames / keep)); frames.Add(Crop(i)); }
                }
            }
            r.Frames = frames.Select(FromBytes).ToArray(); return r;
        }

        // black counts as "nothing drawn", so a background can be put behind an opened face
        static Frame FromBytes(byte[] b) { var p = new int[Px.Count]; for (int i = 0; i < p.Length; i++) { int c = b[i * 3] << 16 | b[i * 3 + 1] << 8 | b[i * 3 + 2]; p[i] = c == 0 ? Px.Clear : c; } return new Frame(p, Back.Black); }

        static byte[] Crop(System.Drawing.Image img)
        {
            int n = Math.Min(img.Width, img.Height);
            using (var b = new Bitmap(64, 64, PixelFormat.Format32bppArgb))
            {
                using (var g = Graphics.FromImage(b)) using (var wrap = new ImageAttributes())
                {
                    g.Clear(System.Drawing.Color.Black); g.PixelOffsetMode = PixelOffsetMode.Half; g.InterpolationMode = n <= 64 ? InterpolationMode.NearestNeighbor : InterpolationMode.HighQualityBicubic; wrap.SetWrapMode(WrapMode.TileFlipXY);
                    g.DrawImage(img, new Rectangle(0, 0, 64, 64), (img.Width - n) / 2, (img.Height - n) / 2, n, n, GraphicsUnit.Pixel, wrap);
                }
                var d = b.LockBits(new Rectangle(0, 0, 64, 64), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb); var row = new byte[256 * 64]; Marshal.Copy(d.Scan0, row, 0, row.Length); b.UnlockBits(d);
                var o = new byte[FaceImage.FrameBytes]; for (int i = 0; i < 4096; i++) { o[i * 3] = row[i * 4 + 2]; o[i * 3 + 1] = row[i * 4 + 1]; o[i * 3 + 2] = row[i * 4]; }
                return o;
            }
        }
    }
}
