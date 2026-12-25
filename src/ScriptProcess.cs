using System;
using System.Collections;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32.SafeHandles;

namespace PixooFaces
{
    /// <summary>
    /// A hidden program inside a Windows job. The program is placed in the job before its first instruction runs,
    /// so everything it starts is in there too, and Windows ends them all with the job, even if this app crashes.
    /// </summary>
    public sealed class ScriptProcess : IDisposable
    {
        readonly IntPtr job, process;
        public readonly int Id;
        readonly Thread outReader, errReader;
        readonly object gate = new object();
        bool closed;

        public ScriptProcess(string program, string arguments, string folder, IDictionary<string, string> extraEnv, Action<string> onOut, Action<string> onErr)
        {
            job = CreateJobObject(IntPtr.Zero, null);
            if (job == IntPtr.Zero) throw new Win32Exception();
            var limits = new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
            limits.Basic.LimitFlags = 0x2000 | 0x400;       // end everything when the job closes; no crash dialogs
            int size = Marshal.SizeOf(limits);
            IntPtr mem = Marshal.AllocHGlobal(size);
            try
            {
                Marshal.StructureToPtr(limits, mem, false);
                if (!SetInformationJobObject(job, 9, mem, size)) { var e = new Win32Exception(); CloseHandle(job); throw e; }
            }
            finally { Marshal.FreeHGlobal(mem); }

            SafeFileHandle outRead = null, outWrite = null, errRead = null, errWrite = null, nul = null;
            IntPtr env = IntPtr.Zero;
            var pi = new PROCESS_INFORMATION();
            try
            {
                Pipe(out outRead, out outWrite); Pipe(out errRead, out errWrite);
                var sa = Inheritable();
                nul = CreateFile("NUL", 0x80000000, 3, ref sa, 3, 0, IntPtr.Zero);
                env = Marshal.StringToHGlobalUni(EnvBlock(extraEnv));
                var si = new STARTUPINFO();
                si.cb = Marshal.SizeOf(si);
                si.dwFlags = 0x100 | 1;                     // use our pipes, start hidden
                si.hStdInput = nul.DangerousGetHandle(); si.hStdOutput = outWrite.DangerousGetHandle(); si.hStdError = errWrite.DangerousGetHandle();
                const uint flags = 0x08000000 | 0x4 | 0x400;    // no console window, suspended, unicode environment
                if (!CreateProcess(program, new StringBuilder("\"" + program + "\" " + arguments), IntPtr.Zero, IntPtr.Zero, true, flags, env, folder, ref si, out pi))
                    throw new Win32Exception();
                if (!AssignProcessToJobObject(job, pi.hProcess)) { var e = new Win32Exception(); TerminateProcess(pi.hProcess, 1); throw e; }
                process = pi.hProcess; Id = pi.dwProcessId;
                var enc = Encoding.GetEncoding(System.Globalization.CultureInfo.CurrentCulture.TextInfo.OEMCodePage);
                outReader = Reader(outRead, enc, onOut); errReader = Reader(errRead, enc, onErr);
                outRead = null; errRead = null;             // the readers own them now
                ResumeThread(pi.hThread);
            }
            catch
            {
                if (pi.hProcess != IntPtr.Zero) CloseHandle(pi.hProcess);
                CloseHandle(job);
                throw;
            }
            finally
            {
                if (pi.hThread != IntPtr.Zero) CloseHandle(pi.hThread);
                if (env != IntPtr.Zero) Marshal.FreeHGlobal(env);
                foreach (var h in new[] { outRead, outWrite, errRead, errWrite, nul }) if (h != null) h.Dispose();
            }
        }

        public bool WaitForExit(int ms) { lock (gate) { if (closed) return true; } return WaitForSingleObject(process, (uint)ms) == 0; }

        public int ExitCode { get { uint c; GetExitCodeProcess(process, out c); return (int)c; } }

        /// <summary>Ends the program and everything it started, and waits until they are gone.</summary>
        public void KillAll()
        {
            lock (gate)
            {
                if (closed) return;
                TerminateJobObject(job, 1);
                for (int i = 0; i < 100 && Alive() > 0; i++) Thread.Sleep(20);
            }
        }

        int Alive()
        {
            var a = new JOBOBJECT_BASIC_ACCOUNTING_INFORMATION(); int n;
            return QueryInformationJobObject(job, 1, ref a, Marshal.SizeOf(a), out n) ? (int)a.ActiveProcesses : 0;
        }

        /// <summary>Call after KillAll: waits for the last printed lines.</summary>
        public void FinishReading() { outReader.Join(2000); errReader.Join(2000); }

        public void Dispose()
        {
            KillAll();
            lock (gate) { if (closed) return; closed = true; CloseHandle(job); CloseHandle(process); }
        }

