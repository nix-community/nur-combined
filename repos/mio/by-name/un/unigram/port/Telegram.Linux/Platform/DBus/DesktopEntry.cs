//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.IO;
using System.Reflection;

namespace Telegram.Services
{
    /// <summary>
    /// Desktop identity constants and helpers shared by D-Bus services (single-instance bus name,
    /// notifications, MPRIS, launcher counter) and opt-in autostart.
    ///
    /// <para>This application does not install <c>.desktop</c>, icon, MIME, or D-Bus service files
    /// into <c>~/.local/share</c> at runtime; desktop integration files are provided by the
    /// system/package manager instead.</para>
    /// </summary>
    public static class DesktopEntry
    {
        /// <summary>Desktop file id without the extension. Also the icon name and the app id.</summary>
        public const string Id = "org.unigram.linux";

        /// <summary>What goes in the <c>Icon=</c> key and in the notification's <c>app_icon</c>.</summary>
        public const string IconName = Id;

        /// <summary>The <c>application://</c> URI the launcher protocol identifies the app with.</summary>
        public const string ApplicationUri = "application://" + Id + ".desktop";

        /// <summary>The file name of the entry, both in <c>applications</c> and in <c>autostart</c>.</summary>
        public const string FileName = Id + ".desktop";

        /// <summary>
        /// Writes only when the contents differ, and says whether it did.
        /// </summary>
        internal static bool WriteIfChanged(string path, string contents)
        {
            try
            {
                if (File.Exists(path) && string.Equals(File.ReadAllText(path), contents, StringComparison.Ordinal))
                {
                    return false;
                }

                Directory.CreateDirectory(Path.GetDirectoryName(path));
                File.WriteAllText(path, contents);

                Logger.Info($"Wrote {path}");
                return true;
            }
            catch (Exception ex)
            {
                Logger.Error($"Cannot write {path}", ex);
                return false;
            }
        }

        /// <summary>
        /// The command that starts this very build, quoted for the <c>Exec=</c> key. When the app
        /// runs through the framework-dependent host the process is <c>dotnet</c> and the assembly
        /// has to come with it.
        /// </summary>
        public static string ExecCommand()
        {
            var process = Environment.ProcessPath;
            var assembly = Assembly.GetEntryAssembly()?.Location;

            if (!string.IsNullOrEmpty(process)
                && !string.IsNullOrEmpty(assembly)
                && string.Equals(Path.GetFileName(process), "dotnet", StringComparison.Ordinal))
            {
                return Quote(process) + " " + Quote(assembly);
            }

            var muxer = Muxer();
            if (muxer != null && !string.IsNullOrEmpty(assembly))
            {
                return Quote(muxer) + " " + Quote(assembly);
            }

            if (!string.IsNullOrEmpty(process))
            {
                return Quote(process);
            }

            return "unigram";
        }

        /// <summary>
        /// The <c>dotnet</c> that is hosting this process, or null when there is none to point at
        /// (a self-contained build, where the runtime sits in the app's own directory).
        /// </summary>
        private static string Muxer()
        {
            try
            {
                // .../shared/Microsoft.NETCore.App/10.0.x/  ->  .../dotnet
                var runtime = System.Runtime.InteropServices.RuntimeEnvironment.GetRuntimeDirectory();
                if (string.IsNullOrEmpty(runtime))
                {
                    return null;
                }

                var root = Path.GetFullPath(Path.Combine(runtime, "..", "..", ".."));
                var muxer = Path.Combine(root, "dotnet");

                return File.Exists(muxer) ? muxer : null;
            }
            catch (Exception ex)
            {
                Logger.Warning($"Cannot locate the dotnet muxer: {ex.Message}");
                return null;
            }
        }

        private static string Quote(string value)
        {
            if (value.IndexOfAny(new[] { ' ', '\t', '"', '\'', '\\' }) < 0)
            {
                return value;
            }

            return "\"" + value.Replace("\\", "\\\\").Replace("\"", "\\\"") + "\"";
        }

        internal static string ConfigHome
        {
            get
            {
                var xdg = Environment.GetEnvironmentVariable("XDG_CONFIG_HOME");
                if (!string.IsNullOrEmpty(xdg) && Path.IsPathRooted(xdg))
                {
                    return xdg;
                }

                return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config");
            }
        }
    }
}
