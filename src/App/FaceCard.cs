using System;
using System.ComponentModel;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PixooFaces
{
    sealed class Do : ICommand
    {
        readonly Action<object> act; bool can = true;
        public Do(Action<object> a) { act = a; }
        public bool Can { set { if (can != value) { can = value; var h = CanExecuteChanged; if (h != null) h(this, EventArgs.Empty); } } }
        public event EventHandler CanExecuteChanged;
        public bool CanExecute(object p) { return can; }
        public void Execute(object p) { act(p); }
    }

    /// <summary>What one card in the grid shows.</summary>
    public sealed class FaceCard : INotifyPropertyChanged
    {
        public readonly string Id;
        public Face Face { get; private set; }
        public ICommand Show { get; private set; }
        public ICommand Default { get; private set; }
        public ICommand More { get; private set; }
        public ICommand Locate { get; private set; }
        public string LocateLabel { get { return "Open file location of " + Name; } }
        public bool NeedsSetUp { get; private set; }
        public string ShowText { get { return NeedsSetUp ? "Set up" : IsOn ? "Show again" : "Show now"; } }
        public string DefaultText { get { return IsDefault ? "\u2605 Default" : "Make default"; } }
        string OnText { get; set; }
        public string Name { get; private set; }
        public string Sub { get; private set; }
        public string Tip { get; private set; }
        public string NoPicture { get; private set; }
        public string ShowLabel { get { return NeedsSetUp ? "Set up " + Name : IsOn ? "Show " + Name + " again" : "Show " + Name + " now"; } }
        public string DefaultLabel { get { return IsDefault ? Name + " is the default" : "Make " + Name + " the default"; } }
        public string MoreLabel { get { return "More for " + Name; } }
        public bool HasProblem { get; private set; }
        /// <summary>A script that runs but has trouble. The face can still be picked.</summary>
        public bool Trouble { get; private set; }
        public bool IsOn { get; private set; }
        public bool IsDefault { get; private set; }
        public WriteableBitmap Image { get; private set; }
        readonly Player player = new Player();
        public event PropertyChangedEventHandler PropertyChanged;

        public FaceCard(string id, Action<string> show, Action<string> makeDefault, Action<FaceCard, object> more, Action<FaceCard> locate, Action<FaceCard> setUp)
        {
            Id = id; Show = new Do(delegate { if (NeedsSetUp) setUp(this); else show(id); }); Default = new Do(delegate { makeDefault(id); }); More = new Do(delegate(object from) { more(this, from); }); Locate = new Do(delegate { locate(this); });
        }

        public void Update(Face f, FaceImage preview, bool on, bool isDefault, string onText, bool background, string scriptProblem, bool needsSetUp)
        {
            NeedsSetUp = needsSetUp && f.Problem == null; Face = f; Name = f.Name; HasProblem = f.Problem != null; IsOn = on; IsDefault = isDefault; OnText = onText;
            string kind = f.IsScript ? "Updates by itself" : f.Picture != null && f.Picture.Frames.Length > 1 ? "Animated GIF" : "Picture";
            Sub = HasProblem ? "Needs fixing" : NeedsSetUp ? "Choose Set up to start" : scriptProblem != null ? scriptProblem : on ? OnText : background ? "Running in the background" : (f.Description != "" ? f.Description : f.Note ?? kind);
            Trouble = !HasProblem && !NeedsSetUp && scriptProblem != null;
            Tip = f.Problem ?? scriptProblem ?? (f.Description != "" ? f.Description : kind) + (f.Note != null ? "\n" + f.Note : "");
            ((Do)Show).Can = ((Do)Default).Can = !HasProblem;
            player.Set(preview);
            if (preview == null) Image = null; else if (Image == null) Image = new WriteableBitmap(256, 256, 96, 96, PixelFormats.Bgr32, null);
            NoPicture = HasProblem ? "\u26A0\n" + f.Problem : preview != null ? "" : "Shows a picture after its first run";
            var h = PropertyChanged; if (h != null) h(this, new PropertyChangedEventArgs(null));
        }

        public void Tick(long ms, bool still)
        {
            var f = player.Next(ms, still);
            if (f != null && Image != null) Blow(f, Image);
        }

        internal static void Blow(byte[] f, WriteableBitmap to)
        {
            // each Pixoo pixel becomes 4x4, so the picture stays crisp at any card size
            var px = new int[256 * 256];
            for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) { int i = (y / 4 * 64 + x / 4) * 3; px[y * 256 + x] = f[i] << 16 | f[i + 1] << 8 | f[i + 2]; }
            to.WritePixels(new Int32Rect(0, 0, 256, 256), px, 1024, 0);
        }
    }
}