        static Thread Reader(SafeFileHandle h, Encoding enc, Action<string> on)
        {
            var t = new Thread(delegate()
            {
                try
                {
                    using (var r = new StreamReader(new FileStream(h, FileAccess.Read, 1024, false), enc))
                    {
                        string line;
                        while ((line = r.ReadLine()) != null) on(line);
                    }
                }
                catch (IOException) { }
            });
            t.IsBackground = true; t.Name = "Script output"; t.Start();
            return t;
        }

        static string EnvBlock(IDictionary<string, string> extra)
        {
            var all = new SortedDictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (DictionaryEntry e in Environment.GetEnvironmentVariables()) all[(string)e.Key] = (string)e.Value;
            foreach (var e in extra) all[e.Key] = e.Value;
            var sb = new StringBuilder();
            foreach (var e in all) sb.Append(e.Key).Append('=').Append(e.Value).Append('\0');
            return sb.Append('\0').ToString();
        }

        static SECURITY_ATTRIBUTES Inheritable()
        {
            var sa = new SECURITY_ATTRIBUTES(); sa.nLength = Marshal.SizeOf(sa); sa.bInheritHandle = 1; return sa;
        }

        static void Pipe(out SafeFileHandle read, out SafeFileHandle write)
        {
            var sa = Inheritable();
            if (!CreatePipe(out read, out write, ref sa, 0)) throw new Win32Exception();
            SetHandleInformation(read, 1, 0);       // our end stays ours
        }

        [StructLayout(LayoutKind.Sequential)] struct SECURITY_ATTRIBUTES { public int nLength; public IntPtr lpSecurityDescriptor; public int bInheritHandle; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct STARTUPINFO
        {
            public int cb; public string lpReserved, lpDesktop, lpTitle;
            public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
            public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
        }
        [StructLayout(LayoutKind.Sequential)] struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
        [StructLayout(LayoutKind.Sequential)]
        struct JOBOBJECT_BASIC_LIMIT_INFORMATION
        {
            public long PerProcessUserTimeLimit, PerJobUserTimeLimit; public uint LimitFlags;
            public UIntPtr MinimumWorkingSetSize, MaximumWorkingSetSize; public uint ActiveProcessLimit;
            public UIntPtr Affinity; public uint PriorityClass, SchedulingClass;
        }
        [StructLayout(LayoutKind.Sequential)] struct IO_COUNTERS { public ulong a, b, c, d, e, f; }
        [StructLayout(LayoutKind.Sequential)]
        struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION
        {
            public JOBOBJECT_BASIC_LIMIT_INFORMATION Basic; public IO_COUNTERS Io;
            public UIntPtr ProcessMemoryLimit, JobMemoryLimit, PeakProcessMemoryUsed, PeakJobMemoryUsed;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct JOBOBJECT_BASIC_ACCOUNTING_INFORMATION
        {
            public long TotalUserTime, TotalKernelTime, ThisPeriodTotalUserTime, ThisPeriodTotalKernelTime;
            public uint TotalPageFaultCount, TotalProcesses, ActiveProcesses, TotalTerminatedProcesses;
        }
        [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateJobObject(IntPtr a, string name);
        [DllImport("kernel32", SetLastError = true)] static extern bool SetInformationJobObject(IntPtr job, int cls, IntPtr info, int len);
        [DllImport("kernel32", SetLastError = true)] static extern bool QueryInformationJobObject(IntPtr job, int cls, ref JOBOBJECT_BASIC_ACCOUNTING_INFORMATION info, int len, out int got);
        [DllImport("kernel32", SetLastError = true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
        [DllImport("kernel32", SetLastError = true)] static extern bool TerminateJobObject(IntPtr job, uint code);
        [DllImport("kernel32", SetLastError = true)] static extern bool TerminateProcess(IntPtr p, uint code);
        [DllImport("kernel32", SetLastError = true)] static extern uint ResumeThread(IntPtr t);
        [DllImport("kernel32", SetLastError = true)] static extern uint WaitForSingleObject(IntPtr h, uint ms);
        [DllImport("kernel32", SetLastError = true)] static extern bool GetExitCodeProcess(IntPtr h, out uint code);
        [DllImport("kernel32", SetLastError = true)] static extern bool CloseHandle(IntPtr h);
        [DllImport("kernel32", SetLastError = true)] static extern bool CreatePipe(out SafeFileHandle r, out SafeFileHandle w, ref SECURITY_ATTRIBUTES sa, int size);
        [DllImport("kernel32", SetLastError = true)] static extern bool SetHandleInformation(SafeFileHandle h, int mask, int flags);
        [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern SafeFileHandle CreateFile(string n, uint access, uint share, ref SECURITY_ATTRIBUTES sa, uint create, uint flags, IntPtr t);
        [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool CreateProcess(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
    }
}
