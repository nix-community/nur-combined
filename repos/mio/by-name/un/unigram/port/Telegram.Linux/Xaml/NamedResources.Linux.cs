//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

// Uno's XAML generator registers x:Name'd DataTemplate/ControlTemplate/ItemsPanelTemplate
// resources in `Resources[...]` without emitting backing fields, yet still emits
// `<Name>.UpdateResourceBindings()` calls against the field names in `__UpdateNamedResources`.
// These partials expose them as accessors over `Resources`.

using System;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Telegram.Common;

namespace Telegram.Common
{
    internal static class NamedResourceExtensions
    {
        public static T NamedResource<T>(this FrameworkElement element, string key) where T : class
        {
            return element.Resources.TryGetValue(key, out object value) ? value as T : null;
        }
    }
}

namespace Telegram.Views
{
    public sealed partial class ChatView
    {
        private ControlTemplate SavedMessagesTabTemplate => this.NamedResource<ControlTemplate>(nameof(SavedMessagesTabTemplate));
        private DataTemplate ServiceMessagePhotoTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessagePhotoTemplate));
        private DataTemplate ServiceMessageBirthdateTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageBirthdateTemplate));
        private DataTemplate ServiceMessageBackgroundTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageBackgroundTemplate));
        private DataTemplate ServiceMessageGiftCodeTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageGiftCodeTemplate));
        private DataTemplate ServiceMessageGiftTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageGiftTemplate));
        private DataTemplate ServiceMessageUpgradedGiftPurchaseOfferTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageUpgradedGiftPurchaseOfferTemplate));
        private DataTemplate ServiceMessageUpgradedGiftOnChainPurchaseOfferTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageUpgradedGiftOnChainPurchaseOfferTemplate));
        private DataTemplate ServiceMessageTonWalletTransferTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageTonWalletTransferTemplate));
        private DataTemplate ServiceMessageChatHasProtectedContentDisableRequestedTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageChatHasProtectedContentDisableRequestedTemplate));
        private DataTemplate ServiceMessageUpgradedGiftTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageUpgradedGiftTemplate));
        private DataTemplate ServiceMessageTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageTemplate));
        private DataTemplate ServiceMessageAccountInfoTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageAccountInfoTemplate));
        private DataTemplate UnsupportedTemplate => this.NamedResource<DataTemplate>(nameof(UnsupportedTemplate));
        private DataTemplate ServiceMessageNewThreadTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageNewThreadTemplate));
        private DataTemplate ServiceMessageUnreadTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageUnreadTemplate));
        private DataTemplate ServiceMessageForumTopicTemplate => this.NamedResource<DataTemplate>(nameof(ServiceMessageForumTopicTemplate));
        private DataTemplate OutgoingMessageTemplate => this.NamedResource<DataTemplate>(nameof(OutgoingMessageTemplate));
        private DataTemplate IncomingMessageTemplate => this.NamedResource<DataTemplate>(nameof(IncomingMessageTemplate));

        private void ForumSidebar_Click(object sender, RoutedEventArgs e)
        {
        }

        private void ForumSidebarSmoke_Tapped(object sender, TappedRoutedEventArgs e)
        {
        }

        private void ForumSidebar_BackRequested(object sender, EventArgs e)
        {
        }

        private void ForumSidebar_MoreRequested(object sender, RoutedEventArgs e)
        {
        }
    }

    public sealed partial class MainPage
    {
        private DataTemplate SessionItemTemplate => this.NamedResource<DataTemplate>(nameof(SessionItemTemplate));
    }
}

namespace Telegram.Controls.Views
{
    public sealed partial class ForumView
    {
        private DataTemplate ListTemplate => this.NamedResource<DataTemplate>(nameof(ListTemplate));
        private DataTemplate VerticalTemplate => this.NamedResource<DataTemplate>(nameof(VerticalTemplate));
        private DataTemplate HorizontalTemplate => this.NamedResource<DataTemplate>(nameof(HorizontalTemplate));
        private ItemsPanelTemplate ListPanelTemplate => this.NamedResource<ItemsPanelTemplate>(nameof(ListPanelTemplate));
        private ItemsPanelTemplate VerticalPanelTemplate => this.NamedResource<ItemsPanelTemplate>(nameof(VerticalPanelTemplate));
        private ItemsPanelTemplate HorizontalPanelTemplate => this.NamedResource<ItemsPanelTemplate>(nameof(HorizontalPanelTemplate));
    }

    public sealed partial class SearchChatsView
    {
        private DataTemplate ProfileTemplate => this.NamedResource<DataTemplate>(nameof(ProfileTemplate));
        private DataTemplate UnreadBadgeTemplate => this.NamedResource<DataTemplate>(nameof(UnreadBadgeTemplate));
        private DataTemplate MainWebAppTemplate => this.NamedResource<DataTemplate>(nameof(MainWebAppTemplate));
        private DataTemplate MessageTemplate => this.NamedResource<DataTemplate>(nameof(MessageTemplate));
    }
}
