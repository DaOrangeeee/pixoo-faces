using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace PixooFaces.Maker
{
    /// <summary>Writes looping GIFs. Each frame has its own colors, so up to 256 per frame stay exactly as drawn.</summary>
    public static class Gif
    {
        public static byte[] Write(IList<int[]> frames, int speedMs)
        {
            var o = new List<byte>(); Action<string> text = delegate(string s) { foreach (char c in s) o.Add((byte)c); }; Action<int> two = delegate(int v) { o.Add((byte)v); o.Add((byte)(v >> 8)); };
            text("GIF89a"); two(64); two(64); o.Add(0x70); o.Add(0); o.Add(0);        // no shared colors
            o.Add(0x21); o.Add(0xFF); o.Add(11); text("NETSCAPE2.0"); o.Add(3); o.Add(1); two(0); o.Add(0);       // loop forever
            foreach (var f in frames)
            {
                byte[] index; var colors = Shades.Reduce(f, 256, out index);
                int bits = 1; while (1 << bits < colors.Length) bits++;
                o.Add(0x21); o.Add(0xF9); o.Add(4); o.Add(4); two(Math.Max(2, (speedMs + 5) / 10)); o.Add(0); o.Add(0);
                o.Add(0x2C); two(0); two(0); two(64); two(64); o.Add((byte)(0x80 | (bits - 1)));
                for (int i = 0; i < 1 << bits; i++) { int c = i < colors.Length ? colors[i] : 0; o.Add((byte)(c >> 16)); o.Add((byte)(c >> 8)); o.Add((byte)c); }
                Lzw(index, Math.Max(2, bits), o);
            }
            o.Add(0x3B); return o.ToArray();
        }

        static void Lzw(byte[] data, int bits, List<byte> o)
        {
            o.Add((byte)bits); var block = new List<byte>(255); int hold = 0, held = 0, size = bits + 1, clear = 1 << bits, next = clear + 2;
            Action<int> put = delegate(int code)
            {
                hold |= code << held; held += size;
                while (held >= 8) { block.Add((byte)hold); hold >>= 8; held -= 8; if (block.Count == 255) { o.Add(255); o.AddRange(block); block.Clear(); } }
            };
            var seen = new Dictionary<int, int>(); put(clear); int now = data[0];
            for (int i = 1; i < data.Length; i++)
            {
                int key = now << 8 | data[i], known;
                if (seen.TryGetValue(key, out known)) { now = known; continue; }
                put(now); now = data[i];
                if (next < 4096) { seen[key] = next; if (next == 1 << size) size++; next++; }
                else { put(clear); seen.Clear(); size = bits + 1; next = clear + 2; }
            }
            put(now); if (next < 4096 && next == 1 << size) size++;       // the reader learned one more code from that
            put(clear + 1); if (held > 0) block.Add((byte)hold);
            if (block.Count > 0) { o.Add((byte)block.Count); o.AddRange(block); }
            o.Add(0);
        }
    }

    public static class Shades
    {
        sealed class Box { public List<int> At = new List<int>(); public double Spread; public int Axis; }

        /// <summary>The colors of a picture and the number of each pixel's color. With more than "most" colors, close ones are joined (median cut, then evened out).</summary>
        public static int[] Reduce(int[] px, int most, out byte[] index)
        {
            var count = new Dictionary<int, int>(); foreach (int c in px) { int n; count.TryGetValue(c, out n); count[c] = n + 1; }
            var all = count.Keys.ToArray(); Array.Sort(all); int[] colors = all; int[] use = new int[all.Length];
            if (all.Length > most)
            {
                var first = new Box(); for (int i = 0; i < all.Length; i++) first.At.Add(i); var boxes = new List<Box> { first }; Measure(first, all, count);
                while (boxes.Count < most)
                {
                    var b = boxes.OrderByDescending(q => q.Spread).First(); if (b.At.Count < 2) break;
                    int axis = b.Axis; b.At.Sort(delegate(int i, int j) { int d = Part(all[i], axis) - Part(all[j], axis); return d != 0 ? d : i - j; });
                    long half = b.At.Sum(i => (long)count[all[i]]) / 2, sum = 0; int cut = 0; while (cut < b.At.Count - 1 && sum < half) sum += count[all[b.At[cut++]]];
                    cut = Math.Max(1, cut);
                    var c2 = new Box { At = b.At.GetRange(cut, b.At.Count - cut) }; b.At.RemoveRange(cut, b.At.Count - cut);
                    Measure(b, all, count); Measure(c2, all, count); boxes.Add(c2);
                }
                colors = boxes.Select(b => Mean(b.At, all, count)).ToArray();
                for (int pass = 0; ; pass++)
                {
                    for (int i = 0; i < all.Length; i++) use[i] = Nearest(all[i], colors);
                    if (pass == 3) break;
                    var groups = new List<int>[colors.Length]; for (int i = 0; i < all.Length; i++) (groups[use[i]] ?? (groups[use[i]] = new List<int>())).Add(i);
                    for (int k = 0; k < colors.Length; k++) if (groups[k] != null) colors[k] = Mean(groups[k], all, count);
                }
            }
            else for (int i = 0; i < use.Length; i++) use[i] = i;
            var find = new Dictionary<int, int>(); for (int i = 0; i < all.Length; i++) find[all[i]] = use[i];
            index = new byte[px.Length]; for (int i = 0; i < px.Length; i++) index[i] = (byte)find[px[i]];
            return colors;
        }
        static int Part(int c, int axis) { return c >> (16 - axis * 8) & 255; }
        static void Measure(Box b, int[] all, Dictionary<int, int> count)
        {
            b.Spread = -1;
            for (int a = 0; a < 3; a++)
            {
                double n = 0, s = 0, q = 0; foreach (int i in b.At) { double w = count[all[i]], v = Part(all[i], a); n += w; s += w * v; q += w * v * v; }
                double spread = (q - s * s / n) * (a == 1 ? 1.4 : a == 2 ? 0.7 : 1);       // eyes see green best and blue least
                if (spread > b.Spread) { b.Spread = spread; b.Axis = a; }
            }
        }
        static int Mean(List<int> at, int[] all, Dictionary<int, int> count)
        {
            double n = 0, r = 0, g = 0, b = 0; foreach (int i in at) { int c = all[i], w = count[c]; n += w; r += w * Px.R(c); g += w * Px.G(c); b += w * Px.B(c); }
            return Px.Rgb((int)Math.Round(r / n), (int)Math.Round(g / n), (int)Math.Round(b / n));
        }
        static int Nearest(int c, int[] colors)
        {
            int best = 0, d = int.MaxValue; for (int i = 0; i < colors.Length; i++) { int q = colors[i], r = Px.R(q) - Px.R(c), g = Px.G(q) - Px.G(c), b = Px.B(q) - Px.B(c), e = 3 * r * r + 4 * g * g + 2 * b * b; if (e < d) { d = e; best = i; } }
            return best;
        }
    }
}
