using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Threading;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;

namespace PixooFaces
{
    /// <summary>The windows for logging in, sharing, reporting and the person's own account.</summary>
    static class AccountWindows
    {
        const string PrivacyPage = Updater.ProjectPage + "#privacy";

        /// <summary>Runs something slow away from the window and brings the result back, unless the window was closed.</summary>
        public static void Work<T>(Window w, Func<T> job, Action<T> done, Action<string> wrong)
        {
            ThreadPool.QueueUserWorkItem(delegate
            {
                T r = default(T); string bad = null;
                try { r = job(); }
                catch (GalleryException e) { bad = e.Message; }
                catch (Exception e) { Log.Write("Community: " + e); bad = "That didn't work. " + e.Message; }
                w.Dispatcher.BeginInvoke(new Action(delegate { if (PresentationSource.FromVisual(w) == null) return; if (bad == null) done(r); else wrong(bad); }));
            });
        }

        static TextBlock Text(Window w, Panel p, string text, string color, double top)
        {
            var t = new TextBlock { Text = text, TextWrapping = TextWrapping.Wrap, LineHeight = 20, Foreground = (Brush)w.FindResource(color), Margin = new Thickness(0, top, 0, 0) };
            p.Children.Add(t); return t;
        }

        static TextBlock Wrong(Window w, Panel p) { var t = Text(w, p, "", "Bad", 12); t.Visibility = Visibility.Collapsed; AutomationProperties.SetLiveSetting(t, AutomationLiveSetting.Assertive); return t; }
        static void Say(TextBlock t, string text) { t.Text = text; t.Visibility = text == "" ? Visibility.Collapsed : Visibility.Visible; }
        static void OpenPage(string url) { try { Process.Start(url); } catch (Exception e) { Log.Write("Open page: " + e.Message); } }

        /// <summary>True when the person is logged in at the end.</summary>
        public static bool LogIn(Window owner, Community com, string why)
        {
            if (com.LoggedIn) return true;
            StackPanel all; DockPanel foot; var d = FaceWindows.New(owner, "Log in", 430, out all, out foot); bool ok = false, closed = false;
            Text(owner, all, why, "Ink", 0);
            var choose = new StackPanel { Margin = new Thickness(0, 14, 0, 0) }; all.Children.Add(choose);
            var wait = Text(owner, all, "Your browser opened. Finish logging in there, and this window continues by itself.", "Ink", 16); wait.Visibility = Visibility.Collapsed; AutomationProperties.SetLiveSetting(wait, AutomationLiveSetting.Polite);
            var wrong = Wrong(owner, all);
            FaceWindows.Small(owner, all, "Pixoo Faces gets your name and email address from the login you pick. They stay with your account and are not shown to other users. No password ever goes through this app.");
            Button first = null;
            foreach (var x in new[] { "GitHub", "Discord", "Google" })
            {
                string name = x; var b = new Button { Content = "Continue with " + name, Margin = new Thickness(0, 0, 0, 8), Padding = new Thickness(14, 10, 14, 11) }; choose.Children.Add(b); first = first ?? b;
                b.Click += delegate
                {
                    Say(wrong, ""); choose.Visibility = Visibility.Collapsed; wait.Visibility = Visibility.Visible;
                    Work(d, delegate { com.LogIn(name.ToLowerInvariant(), delegate(string url) { Browse(com, url); }, delegate { return closed; }); return true; },
                        delegate { ok = true; d.Close(); Shell.Focus(owner); },
                        delegate(string bad) { Say(wrong, bad); choose.Visibility = Visibility.Visible; wait.Visibility = Visibility.Collapsed; });
                };
            }
            FaceWindows.Foot(foot, "Cancel", FaceWindows.S(owner, "Quiet"), Dock.Left).IsCancel = true;
            FaceWindows.Foot(foot, "Privacy", FaceWindows.S(owner, "Quiet"), Dock.Right).Click += delegate { OpenPage(PrivacyPage); };
            d.Loaded += delegate { first.Focus(); }; d.Closed += delegate { closed = true; };
            d.ShowDialog(); return ok;
        }

        /// <summary>The person's own browser, which knows their logins. The tests never open it.</summary>
        static void Browse(Community com, string url)
        {
            if (!com.Testing) { Process.Start(url); return; }
            ThreadPool.QueueUserWorkItem(delegate { try { using (WebRequest.Create(url).GetResponse()) { } } catch (WebException) { } });
        }

        /// <summary>A question with a text to type. Null when cancelled.</summary>
        public static string AskText(Window owner, string title, string text, string label, string yes, int most, bool must)
        {
            StackPanel all; DockPanel foot; var d = FaceWindows.New(owner, title, 430, out all, out foot); string r = null;
            Text(owner, all, text, "Ink", 0); FaceWindows.Head(all, label);
            var b = new TextBox { MaxLength = most }; AutomationProperties.SetName(b, label); all.Children.Add(b); var wrong = Wrong(owner, all);
            var y = FaceWindows.Foot(foot, yes, FaceWindows.S(owner, "Primary"), Dock.Left); y.IsDefault = true; FaceWindows.Foot(foot, "Cancel", FaceWindows.S(owner, "Quiet"), Dock.Left).IsCancel = true;
            y.Click += delegate { if (must && b.Text.Trim() == "") { Say(wrong, "Please write a few words."); return; } r = b.Text.Trim(); d.Close(); };
            d.Loaded += delegate { b.Focus(); }; d.ShowDialog(); return r;
        }

