//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

namespace Telegram.Native.Media
{
    public struct MediaPreloadResult
    {
        public bool Completed;
        public long OpenBytes;
        public long MediaBytes;
        public double MediaSeconds;
    }

    public interface IAsyncMediaPlayerRendition
    {
        int Width { get; }
        int Height { get; }
        long Size { get; }
        bool HasPlaylist { get; }
        double DownloadSpeed { get; }

        string LoadPlaylist();
        void CancelPlaylist();
        IAsyncMediaPlayerSource CreateSource();
    }

    /// <summary>
    /// No-op preloader for the Linux player. The managed player reads its stream through mpv, so
    /// there is no DirectWrite/MediaFoundation-style opening stage to warm ahead of playback.
    /// </summary>
    public sealed partial class MediaPreloader
    {
        public MediaPreloader(IAsyncMediaPlayerRendition rendition)
        {
        }

        public MediaPreloadResult Run(double seconds, long limit)
        {
            return new MediaPreloadResult
            {
                Completed = true
            };
        }

        public void Cancel()
        {
        }
    }
}
