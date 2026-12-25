using System;
using System.Collections.Generic;
using System.Linq;

namespace PixooFaces.Maker
{
    /// <summary>The face being made: its frames, its speed, and every step that led here.
    /// A step is a list of frames, and frames that did not change are shared, so a step costs little.</summary>
    public sealed class Document
    {
        public const int MaxFrames = FaceImage.MaxFrames, MaxSteps = 200, MinSpeed = 20, MaxSpeed = 5000;

        sealed class Step { public Frame[] Frames; public int Speed, Before, After; public string What; public object Merge; }
        readonly List<Step> steps = new List<Step>(); int at; int current; Frame[] savedFrames; int savedSpeed;

        /// <summary>Something looks different now: pixels, frames, speed, or which frame is shown.</summary>
        public event Action Changed;

        public Document() { Start(new[] { new Frame(Px.Blank(), Back.Black) }, 200); }

        /// <summary>Begins again with these frames, without history. Counts as saved until something changes.</summary>
        public void Start(IList<Frame> frames, int speed)
        {
            steps.Clear(); at = 0; current = 0;
            steps.Add(new Step { Frames = frames.Take(MaxFrames).ToArray(), Speed = CleanSpeed(speed), What = "" });
            MarkSaved(); Raise();
        }

        public static int CleanSpeed(int ms) { return Math.Max(MinSpeed, Math.Min(MaxSpeed, (ms + 5) / 10 * 10)); }     // GIF counts in hundredths of a second

        public IList<Frame> Frames { get { return Array.AsReadOnly(steps[at].Frames); } }
        public int Count { get { return steps[at].Frames.Length; } }
        public int SpeedMs { get { return steps[at].Speed; } }
        public int Current { get { return current; } }
        public Frame Frame { get { return steps[at].Frames[current]; } }

        public bool CanUndo { get { return at > 0; } }
        public bool CanRedo { get { return at < steps.Count - 1; } }
        public string UndoName { get { return CanUndo ? steps[at].What : ""; } }
        public string RedoName { get { return CanRedo ? steps[at + 1].What : ""; } }

        public bool Dirty { get { return savedFrames == null || SpeedMs != savedSpeed && Count > 1 || !SameFrames(steps[at].Frames, savedFrames); } }
        public void MarkSaved() { savedFrames = steps[at].Frames; savedSpeed = SpeedMs; }
        public void MarkUnsaved() { savedFrames = null; }
        static bool SameFrames(Frame[] a, Frame[] b) { if (a.Length != b.Length) return false; for (int i = 0; i < a.Length; i++) if (!a[i].Same(b[i])) return false; return true; }

        void Raise() { if (Changed != null) Changed(); }

        public void Select(int frame) { frame = Math.Max(0, Math.Min(Count - 1, frame)); if (frame != current) { current = frame; Raise(); } }

        /// <summary>Makes one undo step. Steps in a row with the same merge mark count as one. False if nothing would change.</summary>
        bool Commit(string what, Frame[] frames, int speed, int select, object merge)
        {
            speed = CleanSpeed(speed); var now = steps[at];
            if (speed == now.Speed && SameFrames(frames, now.Frames)) { Select(select); return false; }
            if (at < steps.Count - 1) steps.RemoveRange(at + 1, steps.Count - at - 1);
            if (merge != null && at > 0 && merge.Equals(now.Merge)) { now.Frames = frames; now.Speed = speed; now.After = select; }
            else
            {
                steps.Add(new Step { Frames = frames, Speed = speed, Before = current, After = select, What = what, Merge = merge });
                if (steps.Count > MaxSteps + 1) steps.RemoveAt(0);
                at = steps.Count - 1;
            }
            current = select; PackOld(); Raise(); return true;
        }

        void PackOld()
        {
            var live = new HashSet<Frame>(steps[at].Frames);
            // only the neighbours can have just gone out of use
            for (int i = Math.Max(0, at - 1); i <= Math.Min(steps.Count - 1, at + 1); i++) foreach (var f in steps[i].Frames) if (!live.Contains(f)) f.Pack();
        }

        public void Undo() { if (!CanUndo) return; int go = steps[at].Before; steps[at].Merge = null; at--; steps[at].Merge = null; current = Math.Min(go, Count - 1); PackOld(); Raise(); }
        public void Redo() { if (!CanRedo) return; at++; current = Math.Min(steps[at].After, Count - 1); PackOld(); Raise(); }

        /// <summary>What the undo history takes, in bytes.</summary>
        public long HistoryBytes { get { return steps.SelectMany(s => s.Frames).Distinct().Sum(f => (long)f.Bytes); } }
        public int Steps { get { return steps.Count - 1; } }

        // ---- changes ----
        public bool SetPixels(string what, int[] pixels, object merge = null) { return SetFrame(what, Frame.With(pixels), merge); }
        public bool SetFrame(string what, Frame f, object merge = null) { var a = (Frame[])steps[at].Frames.Clone(); a[current] = f; return Commit(what, a, SpeedMs, current, merge); }
        /// <summary>The same change to this frame or to all of them.</summary>
        public bool Map(string what, bool all, Func<Frame, Frame> change, object merge = null)
        {
            var a = steps[at].Frames.Select((f, i) => all || i == current ? change(f) : f).ToArray();
            return Commit(what, a, SpeedMs, current, merge);
        }
        public bool SetAll(string what, IList<Frame> frames, int speed) { return Commit(what, frames.Take(MaxFrames).ToArray(), speed, 0, null); }
        public bool SetSpeed(int ms) { return Commit("speed", steps[at].Frames, ms, current, "speed"); }

        public bool Insert(string what, IList<Frame> more)
        {
            var l = steps[at].Frames.ToList(); int room = MaxFrames - l.Count; if (room <= 0 || more.Count == 0) return false;
            l.InsertRange(current + 1, more.Take(room)); return Commit(what, l.ToArray(), SpeedMs, current + 1, null);
        }
        public bool AddBlank() { return Insert("add frame", new[] { new Frame(Px.Blank(), Frame.Back) }); }
        public bool Duplicate() { return Insert("duplicate frame", new[] { new Frame(Frame.Pixels, Frame.Back) }); }
        public bool Delete()
        {
            if (Count == 1) return false;
            var l = steps[at].Frames.ToList(); l.RemoveAt(current); return Commit("delete frame", l.ToArray(), SpeedMs, Math.Min(current, l.Count - 1), null);
        }
        public bool Move(int from, int to)
        {
            if (from < 0 || to < 0 || from >= Count || to >= Count || from == to) return false;
            var l = steps[at].Frames.ToList(); var f = l[from]; l.RemoveAt(from); l.Insert(to, f); return Commit("move frame", l.ToArray(), SpeedMs, to, null);
        }
    }
}
