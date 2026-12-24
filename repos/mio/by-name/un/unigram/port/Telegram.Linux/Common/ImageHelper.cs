//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;

namespace Telegram.Common
{
    public static class ImageHelper
    {
        public readonly struct StreamScope : IDisposable
        {
            private readonly object _stream;

            public StreamScope(object stream)
            {
                _stream = stream;
            }

            public void Dispose()
            {
                if (_stream is IDisposable disposable)
                {
                    disposable.Dispose();
                }
            }
        }
    }
}
