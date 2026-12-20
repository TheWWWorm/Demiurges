using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace Demiurges.Launcher
{
    internal sealed class GameClient
    {
        public readonly Installation Installation;
        public static string UserData { get { return Path.Combine(Environment.GetEnvironmentVariable("APPDATA") ?? Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Godot", "app_userdata", "Etherlords Duel"); } }
        public GameClient(Installation installation) { Installation = installation; }
        private GraphicsAdapter[] adapters;
        public GraphicsAdapter[] Adapters { get { return adapters ?? (adapters = GraphicsAdapter.Read()); } }
        public GraphicsAdapter Adapter { get { return GraphicsAdapter.Select(Adapters, SelectedGpu); } }
        // The player's adapter choice and the engine indices learned from probes.
        private static string GpuFile { get { return Path.Combine(UserData, "launcher-gpu.json"); } }
        private Dictionary<string, object> gpu;
        private Dictionary<string, object> GpuState
        {
            get
            {
                if (gpu != null) return gpu;
                try { gpu = Data.Parse(File.ReadAllText(GpuFile)); } catch (IOException) { } catch (ArgumentException) { } catch (InvalidOperationException) { } catch (UnauthorizedAccessException) { }
                return gpu ?? (gpu = new Dictionary<string, object>());
            }
        }
        public string SelectedGpu { get { string id = Data.Text(GpuState, "selected"); return Adapters.Any(adapter => adapter.Id == id) ? id : "auto"; } }
        public void SelectGpu(string id)
        {
            if (id != "auto" && !Adapters.Any(adapter => adapter.Id == id)) throw new ArgumentException("That graphics adapter is no longer available.");
            GpuState["selected"] = id;
            Data.AtomicWrite(GpuFile, Data.Json(GpuState));
        }
        public Dictionary<string, int> EngineIndices()
        {
            var result = new Dictionary<string, int>();
            if (Data.Text(GpuState, "signature") != GraphicsAdapter.Signature(Adapters) || !GpuState.ContainsKey("engine")) return result;
            foreach (var pair in Data.Object(GpuState["engine"])) result[pair.Key] = Convert.ToInt32(pair.Value);
            return result;
        }
        public void SaveEngineIndices(Dictionary<string, int> engine)
        {
            GpuState["signature"] = GraphicsAdapter.Signature(Adapters);
            GpuState["engine"] = engine.ToDictionary(pair => pair.Key, pair => (object)pair.Value);
            Data.AtomicWrite(GpuFile, Data.Json(GpuState));
        }
        // Index for a normal launch. Without a verified index, automatic choice
        // lets the engine prefer its discrete GPU; an explicit choice uses this
        // host's index as the best available guess.
        public int? LaunchIndex()
        {
            var adapter = Adapter;
            if (adapter == null) return null;
            int known;
            if (EngineIndices().TryGetValue(adapter.Id, out known)) return known;
            return SelectedGpu == "auto" ? (int?)null : adapter.Index;
        }
        public object GpuChoices()
        {
            var preferred = GraphicsAdapter.Prefer(Adapters);
            return new { selected = SelectedGpu, automatic = preferred == null ? "" : preferred.Name,
                adapters = Adapters.Select(adapter => new { id = adapter.Id, name = adapter.Name, discrete = adapter.Type == 2, integrated = adapter.Type == 1 }).ToArray() };
        }
        private StartupSettings startup;
        public StartupSettings Startup { get { return startup ?? (startup = new StartupSettings(Installation.Folder("game"), UserData)); } }
        public static string SettingsStamp()
        {
            string path = Path.Combine(UserData, "settings.json");
            return File.Exists(path) ? Data.Hash(path) : "missing";
        }
        public Dictionary<string, object> Prepare(Dictionary<string, object> response)
        {
            response["settings_stamp"] = SettingsStamp();
            response["game_path"] = Installation.Game;
            return response;
        }
        public bool CanReuse(Dictionary<string, object> prepared, Dictionary<string, object> settings)
        {
            if (Data.Flag(prepared, "renderer_unset")) return false;
            if (Data.Text(prepared, "game_path") != Installation.Game || Data.Text(prepared, "settings_stamp") != SettingsStamp()) return false;
            var saved = Data.Object(prepared["settings"]);
            return settings.Count == saved.Count && settings.All(pair => saved.ContainsKey(pair.Key) && object.Equals(saved[pair.Key], pair.Value));
        }
        public static bool Running()
        {
            foreach (var process in Process.GetProcessesByName("Demiurges"))
                using (process) { if (!process.HasExited) return true; }
            return false;
        }
        public async Task<Dictionary<string, object>> Request(string action, Dictionary<string, object> settings, CancellationToken token, string[] rendererArguments = null)
        {
            token.ThrowIfCancellationRequested();
            if (action != "probe")
            {
                string crash = Path.Combine(UserData, "crash");
                // A marker can also belong to a game executable the player renamed.
                // Keep the game's PID-aware write guard on that uncommon path.
                bool recovery = (action == "read" || action == "write") && Directory.Exists(crash) && Directory.EnumerateFiles(crash, "running_*.cfg").Any() && !Running();
                var quick = recovery ? null : Startup.TryRequest(action, settings);
                if (quick != null) return quick;
            }
            string logs = Path.Combine(UserData, "logs", "launcher");
            Directory.CreateDirectory(logs);
            string path = Path.Combine(logs, DateTime.UtcNow.ToString("yyyyMMdd-HHmmss") + "-" + Guid.NewGuid().ToString("N"));
            var request = new Dictionary<string, object> { { "protocol", 1 }, { "action", action } };
            if (settings != null) request["settings"] = settings;
            File.WriteAllText(path, Data.Json(request));
            var args = new List<string>();
            if (action == "probe")
            {
                args.AddRange(rendererArguments);
                args.AddRange(new[] { "--audio-driver", "Dummy", "--windowed", "--resolution", "256x144", "--position", "-32000,-32000", "--max-fps", "60" });
            }
            else args.AddRange(new[] { "--headless", "--graphics-sdk=" });
            args.AddRange(new[] { "--log-file", path + ".log", "--", (action == "probe" ? "--launcher-probe=" : "--launcher-settings=") + path });
            try
            {
                int exitCode;
                if (action == "probe") exitCode = await HiddenDesktop.Run(Installation.Game, Data.Arguments(args), Installation.Folder("game"), token, 60, "graphics test");
                else using (var process = Process.Start(new ProcessStartInfo(Installation.Game, Data.Arguments(args)) {
                    WorkingDirectory = Installation.Folder("game"), UseShellExecute = false, CreateNoWindow = true,
                    WindowStyle = ProcessWindowStyle.Hidden, RedirectStandardOutput = true, RedirectStandardError = true
                }))
                {
                    process.BeginOutputReadLine(); process.BeginErrorReadLine();
                    await Task.Run(() => {
                        var clock = Stopwatch.StartNew();
                        try
                        {
                            while (!process.WaitForExit(200))
                            {
                                token.ThrowIfCancellationRequested();
                                if (clock.Elapsed.TotalSeconds > 60) throw new TimeoutException("The game did not finish its settings request within 60 seconds.");
                            }
                        }
                        finally { if (!process.HasExited) { process.Kill(); process.WaitForExit(5000); } }
                    });
                    exitCode = process.ExitCode;
                }
                string resultPath = path + ".result.json";
                if (!File.Exists(resultPath)) throw new InvalidOperationException("The game could not complete the request. Use Play in Compatibility mode or check the diagnostic logs.");
                var result = Data.Parse(File.ReadAllText(resultPath));
                if (Data.Number(result, "protocol") != 1 || !Data.Flag(result, "ok")) throw new InvalidOperationException(Data.Text(result, "error"));
                if (exitCode != 0) throw new InvalidOperationException("The graphics process ended unexpectedly. Check the diagnostic logs.");
                return result;
            }
            finally
            {
                if (File.Exists(path)) File.Delete(path);
                if (File.Exists(path + ".result.json")) File.Delete(path + ".result.json");
            }
        }
        public string[] LaunchArguments(Dictionary<string, object> response, int? index)
        {
            return GraphicsAdapter.Arguments(((object[])response["arguments"]).Select(Convert.ToString), index);
        }
    }

    // Graphics probes need a real window, but the player should not see it.
    // A private desktop in the interactive window station keeps GPU rendering
    // and readback working while nothing appears on screen or in the taskbar.
    internal static class HiddenDesktop
    {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct StartupInfo
        {
            public int Size; public string Reserved, Desktop, Title;
            public int X, Y, Width, Height, Columns, Rows, Fill, Flags;
            public short Show, Reserved2Size; public IntPtr Reserved2, Input, Output, Error;
        }
        [StructLayout(LayoutKind.Sequential)]
        private struct ProcessInformation { public IntPtr Process, Thread; public int ProcessId, ThreadId; }
        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern IntPtr CreateDesktopW(string name, IntPtr device, IntPtr mode, int flags, uint access, IntPtr attributes);
        [DllImport("user32.dll", SetLastError = true)] private static extern bool CloseDesktop(IntPtr desktop);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern bool CreateProcessW(string application, StringBuilder commandLine, IntPtr processAttributes, IntPtr threadAttributes, bool inherit, uint flags, IntPtr environment, string directory, ref StartupInfo startup, out ProcessInformation information);
        [DllImport("kernel32.dll")] private static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
        [DllImport("kernel32.dll")] private static extern bool GetExitCodeProcess(IntPtr process, out uint code);
        [DllImport("kernel32.dll")] private static extern bool TerminateProcess(IntPtr process, uint code);
        [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr handle);
        private const uint DesktopAccess = 0x01FF | 0x000F0000; // DESKTOP_ALL_ACCESS
        private const uint CreateNoWindowFlag = 0x08000000, UnicodeEnvironment = 0x00000400;
        private const int UseShowWindow = 0x1;

        public static Task<int> Run(string executable, string arguments, string directory, CancellationToken token, int timeoutSeconds, string label)
        {
            return Task.Run(() =>
            {
                string name = "DemiurgesLauncherProbe-" + Guid.NewGuid().ToString("N");
                IntPtr desktop = CreateDesktopW(name, IntPtr.Zero, IntPtr.Zero, 0, DesktopAccess, IntPtr.Zero);
                try
                {
                    // Fall back to the visible desktop rather than fail the check.
                    var startup = new StartupInfo { Desktop = desktop == IntPtr.Zero ? null : "WinSta0\\" + name, Flags = UseShowWindow, Show = desktop == IntPtr.Zero ? (short)7 : (short)0 };
                    startup.Size = Marshal.SizeOf(typeof(StartupInfo));
                    ProcessInformation process;
                    if (!CreateProcessW(executable, new StringBuilder(Data.Quote(executable) + " " + arguments), IntPtr.Zero, IntPtr.Zero, false, CreateNoWindowFlag | UnicodeEnvironment, IntPtr.Zero, directory, ref startup, out process))
                        throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
                    try
                    {
                        var clock = Stopwatch.StartNew();
                        try
                        {
                            while (WaitForSingleObject(process.Process, 200) != 0)
                            {
                                token.ThrowIfCancellationRequested();
                                if (clock.Elapsed.TotalSeconds > timeoutSeconds) throw new TimeoutException("The game did not finish its " + label + " within " + timeoutSeconds + " seconds.");
                            }
                        }
                        finally { if (WaitForSingleObject(process.Process, 0) != 0) { TerminateProcess(process.Process, 1); WaitForSingleObject(process.Process, 5000); } }
                        uint code; GetExitCodeProcess(process.Process, out code);
                        return unchecked((int)code);
                    }
                    finally { CloseHandle(process.Thread); CloseHandle(process.Process); }
                }
                finally { if (desktop != IntPtr.Zero) CloseDesktop(desktop); }
            });
        }
    }
}
