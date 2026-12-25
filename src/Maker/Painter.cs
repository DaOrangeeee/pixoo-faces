using System;

namespace PixooFaces.Maker
{
    public enum Tool { Pencil, Eraser, Fill, Line, Rectangle, Ellipse, Pick, Text, Stamp, Select }

    /// <summary>Turns presses and drags on the canvas into changes of the document. One drag is one undo step.</summary>
    public sealed class Painter
    {
        public readonly Document Doc;
        public int Color = 0xFFC03A, Size = 1;
        public bool MirrorX, MirrorY, Filled;
        public bool ReplaceColor, EveryFrame;               // for the fill tool
        public Sprite Stamp, Text;                          // ready to place, or null
        public Action<int> Picked;                          // the color picker found this
        Tool tool; int[] draft; int startX, startY, lastX, lastY; bool down, erase;

        // the selection; piece is what was lifted, under is the drawing without it
        int sx, sy, sw, sh; Sprite piece; int[] under; Frame dropped; int grabX, grabY; bool moving; Sprite clip; int clipX, clipY;

        public Painter(Document d) { Doc = d; }
        public Tool Tool { get { return tool; } set { if (tool != value) { Cancel(); tool = value; if (value != Tool.Select) Deselect(); } } }
        public bool Busy { get { return down; } }

        /// <summary>The drawing as it looks at this moment, half-finished drag included.</summary>
        public int[] Showing { get { return draft ?? Doc.Frame.Pixels; } }

        public Sprite Placing { get { return tool == Tool.Text ? Text : tool == Tool.Stamp ? Stamp : null; } }
        /// <summary>How it would look if the stamp or text were placed here.</summary>
        public int[] Ghost(int x, int y) { var p = Px.Copy(Doc.Frame.Pixels); Put(p, x, y); return p; }
        void Put(int[] p, int x, int y)
        {
            var s = Placing; if (s == null) return;
            x -= s.W / 2; y -= s.H / 2;
            if (tool == Tool.Stamp)        // mirrored words would not be readable
            {
                if (MirrorX) s.FlippedX().DrawOn(p, 64 - x - s.W, y);
                if (MirrorY) s.FlippedY().DrawOn(p, x, 64 - y - s.H);
                if (MirrorX && MirrorY) s.FlippedX().FlippedY().DrawOn(p, 64 - x - s.W, 64 - y - s.H);
            }
            s.DrawOn(p, x, y);
        }

        public void Press(int x, int y, bool eraseInstead, bool straight)
        {
            if (down) return;
            down = true; erase = tool == Tool.Eraser || eraseInstead && (tool == Tool.Pencil || tool == Tool.Line || tool == Tool.Rectangle || tool == Tool.Ellipse);
            startX = lastX = x; startY = lastY = y; draft = null; moving = false;
            if (tool == Tool.Pick) { Pick(x, y); return; }
            if (tool == Tool.Fill) { Pour(x, y); down = false; return; }
            if (tool == Tool.Select)
            {
                if (HasSelection && x >= sx && y >= sy && x < sx + sw && y < sy + sh) { moving = true; grabX = x - sx; grabY = y - sy; Lift(); }
                else { sx = x; sy = y; sw = sh = 0; piece = null; }
                return;
            }
            draft = Px.Copy(Doc.Frame.Pixels); Step(x, y, straight);
        }

        public void Drag(int x, int y, bool straight) { if (down && (x != lastX || y != lastY)) Step(x, y, straight); }

        void Step(int x, int y, bool straight)
        {
            int c = erase ? Px.Clear : Color, ex = x, ey = y;
            switch (tool)
            {
                case Tool.Pencil: case Tool.Eraser: Draw.Line(draft, lastX, lastY, x, y, Size, c, MirrorX, MirrorY); break;
                case Tool.Line: draft = Px.Copy(Doc.Frame.Pixels); if (straight) Draw.Straighten(true, startX, startY, ref ex, ref ey); Draw.Line(draft, startX, startY, ex, ey, Size, c, MirrorX, MirrorY); break;
                case Tool.Rectangle: case Tool.Ellipse:
                    draft = Px.Copy(Doc.Frame.Pixels); if (straight) Draw.Straighten(false, startX, startY, ref ex, ref ey);
                    Draw.Shape(draft, startX, startY, ex, ey, tool == Tool.Ellipse, Filled, Size, c, MirrorX, MirrorY); break;
                case Tool.Pick: Pick(x, y); break;
                case Tool.Text: case Tool.Stamp: draft = Ghost(x, y); break;
                case Tool.Select:
                    if (moving) { sx = x - grabX; sy = y - grabY; draft = Px.Copy(under); piece.DrawOn(draft, sx, sy); }
                    else { x = In(x); y = In(y); int ox = In(startX), oy = In(startY); sx = Math.Min(ox, x); sy = Math.Min(oy, y); sw = Math.Abs(x - ox) + 1; sh = Math.Abs(y - oy) + 1; }
                    break;
            }
            lastX = x; lastY = y;
        }
        static int In(int v) { return Math.Max(0, Math.Min(63, v)); }

