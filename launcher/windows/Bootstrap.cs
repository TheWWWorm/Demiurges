using System;
using System.Diagnostics;
using System.IO;
using System.Globalization;
using System.Windows.Forms;

namespace Demiurges.Launcher
{
    internal static class Bootstrap
    {
        [STAThread]
        private static int Main()
        {
            try
            {
                var installation = new Installation(AppDomain.CurrentDomain.BaseDirectory);
                string executable = Path.Combine(installation.Folder("launcher"), "Launcher.exe");
                Process.Start(new ProcessStartInfo(executable, "--root " + Data.Quote(installation.Root)) {
                    WorkingDirectory = installation.Root, UseShellExecute = false
                });
                return 0;
            }
            catch (Exception error)
            {
                bool russian = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "ru";
                MessageBox.Show(error.Message + "\n\n" + (russian ? "Распакуйте весь архив лаунчера Demiurges в папку с правом записи." : "Extract the entire Demiurges launcher archive into a writable folder."), russian ? "Лаунчер Demiurges" : "Demiurges launcher", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
        }
    }
}