        // ---------------- sharing ----------------

        public static void Share(Window owner, Community com, Face f, string outFolder, Action<string> notice, Action changed)
        {
            string no = ShareFace.Check(f);
            if (no != null) { FaceWindows.Ask(owner, "Can't share this yet", no, "OK", null); return; }
            if (!LogIn(owner, com, "Log in to share \"" + f.Name + "\" with everyone who uses Pixoo Faces.")) return;
            changed();
            StackPanel all; DockPanel foot; var d = FaceWindows.New(owner, "Share " + f.Name, 480, out all, out foot);
            Text(owner, all, "Share this face with everyone who uses Pixoo Faces. A person looks at it before it appears under Get faces.", "Muted", 0);
            Func<string, string, int, TextBox> box = delegate(string label, string text, int most) { FaceWindows.Head(all, label); var b = new TextBox { Text = text, MaxLength = most }; AutomationProperties.SetName(b, label); all.Children.Add(b); return b; };
            var name = box("Name", f.Name, 40); var about = box("What does it show?", f.Description, 160);
            FaceWindows.Head(all, "Category"); var cat = new ComboBox { ItemsSource = Categories.All, SelectedItem = f.Category }; AutomationProperties.SetName(cat, "Category"); all.Children.Add(cat);
            var by = box("Your nickname", f.Author, 40); FaceWindows.Small(owner, all, "Shown to everyone. Leave it empty to stay anonymous.");
            FaceWindows.Small(owner, all, "Your keys and settings are never included. Only share what you made or may share. Others may use it under the MIT license.");
            var wrong = Wrong(owner, all); string had = null;
            var go = FaceWindows.Foot(foot, "Share", FaceWindows.S(owner, "Primary"), Dock.Left); go.IsDefault = true; go.MinWidth = 90; FaceWindows.Foot(foot, "Cancel", FaceWindows.S(owner, "Quiet"), Dock.Left).IsCancel = true;
            go.Click += delegate
            {
                string n = name.Text.Trim(), a = about.Text.Trim(), c = (string)cat.SelectedItem, me = by.Text.Trim();
                if (n == "" || a == "") { Say(wrong, "Please give it a name and say what it shows."); return; }
                Say(wrong, ""); go.IsEnabled = false; go.Content = "Sending";
                Work(d, delegate
                {
                    string zip = ShareFace.MakeZip(f, n, a, c, me, outFolder);
                    try { com.Send(zip); } finally { try { File.Delete(zip); } catch (IOException) { } }
                    if (me != "" && had == "") try { com.SetNickname(me); } catch (GalleryException e) { Log.Write("Nickname: " + e.Message); }
                    return true;
                }, delegate { d.Close(); notice("Sent. \"" + n + "\" appears under Get faces once it is approved. You can follow it under Get faces, Account."); changed(); },
                   delegate(string bad) { go.IsEnabled = true; go.Content = "Share"; Say(wrong, bad); });
            };
            d.Loaded += delegate
            {
                name.Focus();
                Work(d, com.Me, delegate(Account me) { had = me.Nickname; if (by.Text == "") by.Text = me.Nickname; if (me.Banned) { Say(wrong, "This account can't share faces anymore."); go.IsEnabled = false; } }, delegate(string bad) { Say(wrong, bad); });
            };
            d.ShowDialog();
        }

        public static void Report(Window owner, Community com, GalleryFace f, Action<string> notice, Action changed)
        {
            if (!LogIn(owner, com, "Log in to report \"" + f.Name + "\".")) return;
            changed();
            string why = AskText(owner, "Report " + f.Name, "Is something wrong with this face? A person will look at it.", "What is wrong?", "Report", 300, true);
            if (why != null) Work(owner, delegate { com.Report(f.Id, why); return true; }, delegate { notice("Thank you. A person will look at it."); }, notice);
        }

        // ---------------- the account ----------------

