// Tests of the face maker's engine, without a window. Run with tests/run-maker-tests.sh
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.IO; using System.Linq; using PixooFaces; using PixooFaces.Maker;
static class MakerTests
{
    static void Check(string what, bool ok) { if (!ok) throw new Exception("wrong: " + what); }
    static int At(int[] p, int x, int y) { return p[y * 64 + x]; }
    static int Drawn(int[] p) { return p.Count(c => c >= 0); }
    static string Temp() { string d = Path.Combine(Path.GetTempPath(), "pixoo maker test " + Guid.NewGuid().ToString("N").Substring(0, 8)); Directory.CreateDirectory(d); return d; }
    static Painter New(Tool t) { return new Painter(new Document()) { Tool = t, Color = 0xFF0000 }; }
    static void Drag(Painter p, params int[] at) { p.Press(at[0], at[1], false, false); for (int i = 2; i < at.Length; i += 2) p.Drag(at[i], at[i + 1], false); p.Release(); }
    static int[] Now(Painter p) { return p.Doc.Frame.Pixels; }

    static void Pencil()
    {
        var p = New(Tool.Pencil); Drag(p, 5, 5, 10, 5); Check("6 pixels", Drawn(Now(p)) == 6 && At(Now(p), 7, 5) == 0xFF0000); Check("one step", p.Doc.Steps == 1);
        for (int n = 1; n <= 4; n++) { p = New(Tool.Pencil); p.Size = n; Drag(p, 30, 30); Check("dot " + n, Drawn(Now(p)) == n * n); }
        p = New(Tool.Pencil); p.MirrorX = p.MirrorY = true; Drag(p, 1, 2); Check("mirror", Drawn(Now(p)) == 4 && At(Now(p), 62, 61) >= 0 && At(Now(p), 62, 2) >= 0 && At(Now(p), 1, 61) >= 0);
        p = New(Tool.Pencil); p.Size = 4; Drag(p, -3, -3, 70, 70); Check("off the edge", At(Now(p), 0, 0) >= 0 && At(Now(p), 63, 63) >= 0);
        p.Press(8, 8, true, false); p.Release(); Check("right button erases", At(Now(p), 8, 8) == Px.Clear);
        p.Press(1, 1, false, false); p.Cancel(); p.Release(); Check("cancel leaves nothing", p.Doc.Steps == 2);
    }
    static void Eraser() { var p = New(Tool.Pencil); Drag(p, 0, 9, 20, 9); p.Tool = Tool.Eraser; Drag(p, 5, 9, 6, 9); Check("two gone", Drawn(Now(p)) == 19); int s = p.Doc.Steps; Drag(p, 40, 40); Check("erasing nothing is no step", p.Doc.Steps == s); }
    static void Lines()
    {
        var p = New(Tool.Line); Drag(p, 0, 0, 40, 9, 63, 63); Check("only the last position counts", Drawn(Now(p)) == 64);
        p = New(Tool.Line); p.Press(10, 10, false, true); p.Drag(40, 14, true); p.Release(); Check("shift is level", Drawn(Now(p)) == 31 && At(Now(p), 40, 10) >= 0);
        p = New(Tool.Line); p.Press(10, 10, false, true); p.Drag(20, 18, true); p.Release(); Check("shift is diagonal", At(Now(p), 20, 20) >= 0 && Drawn(Now(p)) == 11);
    }
    static void Shapes()
    {
        var p = New(Tool.Rectangle); Drag(p, 10, 10, 19, 14); Check("outline", Drawn(Now(p)) == 26 && At(Now(p), 12, 12) < 0);
        p = New(Tool.Rectangle); p.Size = 2; Drag(p, 19, 19, 10, 10); Check("thick, backwards", Drawn(Now(p)) == 64);
        p = New(Tool.Rectangle); p.Filled = true; Drag(p, 10, 10, 19, 14); Check("filled", Drawn(Now(p)) == 50);
        p = New(Tool.Rectangle); Drag(p, 7, 7); Check("one pixel", Drawn(Now(p)) == 1);
        p = New(Tool.Ellipse); p.Filled = true; Drag(p, 10, 10, 29, 29); int full = Drawn(Now(p)); Check("circle area " + full, Math.Abs(full - 314) < 12); Check("symmetric", Px.Same(Draw.FlipX(Now(p)), Draw.Shift(Now(p), 24, 0)));
        p = New(Tool.Ellipse); Drag(p, 10, 10, 29, 29); Check("ring", Drawn(Now(p)) < full / 3 && At(Now(p), 20, 20) < 0 && At(Now(p), 20, 10) >= 0);
        p = New(Tool.Ellipse); p.Press(5, 5, false, true); p.Drag(20, 9, true); p.Release(); Check("shift is round", At(Now(p), 12, 20) >= 0);
        p = New(Tool.Rectangle); Drag(p, 50, 50, 90, 90); Check("past the edge", At(Now(p), 63, 50) >= 0 && At(Now(p), 50, 63) >= 0);
    }
    static void FillAndSwap()
    {
        var p = New(Tool.Rectangle); Drag(p, 10, 10, 20, 20); p.Tool = Tool.Fill; p.Color = 0x00FF00; Drag(p, 15, 15); Check("inside", At(Now(p), 15, 15) == 0x00FF00 && At(Now(p), 5, 5) < 0 && Drawn(Now(p)) == 121);
        Drag(p, 0, 0); Check("outside", Drawn(Now(p)) == 4096 && At(Now(p), 10, 10) == 0xFF0000);
        p.ReplaceColor = true; p.EveryFrame = true; p.Color = 0x0000FF; p.Doc.Duplicate(); Drag(p, 10, 10); Check("every frame", p.Doc.Frames.All(f => At(f.Pixels, 10, 10) == 0x0000FF && At(f.Pixels, 0, 0) == 0x00FF00));
        var d = new Painter(new Document()) { Tool = Tool.Fill, ReplaceColor = true, Color = 0x123456 }; Drag(d, 3, 3); Check("a plain background changes itself", d.Doc.Frame.Back.A == 0x123456 && Drawn(Now(d)) == 0);
    }
    static void PickColor() { var p = New(Tool.Pick); int got = -5; p.Picked = c => got = c; p.Doc.SetFrame("x", new Frame(Px.Blank(), new Back(BackKind.Down, 0x102030, 0xFFFFFF))); Drag(p, 4, 0); Check("sees the background", got == 0x102030 && p.Color == 0x102030); Drag(p, 90, 90); Check("outside is ignored", got == 0x102030); }
    static void Words()
    {
        for (int size = 0; size < 3; size++) foreach (char c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:;!?'\"-+=/()[]<>#$%&*_~@") { Check("letter " + c + " in size " + size, !PixelFont.Missing(c.ToString(), size)); var s = PixelFont.Render(c.ToString(), size, 1, 1); Check("draws " + c, s != null && s.Px.Any(x => x == 1)); }
        Check("accents and quotes", PixelFont.Plain("caf\u00E9 \u201Chi\u201D\u2026") == "CAFE \"HI\"..."); Check("unknown", PixelFont.Missing("\u65E5", 1) && PixelFont.Missing("\uD83D\uDE00", 1)); PixelFont.Render("\uD83D", 1, 1, 1);
        Check("empty", PixelFont.Render("  \n ", 1, 1, 1) == null); var a = PixelFont.Render("HI", 0, 5, 1); Check("size", a.W == 7 && a.H == 5); var b = PixelFont.Render("HI\nI", 0, 5, 2); Check("lines and double", b.W == 14 && b.H == 24);
        var p = New(Tool.Text); p.Text = a; Drag(p, 32, 32); Check("placed in the middle", At(Now(p), 29, 30) == 5); p.Text = null; Drag(p, 1, 1); Check("nothing to place", p.Doc.Steps == 1);
    }
    static void StampsAll()
    {
        Check("16", Stamps.Names.Length == 16); foreach (var n in Stamps.Names) { var s = Stamps.Get(n); Check(n, s.W <= 17 && s.H <= 17 && s.Px.Count(c => c >= 0) > 30); s.Tinted(0x00FF00); Check("tint keeps the shape", s.Tinted(1).Px.Count(c => c >= 0) == s.Px.Count(c => c >= 0)); }
        var p = New(Tool.Stamp); p.Stamp = Stamps.Get("Arrow"); p.MirrorX = true; Drag(p, 10, 10); Check("mirrored", Px.Same(Now(p), Draw.FlipX(Now(p))));
    }
    static void Selecting()
    {
        var p = New(Tool.Pencil); Drag(p, 5, 5, 9, 5); p.Color = 0x0000FF; Drag(p, 25, 5, 29, 5); p.Tool = Tool.Select; Drag(p, 4, 4, 10, 6); Check("box", p.HasSelection && p.SelX == 4 && p.SelW == 7 && p.SelH == 3); int s = p.Doc.Steps;
        Drag(p, 5, 5, 25, 5); Check("moved over", At(Now(p), 25, 5) == 0xFF0000 && At(Now(p), 5, 5) < 0); Drag(p, 25, 5, 25, 25); Check("what was under it is back", At(Now(p), 25, 5) == 0x0000FF && At(Now(p), 25, 25) == 0xFF0000); Check("two steps", p.Doc.Steps == s + 2);
        p.Nudge(1, 0); p.Nudge(1, 0); p.Nudge(0, 1); Check("nudges are one step", p.Doc.Steps == s + 3 && At(Now(p), 27, 26) == 0xFF0000); p.Doc.Undo(); Check("undone", At(Now(p), 25, 25) == 0xFF0000);
        p = New(Tool.Pencil); Drag(p, 5, 5, 9, 5); p.Tool = Tool.Select; Drag(p, 5, 5, 9, 5); p.Copy(); p.Doc.AddBlank(); p.Paste(); Check("pasted on another frame", Drawn(Now(p)) == 5 && p.Doc.Current == 1); p.DeleteSelected(); Check("deleted", Drawn(Now(p)) == 0);
        p.SelectAll(); Check("all", p.SelW == 64); p.Tool = Tool.Pencil; Check("another tool lets go", !p.HasSelection);
        // off the edge and back loses nothing
        p = New(Tool.Pencil); Drag(p, 5, 5, 9, 5); p.Tool = Tool.Select; Drag(p, 5, 5, 9, 5); for (int i = 0; i < 9; i++) p.Nudge(-1, 0); for (int i = 0; i < 9; i++) p.Nudge(1, 0); Check("off the edge and back", Drawn(Now(p)) == 5);
    }
    static void WholePicture()
    {
        var r = new Random(1); var a = Px.Blank(); for (int i = 0; i < 900; i++) a[r.Next(4096)] = r.Next(0x1000000);
        Check("flips", Px.Same(a, Draw.FlipX(Draw.FlipX(a))) && Px.Same(a, Draw.FlipY(Draw.FlipY(a))) && !Px.Same(a, Draw.FlipX(a))); Check("four turns", Px.Same(a, Draw.Turn(Draw.Turn(Draw.Turn(Draw.Turn(a, true), true), true), true))); Check("left undoes right", Px.Same(a, Draw.Turn(Draw.Turn(a, true), false)));
        var one = Px.Blank(); one[3] = 7; Check("turning right moves the top to the right", At(Draw.Turn(one, true), 63, 3) == 7); Check("shift wraps", At(Draw.Shift(one, -5, -1), 62, 63) == 7 && Px.Same(a, Draw.Shift(Draw.Shift(a, 13, -40), -13, 40)));
        foreach (BackKind k in Enum.GetValues(typeof(BackKind))) { var b = new Back(k, 0x000000, 0xFFFFFF).Pixels; Check("blend " + k, k == BackKind.Plain ? b.All(c => c == 0) : b.Distinct().Count() > 20); }
    }
    static void FramesAndLimits()
    {
        var d = new Document(); Check("cannot delete the last", !d.Delete()); for (int i = 0; i < 60; i++) d.AddBlank(); Check("40 at most", d.Count == 40 && d.Current == 39);
        d = new Document(); d.SetPixels("a", Enumerable.Repeat(1, 4096).ToArray()); d.AddBlank(); d.SetPixels("b", Enumerable.Repeat(2, 4096).ToArray()); d.Duplicate(); Check("3 frames", d.Count == 3 && d.Current == 2); d.Move(0, 2); Check("moved", d.Frames[2].Pixels[0] == 1 && d.Current == 2); d.Undo(); Check("back", d.Frames[0].Pixels[0] == 1);
        d.SetSpeed(333); Check("whole hundredths", d.SpeedMs == 330); d.SetSpeed(1); Check("not too fast", d.SpeedMs == 20); d.Undo(); Check("sliding the speed is one step", d.SpeedMs == 200);
        d = new Document(); Check("clean", !d.Dirty); d.AddBlank(); Check("changed", d.Dirty); d.Undo(); Check("clean after undo", !d.Dirty); d.AddBlank(); d.MarkSaved(); d.Undo(); Check("undo past a save", d.Dirty); d.Redo(); Check("and forward", !d.Dirty);
    }

    // ---- undo ----
    static readonly Tool[] Any = (Tool[])Enum.GetValues(typeof(Tool));
    /// <summary>One random thing a person could do. Everything random comes from the seed, so it can be repeated exactly.</summary>
    static void Do(Painter p, int seed)
    {
        var r = new Random(seed); var d = p.Doc; int k = r.Next(20); bool all = r.Next(2) == 0;
        d.Select(r.Next(d.Count)); p.Deselect(); p.Color = r.Next(5) * 0x203040; p.Size = 1 + r.Next(4); p.MirrorX = r.Next(4) == 0; p.MirrorY = r.Next(4) == 0; p.Filled = r.Next(2) == 0; p.ReplaceColor = r.Next(3) == 0; p.EveryFrame = all; p.Stamp = Stamps.Get(Stamps.Names[r.Next(16)]); p.Text = PixelFont.Render("GO " + seed % 100, r.Next(3), p.Color, 1);
        if (k < 11) { p.Tool = Any[r.Next(Any.Length)]; int n = 1 + r.Next(4); p.Press(r.Next(70) - 3, r.Next(70) - 3, r.Next(5) == 0, r.Next(4) == 0); for (int i = 0; i < n; i++) p.Drag(r.Next(70) - 3, r.Next(70) - 3, r.Next(4) == 0); p.Release(); if (p.Tool == Tool.Select && p.HasSelection) { if (r.Next(2) == 0) p.Copy(); if (r.Next(2) == 0) { p.Nudge(r.Next(9) - 4, r.Next(9) - 4); p.Nudge(1, 0); } if (r.Next(4) == 0) p.DeleteSelected(); } }
        else if (k == 11) d.AddBlank(); else if (k == 12) d.Duplicate(); else if (k == 13) d.Delete(); else if (k == 14) d.Move(r.Next(d.Count), r.Next(d.Count)); else if (k == 15) d.SetSpeed(20 + r.Next(100) * 10 + seed % 7 * 10);
        else if (k == 16) d.Map("turn", all, f => f.With(Draw.Turn(f.Pixels, true))); else if (k == 17) d.Map("back", all, f => new Frame(f.Pixels, new Back((BackKind)r.Next(5), 0x102030, 0x405060)));
        else if (k == 18) p.Paste(); else { int s; var f = Effects.Build(Effects.Names[r.Next(8)], d.Frames, new EffectOptions { Amount = r.Next(3), Direction = r.Next(3) }, out s); d.SetAll("effect", f, s); }
    }
    static string Look(Document d) { long h = 17; foreach (var f in d.Frames) { h = h * 31 + 5; foreach (int c in f.Flat()) h = h * 1000003 + c; foreach (int c in f.Pixels) h = h * 1000003 + c; } return d.Count + "/" + d.SpeedMs + "/" + h; }
    static void UndoRandom()
    {
        for (int round = 0; round < 12; round++)
        {
            var r = new Random(round); int n = 60; var seeds = Enumerable.Range(0, n).Select(i => round * 1000 + i).ToArray();
            var live = new Painter(new Document()); var seen = new List<string> { Look(live.Doc) }; foreach (int s in seeds) { int before = live.Doc.Steps; Do(live, s); }
            // every state on the way back must equal a fresh replay that stops there
            var fresh = new Painter(new Document()); var states = new List<string> { Look(fresh.Doc) }; foreach (int s in seeds) { int steps = fresh.Doc.Steps; Do(fresh, s); string l = Look(fresh.Doc); if (l != states[states.Count - 1] || fresh.Doc.Steps > steps) states.Add(l); }
            Check("replay is the same", Look(live.Doc) == states[states.Count - 1]);
            var back = new List<string> { Look(live.Doc) }; while (live.Doc.CanUndo) { live.Doc.Undo(); back.Add(Look(live.Doc)); Check("a frame is shown", live.Doc.Current < live.Doc.Count); } Check("back at the start", back[back.Count - 1] == states[0]);
            foreach (var l in states) Check("replayed state was passed on the way back, round " + round, back.Contains(l));
            back.Reverse(); for (int i = 1; i < back.Count; i++) { live.Doc.Redo(); Check("redo " + i, Look(live.Doc) == back[i]); } Check("nothing left to redo", !live.Doc.CanRedo);
            // walk back and forth at random, then change something: the future is gone
            int at = back.Count - 1; for (int i = 0; i < 80; i++) { if (r.Next(2) == 0) { if (at > 0) { live.Doc.Undo(); at--; } } else if (at < back.Count - 1) { live.Doc.Redo(); at++; } Check("wandering", Look(live.Doc) == back[at]); }
            if (at < back.Count - 1) { var p = Px.Blank(); p[round] = 0xABCDEF + round; live.Doc.SetPixels("new", p); Check("no redo after a change", !live.Doc.CanRedo); }
        }
    }
    static void UndoDeepAndSmall()
    {
        var p = New(Tool.Pencil); int s; p.Doc.SetAll("snow", Effects.Build("Snow", p.Doc.Frames, new EffectOptions(), out s), s); for (int i = 0; i < 300; i++) { p.Doc.Select(i % 32); p.Color = i; Drag(p, i % 64, i / 64, 60 - i % 50, 60); }
        Check("200 steps kept", p.Doc.Steps == 200); long mb = p.Doc.HistoryBytes / 1024; Check("history is " + mb + " KB", mb < 4096); int n = 0; while (p.Doc.CanUndo) { p.Doc.Undo(); n++; } Check("at least 100 undone", n >= 100);
        p.Doc.Start(new[] { new Frame(Px.Blank(), Back.Black) }, 100); var r = new Random(1); for (int i = 0; i < 100; i++) p.Doc.SetAll("noise", Enumerable.Range(0, 40).Select(f => { var b = Px.Blank(); for (int k = 0; k < 800; k++) b[r.Next(4096)] = r.Next(0x1000000); return new Frame(b, Back.Black); }).ToArray(), 100);
        Console.WriteLine("       worst case, 100 steps that change 40 busy frames: " + p.Doc.HistoryBytes / 1024 / 1024 + " MB");
    }

    // ---- files ----
    static byte[] Flat(Frame f) { return Files.Image(new[] { f }, 0).Frames[0]; }
    static Frame Noise(Random r, int colors) { var pal = Enumerable.Range(0, colors).Select(i => r.Next(0x1000000)).ToArray(); var p = new int[4096]; for (int i = 0; i < 4096; i++) p[i] = i < colors ? pal[i] : pal[r.Next(colors)]; return new Frame(p, Back.Black); }
    static void RoundTrips()
    {
        var r = new Random(5); string dir = Temp();
        try
        {
            foreach (int colors in new[] { 1, 2, 3, 4, 5, 16, 17, 100, 128, 129, 255, 256 }) foreach (int n in new[] { 1, 2, 7, 40 })
            {
                var f = Enumerable.Range(0, n).Select(i => Noise(r, colors)).ToArray(); string path = Path.Combine(dir, "t" + Files.Extension(n)); int speed = 20 + 10 * r.Next(200); Files.Save(path, f, speed);
                var back = FaceImage.Load(path); Check("frames", back.Frames.Length == n); Check("speed " + speed + " became " + back.SpeedMs, n == 1 || back.SpeedMs == speed); for (int i = 0; i < n; i++) Check(colors + " colors, frame " + i, back.Frames[i].SequenceEqual(Flat(f[i])));
            }
            var photo = Enumerable.Range(0, 4096).Select(i => Px.Rgb(i % 64 * 4, i / 64 * 4, (i * 7) % 256)).ToArray(); Files.Save(Path.Combine(dir, "p.png"), new[] { new Frame(photo, Back.Black) }, 0); Check("a PNG keeps any number of colors", FaceImage.Load(Path.Combine(dir, "p.png")).Frames[0].SequenceEqual(Flat(new Frame(photo, Back.Black))));
            foreach (var name in Starters.Names) { int s; var f = Starters.Make(name, out s); string path = Path.Combine(dir, name + Files.Extension(f.Length)); Files.Save(path, f, s); var b = FaceImage.Load(path); for (int i = 0; i < f.Length; i++) if (f[i].Flat().Distinct().Count() <= 256) Check(name + " " + i, b.Frames[i].SequenceEqual(Flat(f[i]))); var o = Files.Open(path, false); Check("opens again", o.Exact && o.Frames.Length == f.Length); if (f.All(x => x.Flat().Distinct().Count() <= 256)) for (int i = 0; i < f.Length; i++) Check("the same after opening", Flat(o.Frames[i]).SequenceEqual(Flat(f[i]))); }
            Check("nothing left behind", !Directory.GetFiles(dir, "*.saving").Any()); var bytes = Gif.Write(new[] { photo, photo }, 100); Check("loops forever", System.Text.Encoding.ASCII.GetString(bytes).Contains("NETSCAPE2.0\u0003\u0001\0\0\0"));
        }
        finally { Directory.Delete(dir, true); }
    }
    static void ColorReduction()
    {
        var grad = Enumerable.Range(0, 4096).Select(i => Px.Rgb(i % 64 * 4, i / 64 * 4, 128 + (i % 64 - i / 64))).ToArray(); byte[] index; var c = Shades.Reduce(grad, 256, out index); Check("256 at most", c.Length <= 256 && c.Length > 240);
        double e = 0; int worst = 0; for (int i = 0; i < 4096; i++) { int a = grad[i], b = c[index[i]]; int d = Math.Max(Math.Abs(Px.R(a) - Px.R(b)), Math.Max(Math.Abs(Px.G(a) - Px.G(b)), Math.Abs(Px.B(a) - Px.B(b)))); e += d; worst = Math.Max(worst, d); } Check("close on average: " + e / 4096 + ", worst " + worst, e / 4096 < 8 && worst < 30);
        var few = Enumerable.Range(0, 4096).Select(i => i % 200 * 77).ToArray(); c = Shades.Reduce(few, 256, out index); for (int i = 0; i < 4096; i++) Check("exact when it fits", c[index[i]] == few[i]);
        // a small bright spot in a big blend must not vanish
        var spot = (int[])grad.Clone(); for (int i = 0; i < 9; i++) spot[i] = 0xFF00FF; c = Shades.Reduce(spot, 256, out index); int q = c[index[0]]; Check("the spot stays pink: " + Px.Hex(q), Px.R(q) > 200 && Px.G(q) < 60 && Px.B(q) > 200);
    }
    static void EffectsAll()
    {
        var p = Px.Blank(); Stamps.Get("Ghost").Scaled(3).DrawOn(p, 12, 12); var f = new Frame(p, new Back(BackKind.Down, 0x101840, 0x304080)); int speed;
        foreach (var n in Effects.Names) for (int amount = 0; amount < 3; amount++) for (int dir = 0; dir < 4; dir++)
        {
            var o = new EffectOptions { Amount = amount, Direction = dir }; var a = Effects.Build(n, new[] { f }, o, out speed); Check(n + " makes frames", a.Length >= 8 && a.Length <= 40 && speed >= 20); Check(n + " moves", a.Select(x => string.Join(",", x.Flat())).Distinct().Count() > 3); Check(n + " is the same each time", a.Zip(Effects.Build(n, new[] { f }, o, out speed), (x, y) => x.Same(y)).All(x => x));
            var several = Effects.Build(n, new[] { f, new Frame(Px.Blank(), Back.Black), f }, o, out speed); Check(n + " on 3 frames", several.Length % 3 == 0 && several.Length <= 40); Check(n + " on 40", Effects.Build(n, Enumerable.Repeat(f, 40).ToArray(), o, out speed).Length == 40); Effects.Build(n, new[] { new Frame(Px.Blank(), Back.Black) }, o, out speed);
        }
        Check("source is untouched", Px.Same(f.Pixels, p)); var snow = Effects.Build("Snow", new[] { f }, new EffectOptions { Behind = true, Amount = 2 }, out speed); Check("snow stays behind", snow.All(x => Enumerable.Range(0, 4096).All(i => p[i] < 0 || x.Pixels[i] == p[i])));
        var slide = Effects.Build("Slide in", new[] { f }, new EffectOptions(), out speed); Check("ends in place", slide[slide.Length - 1].Same(f)); var pulse = Effects.Build("Pulse", new[] { f }, new EffectOptions(), out speed); Check("starts as it was", pulse[0].Same(f));
        var t = Effects.Build("Moving text", new[] { f }, new EffectOptions { Text = new string('W', 80), Direction = 1 }, out speed); Check("long text fits in 40", t.Length > 30 && t.Length <= 40); Check("no text", Effects.Build("Moving text", new[] { f }, new EffectOptions { Text = " " }, out speed).All(x => x.Same(f)));
        // the jump from the last frame to the first must be like any other: nothing drawn at both ends
        t = Effects.Build("Moving text", new[] { f }, new EffectOptions(), out speed); Check("text starts outside", t[0].Same(f));
    }
    static void NamesOfFiles()
    {
        string[,] n = { { "My face", "My face" }, { "a/b\\c:d*e?f\"g<h>i|j", "a b c d e f g h i j" }, { "  spaces  here ", "spaces here" }, { "dots...", "dots" }, { "..hidden", "hidden" }, { "CON", "My CON" }, { "nul.txt", "My nul.txt" }, { "com1", "My com1" }, { "", "" }, { "???", "" }, { ". .", "" }, { "tab\tnew\nline", "tab new line" }, { "caf\u00E9 \uD83D\uDE00", "caf\u00E9 \uD83D\uDE00" }, { "a\uD83D", "a" }, { "x\u202Egnp.y", "x gnp.y" } };
        for (int i = 0; i < n.GetLength(0); i++) Check("'" + n[i, 0] + "' became '" + Files.SafeName(n[i, 0]) + "'", Files.SafeName(n[i, 0]) == n[i, 1]); Check("length", Files.SafeName(new string('x', 300)).Length == 60 && Files.SafeName(null) == "");
        string dir = Temp(); try { foreach (var s in new[] { "CON", "a.", "x\u0001y", "..\\up", "C:\\Windows\\x" }) { string name = Files.SafeName(s), path = Path.Combine(dir, name + ".png"); Check("stays in the folder", Path.GetDirectoryName(Path.GetFullPath(path)) == dir); Files.Save(path, new[] { new Frame(Px.Blank(), Back.Black) }, 0); Check("really there: " + s, Directory.GetFiles(dir).Any(f => Path.GetFileName(f) == name + ".png")); }
            Check("free name", Files.FreeName(dir, "a") == "a 2" && Files.FreeName(dir, "b") == "b"); } finally { Directory.Delete(dir, true); }
    }
    static void Importing()
    {
        string dir = Temp(); try
        {
            string wide = Path.Combine(dir, "wide.png"); using (var b = new Bitmap(300, 100)) { using (var g = Graphics.FromImage(b)) { g.Clear(Color.Red); g.FillRectangle(Brushes.Lime, 100, 0, 100, 100); } b.Save(wide, ImageFormat.Png); }
            var fit = Files.Open(wide, false).Frames[0].Flat(); Check("fit shows all, with black above", At(fit, 2, 32) == 0xFF0000 && At(fit, 32, 32) == 0x00FF00 && At(fit, 32, 2) == 0); var crop = Files.Open(wide, true).Frames[0].Flat(); Check("crop fills with the middle", At(crop, 32, 1) == 0x00FF00 && At(crop, 3, 32) == 0x00FF00 && At(crop, 60, 62) == 0x00FF00);
            string bad = Path.Combine(dir, "bad.png"); File.WriteAllText(bad, "no picture"); try { Files.Open(bad, false); Check("bad file", false); } catch (InvalidDataException) { }
            var many = Enumerable.Range(0, 60).Select(i => Enumerable.Repeat(i * 1000 + 1, 4096).ToArray()).ToArray(); string gif = Path.Combine(dir, "many.gif"); File.WriteAllBytes(gif, Gif.Write(many, 50)); var o = Files.Open(gif, false); Check("60 frames become 40", o.Frames.Length == 40 && o.SourceFrames == 60 && !o.Exact && o.SpeedMs == 80);
        } finally { Directory.Delete(dir, true); }
    }
    static void ColorMath() { var r = new Random(3); for (int i = 0; i < 5000; i++) { int c = r.Next(0x1000000); double h, s, v; Px.ToHsv(c, out h, out s, out v); Check("there and back " + Px.Hex(c), Px.FromHsv(h, s, v) == c); int x; Check("hex", Px.TryHex(Px.Hex(c), out x) && x == c); } int y; Check("short hex", Px.TryHex("f80", out y) && y == 0xFF8800); Check("bad hex", !Px.TryHex("12345", out y) && !Px.TryHex("GGGGGG", out y) && !Px.TryHex("", out y) && !Px.TryHex(null, out y) && !Px.TryHex(" 12 45", out y)); }

    static int Main()
    {
        int bad = 0; var tests = new Action[] { Pencil, Eraser, Lines, Shapes, FillAndSwap, PickColor, Words, StampsAll, Selecting, WholePicture, FramesAndLimits, UndoRandom, UndoDeepAndSmall, RoundTrips, ColorReduction, EffectsAll, NamesOfFiles, Importing, ColorMath };
        foreach (var t in tests) { var w = System.Diagnostics.Stopwatch.StartNew(); try { t(); Console.WriteLine("PASS " + t.Method.Name + " (" + w.ElapsedMilliseconds + " ms)"); } catch (Exception e) { bad++; Console.WriteLine("FAIL " + t.Method.Name + ": " + (e.Message.StartsWith("wrong") ? e.Message : e.ToString())); } }
        Console.WriteLine(bad == 0 ? "All " + tests.Length + " maker tests passed." : bad + " failed."); return bad;
    }
}