        public void Release()
        {
            if (!down) return;
            down = false; var d = draft; draft = null;
            if (d == null) return;
            if (tool == Tool.Select) Drop("move", d, null);
            else Doc.SetPixels(tool == Tool.Eraser ? "eraser" : tool == Tool.Ellipse ? "ellipse" : tool.ToString().ToLowerInvariant(), d);
        }

        /// <summary>Gives up a half-finished drag.</summary>
        public void Cancel() { if (down && moving) { sx = startX - grabX; sy = startY - grabY; } down = false; draft = null; }

        void Pick(int x, int y) { if (x < 0 || y < 0 || x > 63 || y > 63) return; Color = Doc.Frame.Flat()[y * 64 + x]; if (Picked != null) Picked(Color); }

        void Pour(int x, int y)
        {
            if (x < 0 || y < 0 || x > 63 || y > 63) return;
            if (ReplaceColor) { int from = Doc.Frame.Flat()[y * 64 + x], to = Color; Doc.Map("replace color", EveryFrame, delegate(Frame f) { return Draw.Replace(f, from, to); }); return; }
            var p = Px.Copy(Doc.Frame.Pixels);
            Draw.Fill(p, x, y, Color);
            if (MirrorX) Draw.Fill(p, 63 - x, y, Color);
            if (MirrorY) Draw.Fill(p, x, 63 - y, Color);
            if (MirrorX && MirrorY) Draw.Fill(p, 63 - x, 63 - y, Color);
            Doc.SetPixels("fill", p);
        }

        // ---- selection ----
        public bool HasSelection { get { return sw > 0; } }
        public int SelX { get { return sx; } }
        public int SelY { get { return sy; } }
        public int SelW { get { return sw; } }
        public int SelH { get { return sh; } }
        public bool CanPaste { get { return clip != null; } }
        public void Deselect() { sw = sh = 0; piece = null; under = null; }
        public void SelectAll() { Cancel(); tool = Tool.Select; sx = sy = 0; sw = sh = 64; piece = null; }

        Sprite Cut(int[] from, bool clear)
        {
            var s = new Sprite(sw, sh);
            for (int y = 0; y < sh; y++) for (int x = 0; x < sw; x++)
            {
                int px = sx + x, py = sy + y; if (px < 0 || py < 0 || px > 63 || py > 63) continue;
                s.Px[y * sw + x] = from[py * 64 + px]; if (clear) from[py * 64 + px] = Px.Clear;
            }
            return s;
        }
        void Lift()
        {
            // still the piece we put down last time? then what is under it comes back
            if (piece != null && ReferenceEquals(dropped, Doc.Frame)) return;
            under = Px.Copy(Doc.Frame.Pixels); piece = Cut(under, true);
        }
        void Drop(string what, int[] d, object merge) { Doc.SetPixels(what, d, merge); dropped = Doc.Frame; }

        /// <summary>Moves the selected piece with the arrow keys. A row of nudges is one step.</summary>
        public void Nudge(int dx, int dy)
        {
            if (!HasSelection || down) return;
            Lift(); sx = Math.Max(1 - sw, Math.Min(63, sx + dx)); sy = Math.Max(1 - sh, Math.Min(63, sy + dy));
            var d = Px.Copy(under); piece.DrawOn(d, sx, sy); Drop("move", d, piece);
        }
        public bool Copy() { if (!HasSelection) return false; clip = piece != null && ReferenceEquals(dropped, Doc.Frame) ? piece : Cut(Px.Copy(Doc.Frame.Pixels), false); clipX = sx; clipY = sy; return true; }
        public void DeleteSelected() { if (!HasSelection || down) return; var p = Px.Copy(Doc.Frame.Pixels); if (piece != null && ReferenceEquals(dropped, Doc.Frame)) p = Px.Copy(under); else Cut(p, true); piece = null; Doc.SetPixels("delete", p); }
        public void Paste()
        {
            if (clip == null || down) return;
            tool = Tool.Select; sx = clipX; sy = clipY; sw = clip.W; sh = clip.H; piece = clip; under = Px.Copy(Doc.Frame.Pixels);
            var d = Px.Copy(under); piece.DrawOn(d, sx, sy); Drop("paste", d, null);
        }
    }
}
