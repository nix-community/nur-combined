//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System.Collections.Generic;
using System.Threading.Tasks;
using Telegram.Common;

namespace Telegram.Services
{
    public interface IAccessList
    {
        int Count { get; }

        int MaximumItemsAllowed { get; }

        IReadOnlyList<string> Tokens { get; }

        string Add(IFileSystemItem item);

        bool ContainsItem(string token);

        void AddOrReplace(string token, IFileSystemItem item);

        void Remove(string token);

        void Clear();

        Task<FileItem> GetFileAsync(string token);

        Task<FolderItem> GetFolderAsync(string token);

        bool CheckAccess(IFileSystemItem item);
    }

    /// <summary>
    /// The Linux head keeps downloads in the TDLib cache and has no broker-backed access list.
    /// </summary>
    public static class AccessList
    {
        public static IAccessList Future { get; } = new CacheOnlyAccessList();

        private sealed class CacheOnlyAccessList : IAccessList
        {
            public int Count => 0;

            public int MaximumItemsAllowed => 1000;

            public IReadOnlyList<string> Tokens => System.Array.Empty<string>();

            public bool ContainsItem(string token) => false;

            public string Add(IFileSystemItem item) => item?.Path;

            public void AddOrReplace(string token, IFileSystemItem item)
            {
            }

            public void Remove(string token)
            {
            }

            public void Clear()
            {
            }

            public Task<FileItem> GetFileAsync(string token)
            {
                return Task.FromResult<FileItem>(null);
            }

            public Task<FolderItem> GetFolderAsync(string token)
            {
                return Task.FromResult<FolderItem>(null);
            }

            public bool CheckAccess(IFileSystemItem item) => false;
        }
    }
}
