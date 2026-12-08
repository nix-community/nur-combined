//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System.Collections.Generic;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Telegram.Td.Api;
using Telegram.Views;

namespace Telegram.Controls.Chats
{
    public abstract partial class ChatHeaderStub : Control
    {
        protected ChatHeaderStub()
        {
            Visibility = Visibility.Collapsed;
        }

        public float AnimatedHeight => 0;

        public void InitializeParent(ChatView chatView)
        {
        }

        public IEnumerable<UIElement> GetAnimatableVisuals()
        {
            yield break;
        }
    }

    public partial class ChatGroupCallHeader : ChatHeaderStub
    {
        public event RoutedEventHandler JoinClick;

        public void ShowHide(bool show)
        {
        }

        public bool UpdateGroupCall(Chat chat, GroupCall groupCall)
        {
            return false;
        }
    }
}
