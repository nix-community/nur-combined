//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Windows.Foundation;
using Windows.Storage;

namespace Telegram.Storage
{
    internal static class StorageNamespace
    {
    }

    public static class StorageEdge
    {
        public static FileItem ToFileItem(this StorageFile file) => file;

        public static FolderItem ToFolderItem(this StorageFolder folder) => folder;

        public static IReadOnlyList<FileItem> ToFileItems(this IReadOnlyList<StorageFile> files) => files;

        public static Task<IReadOnlyList<FileItem>> ToFileItemsAsync(this IAsyncOperation<IReadOnlyList<StorageFile>> operation) => operation.AsTask();

        public static Task<IReadOnlyList<IFileSystemItem>> ToFileSystemItemsAsync(this IAsyncOperation<IReadOnlyList<IStorageItem>> operation) => operation.AsTask();

        public static Task<StorageFile> ToStorageFileAsync(this FileItem file) => Task.FromResult(file);
    }
}
