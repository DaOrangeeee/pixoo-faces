using System;
using System.ComponentModel;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PixooFaces
{
    /// <summary>What one card on the Get faces page shows.</summary>
    public sealed class GalleryCard : INotifyPropertyChanged
    {
        public GalleryFace Face { get; private set; }
        public ICommand Add { get; private set; }
        public ICommand More { get; private set; }
        public bool Shared { get { return Face.Zip != null; } }       // sent through the app, so it can be reported
        public string MoreLabel { get { return "More for " + Name; } }
        public string Name { get { return Face.Name; } }
        public string By { get { return Face.Author == "" ? Face.Category : Face.Category + ", by " + Face.Author; } }
        public string About { get { return Face.Description; } }
        public string Tip { get { return Face.Description + (Needs == "" ? "" : "\n" + Needs) + (Face.Kind == "script" ? "\nRuns a script that was checked before it was added." : "") + (Shared ? "\nShared by someone from the community." : ""); } }
        public string Needs { get { return Face.Needs == null || Face.Needs.Count == 0 ? "" : "Needs " + string.Join(" and ", Face.Needs.ToArray()); } }
        public string Kind { get { return Face.Kind == "script" ? "Live" : Face.Kind == "animation" ? "Animated" : "Picture"; } }
        public string Button { get; private set; }
        public string ButtonLabel { get { return Button + " " + Name; } }
        public bool Fresh { get; private set; }         // the button does something new, so it stands out
        public InstallState State { get; private set; }
        public WriteableBitmap Image { get; private set; }
        public bool Asked;                              // the preview is on its way
        readonly Player player = new Player(); readonly Do add;
        public event PropertyChangedEventHandler PropertyChanged;

        public GalleryCard(GalleryFace f, Action<GalleryCard> onAdd, Action<GalleryCard, object> onMore) { Face = f; More = new Do(delegate(object from) { onMore(this, from); }); add = new Do(delegate { onAdd(this); }); Add = add; Set(InstallState.NotInstalled, false); }

        public void Set(InstallState s, bool busy)
        {
            State = s; Fresh = s != InstallState.Installed && !busy;
            Button = busy ? "Adding" : s == InstallState.Installed ? "Added" : s == InstallState.UpdateReady ? "Update" : "Add";
            add.Can = Fresh; Raise();
        }

        public void SetPreview(FaceImage i) { if (i == null) return; player.Set(i); Image = new WriteableBitmap(256, 256, 96, 96, PixelFormats.Bgr32, null); Raise(); }
        void Raise() { var h = PropertyChanged; if (h != null) h(this, new PropertyChangedEventArgs(null)); }
        public void Tick(long ms, bool still) { var f = player.Next(ms, still); if (f != null && Image != null) FaceCard.Blow(f, Image); }
    }
}
