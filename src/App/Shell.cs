using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using Microsoft.Win32;

namespace PixooFaces
{
    /// <summary>Small pieces of Windows: start with Windows, folder picker, recycle bin, dark title bar.</summary>
    static class Shell
    {
        const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run", Approved = @"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run", Name = "Pixoo Faces";
        public static string Exe { get { return System.Reflection.Assembly.GetExecutingAssembly().Location; } }
        static string RunLine { get { return "\"" + Exe + "\" --tray"; } }

        public static bool StartsWithWindows
        {
            get
            {
                using (var k = Registry.CurrentUser.OpenSubKey(Run)) if (k == null || k.GetValue(Name) == null) return false;
                using (var k = Registry.CurrentUser.OpenSubKey(Approved))       // the switch in Task Manager
                { var b = k == null ? null : k.GetValue(Name) as byte[]; return b == null || b.Length == 0 || (b[0] & 1) == 0; }
            }
            set
            {
                using (var k = Registry.CurrentUser.CreateSubKey(Run)) if (value) k.SetValue(Name, RunLine); else k.DeleteValue(Name, false);
                using (var k = Registry.CurrentUser.OpenSubKey(Approved, true)) if (k != null) k.DeleteValue(Name, false);
            }
        }

        /// <summary>If the app was moved, Windows should start it from its new place.</summary>
        public static void RefreshStartup()
        {
            using (var k = Registry.CurrentUser.OpenSubKey(Run, true))
                if (k != null && k.GetValue(Name) != null && !RunLine.Equals(k.GetValue(Name))) k.SetValue(Name, RunLine);
        }

        public static void DarkTitleBar(Window w)
        {
            var h = new WindowInteropHelper(w).Handle; int on = 1, ground = 0x151110;    // 0x00BBGGRR
            DwmSetWindowAttribute(h, 20, ref on, 4); DwmSetWindowAttribute(h, 35, ref ground, 4);
        }

        public static void Focus(Window w) { SetForegroundWindow(new WindowInteropHelper(w).EnsureHandle()); }

        public static string PickFolder(Window owner, string start)
        {
            var d = (IFileDialog)new FileOpenDialogClass();
            d.SetOptions(0x20 | 0x40 | 0x800);      // folders, real files only, must exist
            d.SetTitle("Choose the Faces folder");
            IShellItem item; var iid = typeof(IShellItem).GUID;
            if (Directory.Exists(start) && SHCreateItemFromParsingName(start, IntPtr.Zero, ref iid, out item) == 0) d.SetFolder(item);
            if (d.Show(new WindowInteropHelper(owner).Handle) != 0) return null;
            d.GetResult(out item); string p; item.GetDisplayName(0x80058000, out p); return p;
        }

        /// <summary>Moves a file or folder to the Recycle Bin. False if that did not happen.</summary>
        public static bool Recycle(string path)
        {
            var op = new SHFILEOPSTRUCT { wFunc = 3, pFrom = path + "\0\0", fFlags = 0x40 | 0x10 | 0x4 | 0x4000 };  // undoable, quiet, warn if it cannot be recycled
            return SHFileOperation(ref op) == 0 && !op.fAnyOperationsAborted && !File.Exists(path) && !Directory.Exists(path);
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct SHFILEOPSTRUCT { public IntPtr hwnd; public uint wFunc; public string pFrom, pTo; public ushort fFlags; [MarshalAs(UnmanagedType.Bool)] public bool fAnyOperationsAborted; public IntPtr hNameMappings; public string lpszProgressTitle; }
        [DllImport("shell32", CharSet = CharSet.Unicode)] static extern int SHFileOperation(ref SHFILEOPSTRUCT op);
        [DllImport("shell32", CharSet = CharSet.Unicode)] static extern int SHCreateItemFromParsingName(string path, IntPtr ctx, ref Guid iid, out IShellItem item);
        [DllImport("dwmapi")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int v, int size);
        [DllImport("user32")] static extern bool SetForegroundWindow(IntPtr h);

        [ComImport, Guid("DC1C5A9C-E88A-4dde-A5A1-60F82A20AEF7")] class FileOpenDialogClass { }
        [ComImport, Guid("42f85136-db7e-439c-85f1-e4075d135fc8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IFileDialog
        {
            [PreserveSig] int Show(IntPtr owner);
            void SetFileTypes(uint n, IntPtr p); void SetFileTypeIndex(uint i); void GetFileTypeIndex(out uint i); void Advise(IntPtr e, out uint c); void Unadvise(uint c);
            void SetOptions(uint o); void GetOptions(out uint o); void SetDefaultFolder(IShellItem i); void SetFolder(IShellItem i); void GetFolder(out IShellItem i); void GetCurrentSelection(out IShellItem i);
            void SetFileName([MarshalAs(UnmanagedType.LPWStr)] string n); void GetFileName([MarshalAs(UnmanagedType.LPWStr)] out string n); void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string t);
            void SetOkButtonLabel([MarshalAs(UnmanagedType.LPWStr)] string t); void SetFileNameLabel([MarshalAs(UnmanagedType.LPWStr)] string t); void GetResult(out IShellItem i);
        }
        [ComImport, Guid("43826d1e-e718-42ee-bc55-a1e261c37bfe"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IShellItem { void BindToHandler(IntPtr c, ref Guid b, ref Guid r, out IntPtr p); void GetParent(out IShellItem i); void GetDisplayName(uint n, [MarshalAs(UnmanagedType.LPWStr)] out string s); }
    }
}
