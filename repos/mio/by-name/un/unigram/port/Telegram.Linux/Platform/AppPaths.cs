//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.IO;
using System.Threading.Tasks;
using Windows.Storage;

namespace Telegram
{
    /// <summary>
    /// Paths for the Uno desktop host. The shared implementation assumes a packaged Windows app;
    /// Uno already provides the application data folders, while the payload is beside the binary.
    /// </summary>
    public static class AppPaths
    {
        public static string InstalledPath { get; } = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);

        public static string LocalPath => ApplicationData.Current.LocalFolder.Path;

        public static string TemporaryPath => ApplicationData.Current.TemporaryFolder.Path;

        public static string LocalCachePath => ApplicationData.Current.LocalCacheFolder.Path;

        public static FolderItem LocalFolder => ApplicationData.Current.LocalFolder;

        public static FolderItem TemporaryFolder => ApplicationData.Current.TemporaryFolder;

        public static Task<FolderItem> GetLocalFolderAsync() => Task.FromResult(LocalFolder);

        public static Task<FolderItem> GetTemporaryFolderAsync() => Task.FromResult(TemporaryFolder);

        public static Uri GetLocalUri(string relativePath)
        {
            return new Uri(Path.Combine(LocalPath, relativePath));
        }

        public static string GetInstalledPath(string path)
        {
            return Path.Combine(InstalledPath, path.Replace('\\', Path.DirectorySeparatorChar));
        }
    }
}
