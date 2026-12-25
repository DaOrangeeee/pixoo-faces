using System;
using System.Collections.Generic;

namespace PixooFaces.Maker
{
    /// <summary>The drawing itself. Everything works on a 64x64 array and leaves out what falls outside it.</summary>
    public static class Draw
    {
        const int N = Px.N;

        public static void Plot(int[] p, int x, int y, int c, bool mx, bool my)
        {
            if (x < 0 || y < 0 || x >= N || y >= N) return;
            p[y * N + x] = c;
            if (mx) p[y * N + N - 1 - x] = c;
            if (my) p[(N - 1 - y) * N + x] = c;
            if (mx && my) p[(N - 1 - y) * N + N - 1 - x] = c;
        }

        /// <summary>A square dot. x, y is its middle, or just above and left of the middle for even sizes.</summary>
        public static void Dot(int[] p, int x, int y, int size, int c, bool mx, bool my)
        {
            int o = (size - 1) / 2;
            for (int j = 0; j < size; j++) for (int i = 0; i < size; i++) Plot(p, x - o + i, y - o + j, c, mx, my);
        }

        public static void Line(int[] p, int x0, int y0, int x1, int y1, int size, int c, bool mx, bool my)
        {
            int dx = Math.Abs(x1 - x0), dy = -Math.Abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1, e = dx + dy;
            while (true)
            {
                Dot(p, x0, y0, size, c, mx, my);
                if (x0 == x1 && y0 == y1) return;
                int e2 = 2 * e;
                if (e2 >= dy) { e += dy; x0 += sx; }
                if (e2 <= dx) { e += dx; y0 += sy; }
            }
        }

        /// <summary>A rectangle or ellipse between two corners. The outline grows inwards.</summary>
        public static void Shape(int[] p, int x0, int y0, int x1, int y1, bool ellipse, bool filled, int size, int c, bool mx, bool my)
        {
            int l = Math.Min(x0, x1), t = Math.Min(y0, y1), w = Math.Abs(x1 - x0) + 1, h = Math.Abs(y1 - y0) + 1;
            var on = new bool[(w + 2) * (h + 2)]; int s = w + 2;     // a border of nothing around it saves edge checks
            for (int y = 0; y < h; y++) for (int x = 0; x < w; x++)
            {
                double dx = (x + 0.5 - w / 2.0) / (w / 2.0), dy = (y + 0.5 - h / 2.0) / (h / 2.0);
                on[(y + 1) * s + x + 1] = !ellipse || dx * dx + dy * dy <= 1;
            }
            var inner = (bool[])on.Clone();
            for (int k = 0; k < size && !filled; k++)
            {
                var was = (bool[])inner.Clone();
                for (int y = 1; y <= h; y++) for (int x = 1; x <= w; x++) { int i = y * s + x; inner[i] = was[i] && was[i - 1] && was[i + 1] && was[i - s] && was[i + s]; }
            }
            for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { int i = (y + 1) * s + x + 1; if (on[i] && (filled || !inner[i])) Plot(p, l + x, t + y, c, mx, my); }
        }

        /// <summary>Fills the area of one color around a point. See-through areas count as a color.</summary>
        public static void Fill(int[] p, int x, int y, int c)
        {
            if (x < 0 || y < 0 || x >= N || y >= N) return;
            int from = p[y * N + x]; if (from == c) return;
            var todo = new Stack<int>(); todo.Push(y * N + x); p[y * N + x] = c;
            while (todo.Count > 0)
            {
                int i = todo.Pop(), cx = i % N;
                if (cx > 0 && p[i - 1] == from) { p[i - 1] = c; todo.Push(i - 1); }
                if (cx < N - 1 && p[i + 1] == from) { p[i + 1] = c; todo.Push(i + 1); }
                if (i >= N && p[i - N] == from) { p[i - N] = c; todo.Push(i - N); }
                if (i < Px.Count - N && p[i + N] == from) { p[i + N] = c; todo.Push(i + N); }
            }
        }

        /// <summary>Every pixel that looks like one color becomes another, the background included.</summary>
        public static Frame Replace(Frame f, int from, int to)
        {
            var back = f.Back;
            if (back.Kind == BackKind.Plain && back.A == from) back = new Back(BackKind.Plain, to, to);
            var p = Px.Copy(f.Pixels); var flat = f.Flat();
            for (int i = 0; i < Px.Count; i++) if (flat[i] == from && (p[i] >= 0 || ReferenceEquals(back, f.Back))) p[i] = to;
            return new Frame(p, back);
        }

        public static int[] FlipX(int[] p) { var o = new int[Px.Count]; for (int i = 0; i < Px.Count; i++) o[i / N * N + N - 1 - i % N] = p[i]; return o; }
        public static int[] FlipY(int[] p) { var o = new int[Px.Count]; for (int i = 0; i < Px.Count; i++) o[(N - 1 - i / N) * N + i % N] = p[i]; return o; }
        public static int[] Turn(int[] p, bool right) { var o = new int[Px.Count]; for (int i = 0; i < Px.Count; i++) { int x = i % N, y = i / N; if (right) o[x * N + N - 1 - y] = p[i]; else o[(N - 1 - x) * N + y] = p[i]; } return o; }
        /// <summary>Moves everything; what leaves on one side comes back on the other.</summary>
        public static int[] Shift(int[] p, int dx, int dy) { var o = new int[Px.Count]; for (int i = 0; i < Px.Count; i++) o[((i / N + dy) % N + N) % N * N + ((i % N + dx) % N + N) % N] = p[i]; return o; }

        /// <summary>For Shift: straight or 45 degree lines, squares and circles.</summary>
        public static void Straighten(bool line, int x0, int y0, ref int x1, ref int y1)
        {
            int dx = x1 - x0, dy = y1 - y0, ax = Math.Abs(dx), ay = Math.Abs(dy);
            if (line && ax > 2 * ay) { y1 = y0; return; }
            if (line && ay > 2 * ax) { x1 = x0; return; }
            int n = Math.Max(ax, ay);
            x1 = x0 + (dx < 0 ? -n : n); y1 = y0 + (dy < 0 ? -n : n);
        }
    }
}
