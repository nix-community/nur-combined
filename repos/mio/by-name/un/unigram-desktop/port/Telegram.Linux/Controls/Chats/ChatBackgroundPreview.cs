//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Telegram.Td.Api;

namespace Telegram.Controls.Chats
{
    public partial class ChatBackgroundPreview : Grid
    {
        public bool IsBubbleBackground { get; set; }
        public bool IsAnimated { get; set; }
        public BackgroundFill Fill { get; set; }
        public Brush Background { get; set; }
    }
}