        public static void Open(Window owner, Community com, Action<string> notice, Action changed, Action review)
        {
            if (!LogIn(owner, com, "Log in to share your faces and see what became of them. Everything else works without an account.")) return;
            changed();
            StackPanel all; DockPanel foot; var d = FaceWindows.New(owner, "Your account", 520, out all, out foot); bool wantReview = false;
            string with = com.Provider == "github" ? "GitHub" : com.Provider == "discord" ? "Discord" : com.Provider == "google" ? "Google" : "";
            Text(owner, all, with == "" ? "You are logged in." : "You are logged in with " + with + ".", "Muted", 0);
            var banned = Wrong(owner, all);
            FaceWindows.Head(all, "Nickname"); var row = new DockPanel(); all.Children.Add(row);
            var save = new Button { Content = "Save", Margin = new Thickness(8, 0, 0, 0), IsEnabled = false }; AutomationProperties.SetName(save, "Save nickname"); DockPanel.SetDock(save, Dock.Right); row.Children.Add(save);
            var nick = new TextBox { MaxLength = 40, IsEnabled = false }; AutomationProperties.SetName(nick, "Nickname"); row.Children.Add(nick);
            FaceWindows.Small(owner, all, "Filled in for you when you share a face. Faces you already shared keep the name they have.");
            FaceWindows.Head(all, "Faces you shared"); var list = new StackPanel(); all.Children.Add(list); var wrong = Wrong(owner, all);
            Action<string> bad = delegate(string s) { Say(wrong, s); if (!com.LoggedIn) { changed(); d.Close(); notice(s); } };
            Action load = null; load = delegate
            {
                list.Children.Clear(); Text(owner, list, "Loading", "Muted", 0);
                Work(d, com.MyFaces, delegate(List<SentFace> faces)
                {
                    list.Children.Clear();
                    if (faces.Count == 0) Text(owner, list, "None yet. Open the \u22EF menu of a face you made and choose Share with the community.", "Muted", 0);
                    foreach (var x in faces) list.Children.Add(Row(owner, d, com, x, load, bad, changed));
                }, delegate(string s) { list.Children.Clear(); bad(s); });
            };
            save.Click += delegate { string n = nick.Text.Trim(); save.IsEnabled = false; Say(wrong, ""); Work(d, delegate { com.SetNickname(n); return true; }, delegate { save.IsEnabled = true; save.Content = "Saved"; }, delegate(string s) { save.IsEnabled = true; bad(s); }); };
            nick.TextChanged += delegate { save.Content = "Save"; };
            var ownerButton = FaceWindows.Foot(foot, "Review faces", FaceWindows.S(owner, "Primary"), Dock.Left); ownerButton.Visibility = Visibility.Collapsed; ownerButton.Click += delegate { wantReview = true; d.Close(); };
            FaceWindows.Foot(foot, "Close", null, Dock.Left).IsCancel = true;
            FaceWindows.Foot(foot, "Log out", FaceWindows.S(owner, "Quiet"), Dock.Right).Click += delegate { d.Close(); Work(owner, delegate { com.LogOut(); return true; }, delegate { changed(); notice("You are logged out."); }, notice); };
            var del = FaceWindows.Foot(foot, "Delete account", FaceWindows.S(owner, "Quiet"), Dock.Right); del.Foreground = (Brush)owner.FindResource("Bad");
            del.Click += delegate
            {
                if (!FaceWindows.Ask(d, "Delete your account", "This deletes your account and every face you shared, also from the gallery. It can't be undone. Faces on this PC stay.", "Delete it", "Keep it")) return;
                del.IsEnabled = false; Say(wrong, ""); Work(d, delegate { com.DeleteAccount(); return true; }, delegate { d.Close(); changed(); notice("Your account is deleted."); }, delegate(string s) { del.IsEnabled = true; bad(s); });
            };
            d.Loaded += delegate
            {
                load();
                Work(d, com.Me, delegate(Account me)
                {
                    nick.Text = me.Nickname; nick.IsEnabled = save.IsEnabled = true; if (me.Banned) Say(banned, "This account can't share or report faces anymore.");
                    if (me.Owner) ownerButton.Visibility = Visibility.Visible;
                }, bad);
            };
            d.ShowDialog();
            if (wantReview) review();
        }

        static UIElement Row(Window owner, Window d, Community com, SentFace f, Action load, Action<string> bad, Action changed)
        {
            var p = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
            if (f.Status == "waiting" || f.Status == "approved")
            {
                var b = new Button { Content = "Take back", FontSize = 13, Padding = new Thickness(10, 5, 10, 6), VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(10, 0, 0, 0) }; AutomationProperties.SetName(b, "Take back " + f.Name); DockPanel.SetDock(b, Dock.Right); p.Children.Add(b);
                b.Click += delegate
                {
                    if (!FaceWindows.Ask(d, "Take back " + f.Name, f.Status == "approved" ? "It leaves the gallery. People who already added it keep it." : "It leaves the queue.", "Take back", "Keep it")) return;
                    b.IsEnabled = false; Work(d, delegate { com.TakeBack(f); return true; }, delegate { load(); changed(); }, delegate(string s) { b.IsEnabled = true; bad(s); });
                };
            }
            var t = new StackPanel(); p.Children.Add(t);
            t.Children.Add(new TextBlock { Text = GalleryRules.Plain(f.Name), FontWeight = FontWeights.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis });
            string say = f.Status == "waiting" ? "Waiting for an answer" : f.Status == "approved" ? "In the gallery" : f.Status == "declined" ? "Not added" : "Taken out of the gallery";
            t.Children.Add(new TextBlock { Text = say + (f.Answer == "" ? "" : ": " + f.Answer), FontSize = 13, TextWrapping = TextWrapping.Wrap, Foreground = (Brush)owner.FindResource(f.Status == "approved" ? "Good" : "Muted") });
            return p;
        }
    }
}
