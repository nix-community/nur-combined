//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Telegram.Services;
using Telegram.Td.Api;

namespace Telegram.Controls
{
    // Inert badge referenced by SettingsAppearancePage (row is collapsed on this head).
    public partial class ProfileColorBadge : Control
    {
        public void SetUser(IClientService clientService, User user)
        {
        }

        public void SetChat(IClientService clientService, Chat chat)
        {
        }
    }
}

namespace Telegram.Views.Settings
{
    public partial class SettingsNetworkPage
    {
        private void UpdateTotalBytes(long totalBytes)
        {
        }
    }

    internal static class SettingsPrivacyPageEx
    {
        public static void HideExceptions(FrameworkElement page, Func<FrameworkElement> resolve)
        {
            if (page == null || resolve == null || TryHide(resolve))
            {
                return;
            }

            var attempts = 0;

            void OnLayoutUpdated(object sender, object e)
            {
                if (++attempts > 12 || TryHide(resolve))
                {
                    page.LayoutUpdated -= OnLayoutUpdated;
                }
            }

            page.LayoutUpdated += OnLayoutUpdated;
        }

        private static bool TryHide(Func<FrameworkElement> resolve)
        {
            if (resolve() is not { } element)
            {
                return false;
            }

            element.Visibility = Visibility.Collapsed;
            return true;
        }
    }
}
